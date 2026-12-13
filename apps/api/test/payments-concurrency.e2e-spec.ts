import { describe, it, expect, afterAll, beforeAll } from 'vitest';
import {
  OccurrenceStatus,
  PaidOverrideType,
  PaymentTransactionStatus,
  PrismaClient,
  TaskType,
  UserRole,
  AccountStatus,
} from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { randomUUID } from 'node:crypto';
import { PaymentsService } from '../src/payments/payments.service.js';
import { DarajaClient } from '../src/payments/daraja.client.js';
import { PrismaService } from '../src/prisma/prisma.service.js';
import { PaidOverrideTypeDto } from '../src/payments/dto/consume-entitlement.dto.js';

/**
 * REAL PostgreSQL concurrency verification (Batch 3 closure).
 *
 * These tests exercise the actual PaymentsService.consume() against the real
 * local development PostgreSQL database with genuine concurrent transactions
 * (two independent $transaction connections racing on the same payment row).
 * No Prisma methods are mocked. The conditional updateMany gate
 * (status = PAID_AVAILABLE AND consumedAt IS NULL) plus Serializable isolation
 * must guarantee exactly-once consumption under a real database engine.
 */

const prisma = new PrismaClient();

let userId: string;
let templateId: string;
let taskId: string;

let service: PaymentsService;

beforeAll(async () => {
  await prisma.$connect();

  // Real service with the real PrismaService instance — only Daraja is replaced
  // because consume() never talks to Safaricom.
  const prismaService = new PrismaService();
  await prismaService.$connect();
  service = new PaymentsService(
    prismaService as unknown as PrismaService,
    {} as unknown as DarajaClient,
  );

  const passwordHash = await bcrypt.hash('ConcurrencyPassword@2026!', 10);
  const user = await prisma.user.create({
    data: {
      email: `payconc-${Date.now()}-${randomUUID().slice(0, 8)}@okoasem.test`,
      displayName: 'Payment Concurrency Test User',
      passwordHash,
      role: UserRole.STUDENT,
      status: AccountStatus.ACTIVE,
    },
  });
  userId = user.id;

  const template = await prisma.scheduleTemplate.create({
    data: {
      userId,
      name: 'Concurrency Template',
      startTime: '09:00',
      endTime: '23:59',
      daysOfWeek: [1, 2, 3, 4, 5],
      timezone: 'Africa/Nairobi',
    },
  });
  templateId = template.id;

  const task = await prisma.task.create({
    data: {
      userId,
      title: 'Concurrency Task',
      taskType: TaskType.TIME,
      targetDurationMinutes: 45,
    },
  });
  taskId = task.id;
});

afterAll(async () => {
  // Ordered cleanup respecting FK constraints (Restrict on payment.occurrence
  // is handled because override records cascade via SetNull first).
  try {
    await prisma.overrideRecord.deleteMany({ where: { userId } });
    await prisma.paymentTransaction.deleteMany({ where: { userId } });
    await prisma.scheduleOccurrence.deleteMany({ where: { userId } });
    await prisma.task.deleteMany({ where: { userId } });
    await prisma.scheduleTemplate.deleteMany({ where: { userId } });
    await prisma.user.delete({ where: { id: userId } });
  } catch {
    // best-effort cleanup; test data is namespaced and harmless if left
  }
  await prisma.$disconnect();
});

/** Creates a fresh PAID_AVAILABLE KES 20 payment on a fresh occurrence. */
async function createPaidFixture(occurrenceId: string) {
  const scheduledDate = '2026-12-12';
  const occurrence = await prisma.scheduleOccurrence.create({
    data: {
      id: occurrenceId,
      templateId,
      userId,
      scheduledDate,
      status: OccurrenceStatus.PENDING,
      actualStartTime: new Date('2026-12-12T06:00:00.000Z'),
      actualEndTime: new Date('2026-12-12T20:59:00.000Z'),
      timezone: 'Africa/Nairobi',
    },
  });
  const payment = await prisma.paymentTransaction.create({
    data: {
      userId,
      occurrenceId: occurrence.id,
      taskId,
      idempotencyKey: `conc-${occurrenceId}`,
      phoneNumber: '254712345678',
      amount: 20,
      status: PaymentTransactionStatus.PAID_AVAILABLE,
      checkoutRequestId: `checkout-${occurrenceId}`,
      confirmedAt: new Date(),
    },
  });
  return { occurrence, payment };
}

