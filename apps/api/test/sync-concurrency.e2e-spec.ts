import { describe, it, expect, afterAll, beforeAll } from 'vitest';
import {
  AccountStatus,
  PrismaClient,
  SyncBatchStatus,
  UserRole,
} from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { randomUUID } from 'node:crypto';
import { SyncService } from '../src/sync/sync.service.js';
import { PrismaService } from '../src/prisma/prisma.service.js';
import { SyncAction, SyncEntityType } from '../src/sync/dto/mutation.dto.js';
import { SyncRequestDto } from '../src/sync/dto/sync-request.dto.js';

/**
 * REAL PostgreSQL concurrency verification (Batch 3 closure).
 *
 * Submits the SAME mutationId concurrently from two independent
 * SyncService.synchronize() calls against the real local development
 * PostgreSQL. The sync_processed_mutations ledger (PK = scoped dedupe key)
 * must guarantee exactly-once application: one request applies the mutation,
 * the other observes a documented duplicate result. No Prisma methods mocked.
 */

const prisma = new PrismaClient();
let prismaService: PrismaService;
let service: SyncService;
let userId: string;

beforeAll(async () => {
  await prisma.$connect();
  prismaService = new PrismaService();
  await prismaService.$connect();
  service = new SyncService(prismaService as unknown as never);

  const passwordHash = await bcrypt.hash('SyncConcurrency@2026!', 10);
  const user = await prisma.user.create({
    data: {
      email: `syncconc-${Date.now()}-${randomUUID().slice(0, 8)}@okoasem.test`,
      displayName: 'Sync Concurrency Test User',
      passwordHash,
      role: UserRole.STUDENT,
      status: AccountStatus.ACTIVE,
    },
  });
  userId = user.id;
});

afterAll(async () => {
  try {
    await prisma.syncBatchLog.deleteMany({ where: { userId } });
    await prisma.syncProcessedMutation.deleteMany({ where: { userId } });
    await prisma.scheduleOccurrence.deleteMany({ where: { userId } });
    await prisma.scheduleTemplate.deleteMany({ where: { userId } });
    await prisma.task.deleteMany({ where: { userId } });
    await prisma.user.delete({ where: { id: userId } });
  } catch {
    // best-effort cleanup
  }
  await prisma.$disconnect();
  await prismaService.$disconnect();
});