describe('Real PostgreSQL concurrency: payment consumption', () => {
  it(
    'double simultaneous consume: exactly one succeeds, one override record, consistent state',
    { timeout: 60_000 },
    async () => {
      const occurrenceId = `conc-occ-${randomUUID()}`;
      const { payment } = await createPaidFixture(occurrenceId);

      // Two fully independent service calls -> two independent Serializable
      // transactions racing on the same row. Promise.allSettled is the
      // synchronization barrier: both start before either resolves.
      const [resultA, resultB] = await Promise.allSettled([
        service.consume(userId, payment.id, {
          overrideType: PaidOverrideTypeDto.FULL,
        }),
        service.consume(userId, payment.id, {
          overrideType: PaidOverrideTypeDto.FULL,
        }),
      ]);

      const fulfilled = [resultA, resultB].filter(
        (r) => r.status === 'fulfilled',
      );
      const rejected = [resultA, resultB].filter(
        (r) => r.status === 'rejected',
      );

      // Exactly one consumption succeeds.
      expect(fulfilled).toHaveLength(1);

      // The loser receives a controlled conflict (never an unexplained 500-style crash).
      expect(rejected).toHaveLength(1);
      const loserReason = (rejected[0] as PromiseRejectedResult).reason;
      expect(loserReason).toBeInstanceOf(Error);
      const loserMessage = String(loserReason.message);
      expect(loserMessage.length).toBeGreaterThan(0);

      // Database invariants (authoritative, not timing-based):
      const finalPayment = await prisma.paymentTransaction.findUnique({
        where: { id: payment.id },
      });
      expect(finalPayment?.status).toBe(PaymentTransactionStatus.CONSUMED);
      expect(finalPayment?.consumedAt).not.toBeNull();

      // Exactly one override record for this payment (paymentTransactionId @unique).
      const overrideCount = await prisma.overrideRecord.count({
        where: { paymentTransactionId: payment.id },
      });
      expect(overrideCount).toBe(1);

      // Consumed override count for the occurrence incremented exactly once.
      const consumedCount = await prisma.paymentTransaction.count({
        where: { occurrenceId, status: PaymentTransactionStatus.CONSUMED },
      });
      expect(consumedCount).toBe(1);

      // Occurrence state consistent with a FULL override.
      const occurrence = await prisma.scheduleOccurrence.findUnique({
        where: { id: occurrenceId },
      });
      expect(occurrence?.status).toBe(OccurrenceStatus.CANCELLED);
    },
  );

  it(
    'sequential re-consume after a successful consume is rejected (no double consumption)',
    { timeout: 30_000 },
    async () => {
      const occurrenceId = `conc-occ-${randomUUID()}`;
      const { payment } = await createPaidFixture(occurrenceId);

      const first = await service.consume(userId, payment.id, {
        overrideType: PaidOverrideTypeDto.FULL,
      });
      expect(first.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);

      await expect(
        service.consume(userId, payment.id, {
          overrideType: PaidOverrideTypeDto.FULL,
        }),
      ).rejects.toThrow(/already been consumed/i);

      const overrideCount = await prisma.overrideRecord.count({
        where: { paymentTransactionId: payment.id },
      });
      expect(overrideCount).toBe(1);
    },
  );

  it(
    'race repeated 5x with fresh fixtures: no run ever yields two overrides',
    { timeout: 120_000 },
    async () => {
      for (let round = 0; round < 5; round++) {
        const occurrenceId = `conc-occ-${randomUUID()}`;
        const { payment } = await createPaidFixture(occurrenceId);

        const results = await Promise.allSettled([
          service.consume(userId, payment.id, {
            overrideType: PaidOverrideTypeDto.FULL,
          }),
          service.consume(userId, payment.id, {
            overrideType: PaidOverrideTypeDto.FULL,
          }),
        ]);

        const fulfilled = results.filter((r) => r.status === 'fulfilled');
        expect(fulfilled).toHaveLength(1);

        const overrideCount = await prisma.overrideRecord.count({
          where: { paymentTransactionId: payment.id },
        });
        expect(overrideCount).toBe(1);

        const finalPayment = await prisma.paymentTransaction.findUnique({
          where: { id: payment.id },
        });
        expect(finalPayment?.status).toBe(PaymentTransactionStatus.CONSUMED);
      }
    },
  );
});