describe('Real PostgreSQL concurrency: duplicate sync mutation', () => {
  it(
    'same mutationId submitted concurrently applies exactly once',
    { timeout: 60_000 },
    async () => {
      const taskId = `conc-task-${randomUUID()}`;
      const mutationId = `conc-mut-${randomUUID()}`;

      const makeRequest = (batchSuffix: string): SyncRequestDto =>
        ({
          batchId: `conc-batch-${batchSuffix}-${randomUUID()}`,
          pendingQueueCount: 1,
          mutations: [
            {
              localId: taskId,
              mutationId,
              entityType: SyncEntityType.TASK,
              action: SyncAction.UPSERT,
              baseVersion: 0,
              payload: {
                title: 'Concurrent Duplicate Task',
                taskType: 'TIME',
                targetDurationMinutes: 45,
              },
            },
          ],
        }) as unknown as SyncRequestDto;

      // Two independent synchronize() calls race with the same mutationId.
      // Promise.allSettled is the barrier: both transactions overlap.
      const [resA, resB] = await Promise.allSettled([
        service.synchronize(userId, makeRequest('a')),
        service.synchronize(userId, makeRequest('b')),
      ]);

      expect(resA.status).toBe('fulfilled');
      expect(resB.status).toBe('fulfilled');

      const outA = (resA as PromiseFulfilledResult<
        Awaited<ReturnType<SyncService['synchronize']>>
      >).value;
      const outB = (resB as PromiseFulfilledResult<
        Awaited<ReturnType<SyncService['synchronize']>>
      >).value;

      // The mutation is applied by exactly one request...
      const totalApplied =
        outA.applied.filter((id) => id === taskId).length +
        outB.applied.filter((id) => id === taskId).length;
      expect(totalApplied).toBe(1);

      // ...and the other request observes the documented duplicate outcome.
      const totalDuplicates =
        outA.duplicates.filter((id) => id === taskId).length +
        outB.duplicates.filter((id) => id === taskId).length;
      expect(totalDuplicates).toBe(1);

      // No request may report the task as BOTH applied and duplicate.
      for (const out of [outA, outB]) {
        const appliedHere = out.applied.includes(taskId);
        const duplicateHere = out.duplicates.includes(taskId);
        expect(appliedHere && duplicateHere).toBe(false);
      }

      // Authoritative DB invariant: exactly ONE task row exists.
      const taskCount = await prisma.task.count({ where: { id: taskId } });
      expect(taskCount).toBe(1);

      // Exactly one ledger entry for the scoped dedupe key.
      const ledgerCount = await prisma.syncProcessedMutation.count({
        where: { userId, entityId: taskId },
      });
      expect(ledgerCount).toBe(1);

      // Telemetry: both batch logs record a terminal outcome.
      expect(outA.batchId).toBeDefined();
      expect(outB.batchId).toBeDefined();
      const batches = await prisma.syncBatchLog.findMany({
        where: {
          userId,
          batchId: { in: [outA.batchId as string, outB.batchId as string] },
        },
      });
      expect(batches).toHaveLength(2);
      for (const batch of batches) {
        expect([
          SyncBatchStatus.COMPLETED,
          SyncBatchStatus.PARTIAL_SUCCESS,
        ]).toContain(batch.status);
        expect(batch.status).not.toBe(SyncBatchStatus.IN_PROGRESS);
      }

      // Accepted counts across both batches total exactly 1.
      const totalAccepted = batches.reduce(
        (sum, b) => sum + (b.acceptedCount ?? 0),
        0,
      );
      expect(totalAccepted).toBe(1);
    },
  );

  it(
    'concurrent duplicate race repeated 5x with fresh fixtures: never more than one row',
    { timeout: 120_000 },
    async () => {
      for (let round = 0; round < 5; round++) {
        const taskId = `conc-task-${randomUUID()}`;
        const mutationId = `conc-mut-${randomUUID()}`;

        const request = (suffix: string): SyncRequestDto =>
          ({
            batchId: `conc-batch-${suffix}-${randomUUID()}`,
            mutations: [
              {
                localId: taskId,
                mutationId,
                entityType: SyncEntityType.TASK,
                action: SyncAction.UPSERT,
                baseVersion: 0,
                payload: {
                  title: `Race Round ${round}`,
                  taskType: 'TIME',
                  targetDurationMinutes: 30,
                },
              },
            ],
          }) as unknown as SyncRequestDto;

        const results = await Promise.allSettled([
          service.synchronize(userId, request('a')),
          service.synchronize(userId, request('b')),
        ]);

        const outputs = results
          .filter((r) => r.status === 'fulfilled')
          .map(
            (r) =>
              (r as PromiseFulfilledResult<
                Awaited<ReturnType<SyncService['synchronize']>>
              >).value,
          );

        // Both requests must complete without throwing.
        expect(outputs).toHaveLength(2);

        const appliedTotal = outputs.reduce(
          (sum, o) => sum + o.applied.filter((id) => id === taskId).length,
          0,
        );
        const duplicateTotal = outputs.reduce(
          (sum, o) => sum + o.duplicates.filter((id) => id === taskId).length,
          0,
        );
        expect(appliedTotal).toBe(1);
        expect(duplicateTotal).toBe(1);

        const taskCount = await prisma.task.count({ where: { id: taskId } });
        expect(taskCount).toBe(1);
      }
    },
  );

  it(
    'different mutationId colliding on the same business-record id is NOT reclassified as duplicate',
    { timeout: 30_000 },
    async () => {
      const taskId = `conc-collide-${randomUUID()}`;

      // First request applies a task with a mutationId.
      const first = await service.synchronize(userId, {
        batchId: `conc-batch-${randomUUID()}`,
        mutations: [
          {
            localId: taskId,
            mutationId: `conc-mut-${randomUUID()}`,
            entityType: SyncEntityType.TASK,
            action: SyncAction.UPSERT,
            baseVersion: 0,
            payload: {
              title: 'Original Task',
              taskType: 'TIME',
              targetDurationMinutes: 30,
            },
          },
        ],
      } as unknown as SyncRequestDto);
      expect(first.applied).toContain(taskId);

      // Second request uses a DIFFERENT mutationId but the same business id.
      // The ledger lookup for the new dedupeKey finds nothing, so even though
      // task.id collides, this must stay REJECTED - not a duplicate.
      const second = await service.synchronize(userId, {
        batchId: `conc-batch-${randomUUID()}`,
        mutations: [
          {
            localId: taskId,
            mutationId: `conc-mut-${randomUUID()}`,
            entityType: SyncEntityType.TASK,
            action: SyncAction.UPSERT,
            baseVersion: 0,
            payload: {
              title: 'Different Mutation Same Id',
              taskType: 'TIME',
              targetDurationMinutes: 30,
            },
          },
        ],
      } as unknown as SyncRequestDto);

      expect(second.applied).not.toContain(taskId);
      expect(second.duplicates).not.toContain(taskId);
      // The colliding mutation must be resolved as a conflict (OCC version
      // mismatch) or a rejection (unique violation) - NEVER as a duplicate.
      const conflictEntry = second.conflicts.find((c) => c.localId === taskId);
      const rejectedEntry = second.rejected.find((r) => r.localId === taskId);
      expect(conflictEntry ?? rejectedEntry).toBeDefined();

      // Exactly one task row still exists.
      const taskCount = await prisma.task.count({ where: { id: taskId } });
      expect(taskCount).toBe(1);
    },
  );

  it(
    'same mutationId from a different user is NOT acknowledged as the original duplicate',
    { timeout: 30_000 },
    async () => {
      const passwordHash = await bcrypt.hash('OtherUser@2026!', 10);
      const otherUser = await prisma.user.create({
        data: {
          email: `syncconc-other-${randomUUID().slice(0, 8)}@okoasem.test`,
          displayName: 'Sync Concurrency Other User',
          passwordHash,
          role: UserRole.STUDENT,
          status: AccountStatus.ACTIVE,
        },
      });
      const otherUserId = otherUser.id;

      try {
        const taskId = `conc-xuser-${randomUUID()}`;
        const sharedMutationId = `conc-mut-xuser-${randomUUID()}`;
        const payload = {
          title: 'Cross User Task',
          taskType: 'TIME',
          targetDurationMinutes: 30,
        };

        // Original user applies the mutation.
        const first = await service.synchronize(userId, {
          batchId: `conc-batch-${randomUUID()}`,
          mutations: [
            {
              localId: taskId,
              mutationId: sharedMutationId,
              entityType: SyncEntityType.TASK,
              action: SyncAction.UPSERT,
              baseVersion: 0,
              payload,
            },
          ],
        } as unknown as SyncRequestDto);
        expect(first.applied).toContain(taskId);

        // The dedupe key is tenant-scoped (userId:mutationId), so another user
        // submitting the same mutationId has a DIFFERENT ledger key and must
        // never be acknowledged as a duplicate of the original.
        const second = await service.synchronize(otherUserId, {
          batchId: `conc-batch-${randomUUID()}`,
          mutations: [
            {
              localId: taskId,
              mutationId: sharedMutationId,
              entityType: SyncEntityType.TASK,
              action: SyncAction.UPSERT,
              baseVersion: 0,
              payload,
            },
          ],
        } as unknown as SyncRequestDto);

        expect(second.applied).not.toContain(taskId);
        expect(second.duplicates).not.toContain(taskId);
        const rejectedEntry = second.rejected.find((r) => r.localId === taskId);
        expect(rejectedEntry).toBeDefined();

        // Original user's task untouched; no task created for the other user.
        const originalTask = await prisma.task.findFirst({
          where: { id: taskId, userId },
        });
        expect(originalTask).not.toBeNull();
        const otherTaskCount = await prisma.task.count({
          where: { id: taskId, userId: otherUserId },
        });
        expect(otherTaskCount).toBe(0);
      } finally {
        // Cleanup the extra user and any ledger rows.
        try {
          await prisma.syncProcessedMutation.deleteMany({
            where: { userId: otherUserId },
          });
          await prisma.task.deleteMany({ where: { userId: otherUserId } });
          await prisma.syncBatchLog.deleteMany({
            where: { userId: otherUserId },
          });
          await prisma.user.delete({ where: { id: otherUserId } });
        } catch {
          // best-effort
        }
      }
    },
  );
});
