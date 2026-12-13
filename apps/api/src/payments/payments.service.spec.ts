import { describe, expect, it, vi } from 'vitest';
import { PaymentTransactionStatus, OccurrenceStatus } from '@prisma/client';
import {
  PaymentsService,
  PAYMENT_AMOUNT_KES,
  validatePaymentAmountConfiguration,
} from './payments.service.js';
import {
  DarajaClient,
  mapResultCodeToDescription,
  type DarajaQueryResult,
} from './daraja.client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { PaidOverrideTypeDto } from './dto/consume-entitlement.dto.js';

type TestPaymentTransaction = {
  id: string;
  userId: string;
  occurrenceId: string;
  taskId: string | null;
  occurrence?: any;
  task?: any;
  status: PaymentTransactionStatus;
  checkoutRequestId: string | null;
  merchantRequestId: string | null;
  phoneNumber: string;
  amount: number;
  resultCode: number | null;
  resultDescription: string | null;
  mpesaReceiptNumber: string | null;
  overrideType: string | null;
  partialStartTime: Date | null;
  consumedAt: Date | null;
  confirmedAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
};

const pendingTransaction = (): TestPaymentTransaction => ({
  id: 'tx-123',
  userId: 'user-1',
  occurrenceId: 'occ-1',
  taskId: null,
  status: PaymentTransactionStatus.PENDING_USER_INPUT,
  checkoutRequestId: 'checkout-123',
  merchantRequestId: 'merchant-123',
  phoneNumber: '254712345678',
  amount: 20,
  resultCode: null,
  resultDescription: null,
  mpesaReceiptNumber: null,
  overrideType: null,
  partialStartTime: null,
  consumedAt: null,
  confirmedAt: null,
  createdAt: new Date(),
  updatedAt: new Date(),
});

const verifiedResult = (
  overrides: Partial<DarajaQueryResult> = {},
): DarajaQueryResult => ({
  isPending: false,
  resultCode: 0,
  resultDescription: 'Payment confirmed successfully.',
  checkoutRequestId: 'checkout-123',
  merchantRequestId: 'merchant-123',
  ...overrides,
});

function createHarness(
  initial: TestPaymentTransaction = pendingTransaction(),
  queryResult: DarajaQueryResult = verifiedResult(),
) {
  let current = { ...initial };
  const prisma = {
    paymentTransaction: {
      findUnique: vi.fn(
        async ({
          where,
        }: {
          where: { id?: string; checkoutRequestId?: string };
        }) => {
          if (
            where.checkoutRequestId &&
            where.checkoutRequestId !== current.checkoutRequestId
          )
            return null;
          if (where.id && where.id !== current.id) return null;
          return current;
        },
      ),
      findFirst: vi.fn(async () => current),
      updateMany: vi.fn(
        async ({
          where,
          data,
        }: {
          where: { id: string; status: { in: PaymentTransactionStatus[] } };
          data: Record<string, unknown>;
        }) => {
          if (
            where.id !== current.id ||
            !where.status.in.includes(current.status)
          )
            return { count: 0 };
          current = { ...current, ...data } as typeof current;
          return { count: 1 };
        },
      ),
    },
  };
  const daraja = {
    queryStkPush: vi.fn().mockResolvedValue(queryResult),
    initiateStkPush: vi.fn(),
  };
  return {
    prisma,
    daraja,
    service: new PaymentsService(
      prisma as unknown as PrismaService,
      daraja as unknown as DarajaClient,
    ),
    current: () => current,
  };
}

const successfulCallback = (fields: Record<string, unknown> = {}) => ({
  Body: {
    stkCallback: {
      CheckoutRequestID: 'checkout-123',
      MerchantRequestID: 'merchant-123',
      ResultCode: 0,
      CallbackMetadata: {
        Item: [
          { Name: 'Amount', Value: 20 },
          { Name: 'MpesaReceiptNumber', Value: 'UNVERIFIED-RECEIPT' },
          { Name: 'PhoneNumber', Value: 254712345678 },
        ],
      },
      ...fields,
    },
  },
});

describe('PaymentsService reconciliation', () => {
  it('uses the verified Safaricom query, not callback claims, to confirm a matching KES 20 payment', async () => {
    const harness = createHarness();
    const result = await harness.service.handleCallback(
      successfulCallback({ CallbackMetadata: undefined }),
    );

    expect(result.accepted).toBe(true);
    expect(harness.daraja.queryStkPush).toHaveBeenCalledWith('checkout-123');
    expect(harness.current().status).toBe(
      PaymentTransactionStatus.PAID_AVAILABLE,
    );
    expect(harness.current().mpesaReceiptNumber).toBeUndefined();
  });

  it('does not grant PAID from a forged callback when Safaricom reports pending', async () => {
    const harness = createHarness(undefined, {
      isPending: true,
      resultCode: -1,
      resultDescription: 'Still processing.',
    });
    const result = await harness.service.handleCallback(successfulCallback());

    expect(result.accepted).toBe(true);
    expect(harness.current().status).toBe(
      PaymentTransactionStatus.PENDING_USER_INPUT,
    );
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('ignores a callback with an unknown checkout request ID', async () => {
    const harness = createHarness();
    const result = await harness.service.handleCallback(
      successfulCallback({ CheckoutRequestID: 'unknown-checkout' }),
    );

    expect(result).toEqual({ accepted: false });
    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('rejects a callback whose merchant request ID does not match the stored transaction', async () => {
    const harness = createHarness();
    const result = await harness.service.handleCallback(
      successfulCallback({ MerchantRequestID: 'wrong-merchant' }),
    );

    expect(result).toEqual({ accepted: false });
    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
    expect(harness.current().status).toBe(
      PaymentTransactionStatus.PENDING_USER_INPUT,
    );
  });

  it.each([
    ['checkout request ID', { checkoutRequestId: 'wrong-checkout' }],
    ['merchant request ID', { merchantRequestId: 'wrong-merchant' }],
  ])(
    'does not confirm a query with an incorrect %s',
    async (_label, resultFields) => {
      const harness = createHarness(undefined, verifiedResult(resultFields));
      const result = await harness.service.handleCallback(successfulCallback());

      expect(result).toEqual({ accepted: false });
      expect(harness.current().status).toBe(
        PaymentTransactionStatus.PENDING_USER_INPUT,
      );
      expect(
        harness.prisma.paymentTransaction.updateMany,
      ).not.toHaveBeenCalled();
    },
  );

  it('confirms a successful query without an STK Query amount field', async () => {
    const harness = createHarness();
    const result = await harness.service.handleCallback(
      successfulCallback({ CallbackMetadata: undefined }),
    );

    expect(result.accepted).toBe(true);
    expect(harness.current().status).toBe(
      PaymentTransactionStatus.PAID_AVAILABLE,
    );
  });

  it('rejects callback amount metadata that differs from KES 20', async () => {
    const harness = createHarness(undefined, verifiedResult({ amount: 19 }));
    const result = await harness.service.handleCallback(
      successfulCallback({
        CallbackMetadata: {
          Item: [{ Name: 'Amount', Value: 19 }],
        },
      }),
    );

    expect(result).toEqual({ accepted: false });
    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
    expect(harness.current().status).toBe(
      PaymentTransactionStatus.PENDING_USER_INPUT,
    );
  });

  it('rejects callback phone metadata that differs from the initiated phone', async () => {
    const harness = createHarness();
    const result = await harness.service.handleCallback(
      successfulCallback({
        CallbackMetadata: {
          Item: [{ Name: 'PhoneNumber', Value: 254722222222 }],
        },
      }),
    );

    expect(result).toEqual({ accepted: false });
    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
    expect(harness.current().status).toBe(
      PaymentTransactionStatus.PENDING_USER_INPUT,
    );
  });

  it('marks a verified query with the wrong amount failed without granting entitlement', async () => {
    const harness = createHarness(undefined, verifiedResult({ amount: 19 }));
    await harness.service.refresh('user-1', 'tx-123');

    expect(harness.current().status).toBe(PaymentTransactionStatus.FAILED);
    expect(harness.current().resultDescription).toContain('KES 20');
  });

  it('does not confirm a verified result for a different phone number when query supplies it', async () => {
    const harness = createHarness(
      undefined,
      verifiedResult({ phoneNumber: '254722222222' }),
    );
    await harness.service.refresh('user-1', 'tx-123');

    expect(harness.current().status).toBe(PaymentTransactionStatus.FAILED);
    expect(harness.current().resultDescription).toContain('phone number');
  });

  it('leaves status unresolved when Safaricom query is unavailable', async () => {
    const harness = createHarness();
    harness.daraja.queryStkPush.mockRejectedValue(new Error('Unavailable'));

    const refreshed = await harness.service.refresh('user-1', 'tx-123');

    expect(refreshed.status).toBe(PaymentTransactionStatus.PENDING_USER_INPUT);
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('leaves status unresolved when Safaricom query reports pending', async () => {
    const harness = createHarness(undefined, {
      isPending: true,
      resultCode: -1,
      resultDescription: 'Still processing.',
    });

    const refreshed = await harness.service.refresh('user-1', 'tx-123');

    expect(refreshed.status).toBe(PaymentTransactionStatus.PENDING_USER_INPUT);
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('marks a transaction failed only after an authoritative query reports failure', async () => {
    const harness = createHarness(
      undefined,
      verifiedResult({ resultCode: 1032, resultDescription: 'Cancelled.' }),
    );
    const refreshed = await harness.service.refresh('user-1', 'tx-123');

    expect(refreshed.status).toBe(PaymentTransactionStatus.FAILED);
    expect(harness.current().resultCode).toBe(1032);
  });

  it('does not confirm payment when authoritative query returns a non-zero ResultCode', async () => {
    const harness = createHarness(
      undefined,
      verifiedResult({ resultCode: 1032, resultDescription: 'Cancelled.' }),
    );
    const result = await harness.service.handleCallback(successfulCallback());

    expect(result.accepted).toBe(true);
    expect(harness.current().status).toBe(PaymentTransactionStatus.FAILED);
  });

  it('does not call Safaricom or mutate a transaction after duplicate successful callbacks', async () => {
    const harness = createHarness({
      ...pendingTransaction(),
      status: PaymentTransactionStatus.PAID_AVAILABLE,
    });

    await harness.service.handleCallback(successfulCallback());

    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('does not call Safaricom or mutate a transaction after duplicate failed callbacks', async () => {
    const harness = createHarness({
      ...pendingTransaction(),
      status: PaymentTransactionStatus.FAILED,
    });

    await harness.service.handleCallback(successfulCallback());

    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('does not allow FAILED to transition to PAID_AVAILABLE through callback replay', async () => {
    const harness = createHarness({
      ...pendingTransaction(),
      status: PaymentTransactionStatus.FAILED,
    });
    await harness.service.handleCallback(successfulCallback());

    expect(harness.current().status).toBe(PaymentTransactionStatus.FAILED);
    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
  });

  it('does not allow PAID_AVAILABLE to transition to FAILED through delayed callback replay', async () => {
    const harness = createHarness(
      {
        ...pendingTransaction(),
        status: PaymentTransactionStatus.PAID_AVAILABLE,
      },
      verifiedResult({ resultCode: 1032 }),
    );
    await harness.service.handleCallback(
      successfulCallback({ ResultCode: 1032, CallbackMetadata: undefined }),
    );

    expect(harness.current().status).toBe(
      PaymentTransactionStatus.PAID_AVAILABLE,
    );
    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
  });

  it('does not reconcile a consumed transaction after callback replay', async () => {
    const harness = createHarness({
      ...pendingTransaction(),
      status: PaymentTransactionStatus.CONSUMED,
    });
    await harness.service.handleCallback(successfulCallback());

    expect(harness.current().status).toBe(PaymentTransactionStatus.CONSUMED);
    expect(harness.daraja.queryStkPush).not.toHaveBeenCalled();
  });

  it('allows a later authoritative success after a temporary query outage left the transaction unresolved', async () => {
    const harness = createHarness();
    harness.daraja.queryStkPush.mockRejectedValueOnce(
      new Error('Temporary outage'),
    );
    await harness.service.refresh('user-1', 'tx-123');
    harness.daraja.queryStkPush.mockResolvedValueOnce(verifiedResult());

    const refreshed = await harness.service.refresh('user-1', 'tx-123');

    expect(refreshed.status).toBe(PaymentTransactionStatus.PAID_AVAILABLE);
  });

  it('uses conditional state updates so concurrent callback and refresh cannot overwrite the first terminal result', async () => {
    const harness = createHarness();
    let releaseQueries!: () => void;
    let queryCount = 0;
    const queryBarrier = new Promise<void>((resolve) => {
      releaseQueries = resolve;
    });
    harness.daraja.queryStkPush.mockImplementation(async () => {
      queryCount++;
      await queryBarrier;
      return queryCount === 1
        ? verifiedResult()
        : verifiedResult({ resultCode: 1032, resultDescription: 'Cancelled.' });
    });

    const callback = harness.service.handleCallback(successfulCallback());
    const refresh = harness.service.refresh('user-1', 'tx-123');
    await Promise.resolve();
    await Promise.resolve();
    releaseQueries();
    await Promise.all([callback, refresh]);

    expect([
      PaymentTransactionStatus.PAID_AVAILABLE,
      PaymentTransactionStatus.FAILED,
    ]).toContain(harness.current().status);
    expect(harness.prisma.paymentTransaction.updateMany).toHaveBeenCalledTimes(
      2,
    );
    const updateCounts = await Promise.all(
      harness.prisma.paymentTransaction.updateMany.mock.results.map(
        (result) => result.value,
      ),
    );
    expect(
      updateCounts.reduce((total, result) => total + result.count, 0),
    ).toBe(1);
  });

  it('does not transition a transaction whose stored amount is not exactly KES 20', async () => {
    const harness = createHarness({ ...pendingTransaction(), amount: 19 });
    await harness.service.refresh('user-1', 'tx-123');

    expect(harness.current().status).toBe(PaymentTransactionStatus.FAILED);
    expect(harness.current().resultDescription).toContain(
      'Stored payment amount',
    );
  });

  it('stores KES 20 and sends KES 20 when initiating a payment', async () => {
    const occurrence = { id: 'occ-1', status: 'PENDING' };
    const created = {
      ...pendingTransaction(),
      status: PaymentTransactionStatus.DISPATCHING,
      checkoutRequestId: null,
      merchantRequestId: null,
    };
    const updateResult = {
      ...created,
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
    };
    const paymentTransaction = {
      count: vi.fn().mockResolvedValue(0),
      findUnique: vi.fn().mockResolvedValue(null),
      findFirst: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockResolvedValue(created),
      update: vi.fn().mockResolvedValue(updateResult),
    };
    const prisma = {
      scheduleOccurrence: { findFirst: vi.fn().mockResolvedValue(occurrence) },
      paymentTransaction,
    };
    const daraja = {
      initiateStkPush: vi.fn().mockResolvedValue({
        merchantRequestId: 'merchant-123',
        checkoutRequestId: 'checkout-123',
        responseDescription: 'Accepted.',
      }),
    };
    const service = new PaymentsService(
      prisma as unknown as PrismaService,
      daraja as unknown as DarajaClient,
    );

    await service.initiate('user-1', {
      occurrenceId: 'occ-1',
      phoneNumber: '0712345678',
      idempotencyKey: 'attempt-1',
    });

    expect(Number(paymentTransaction.create.mock.calls[0][0].data.amount)).toBe(
      PAYMENT_AMOUNT_KES,
    );
    expect(daraja.initiateStkPush).toHaveBeenCalledWith(
      '254712345678',
      PAYMENT_AMOUNT_KES,
      expect.any(String),
    );
  });
});

describe('payment amount configuration', () => {
  it('accepts the fixed KES 20 value and the default', () => {
    expect(validatePaymentAmountConfiguration('20')).toBe(20);
    expect(validatePaymentAmountConfiguration()).toBe(20);
  });

  it.each(['19', '21', '0', 'not-a-number'])(
    'rejects configured amount %s',
    (value) => {
      expect(() => validatePaymentAmountConfiguration(value)).toThrow(
        'must be exactly 20',
      );
    },
  );
});

describe('mapResultCodeToDescription', () => {
  it('maps known Safaricom ResultCodes to clear human-readable messages', () => {
    expect(mapResultCodeToDescription(0)).toBe(
      'Payment confirmed successfully.',
    );
    expect(mapResultCodeToDescription(1)).toBe(
      'Insufficient M-Pesa account balance.',
    );
    expect(mapResultCodeToDescription(1032)).toBe(
      'Payment request was cancelled by the user.',
    );
    expect(mapResultCodeToDescription(2001)).toBe(
      'Incorrect M-Pesa PIN or invalid initiator information.',
    );
    expect(mapResultCodeToDescription(1037)).toBe(
      'M-Pesa prompt timed out. Could not reach user phone.',
    );
  });
});

describe('Batch 2A override consumption', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date('2026-12-01T06:30:00.000Z')); // 09:30 EAT on occurrence day
  });
  afterEach(() => {
    vi.useRealTimers();
  });
  function makePayment(overrides: Partial<TestPaymentTransaction> = {}) {
    return {
      ...pendingTransaction(),
      status: PaymentTransactionStatus.PAID_AVAILABLE,
      amount: 20,
      task: { id: 'task-1', taskType: 'TIME', targetDurationMinutes: 45 },
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: new Date('2026-12-01T06:00:00.000Z'), // 09:00 EAT
        actualEndTime: new Date('2026-12-01T20:59:00.000Z'), // 23:59 EAT
        timezone: 'Africa/Nairobi',
        template: {
          startTime: '09:00',
          endTime: '23:59',
          timezone: 'Africa/Nairobi',
        },
      },
      ...overrides,
    } as TestPaymentTransaction & { task: any; occurrence: any };
  }

  function makeHarness(
    payment: any,
    consumedCount = 0,
    candidates: any[] = [],
  ) {
    let current = { ...payment };
    const prisma: any = {
      paymentTransaction: {
        findFirst: vi.fn(async () => current),
        findUnique: vi.fn(async () => current),
        count: vi.fn(async () => consumedCount),
        update: vi.fn(async ({ data }: any) => {
          current = { ...current, ...data };
          return current;
        }),
        updateMany: vi.fn(async ({ where, data }: any) => {
          const statusOk =
            where.status === current.status ||
            (where.status?.in && where.status.in.includes(current.status));
          const consumedAtOk =
            where.consumedAt === undefined || where.consumedAt === null
              ? current.consumedAt == null
              : current.consumedAt === where.consumedAt;
          const userOk =
            where.userId === undefined || where.userId === current.userId;
          if (
            where.id !== current.id ||
            !statusOk ||
            !consumedAtOk ||
            !userOk
          ) {
            return { count: 0 };
          }
          current = { ...current, ...data };
          return { count: 1 };
        }),
      },
      scheduleOccurrence: {
        findMany: vi.fn(async () => candidates),
        update: vi.fn(async ({ data }: any) => {
          current.occurrence = { ...current.occurrence, ...data };
          return current.occurrence;
        }),
      },
      overrideRecord: {
        create: vi.fn(async ({ data }: any) => ({ id: 'override-1', ...data })),
      },
      $transaction: vi.fn(async (cb: any) => cb(prisma)),
    };
    const daraja = { queryStkPush: vi.fn(), initiateStkPush: vi.fn() };
    return {
      prisma,
      daraja,
      service: new PaymentsService(prisma as any, daraja as any),
      current: () => current,
    };
  }

  it('consumes a valid PAID_AVAILABLE payment for FULL override', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    const result = await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.FULL,
    });
    expect(result.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);
    expect(harness.prisma.overrideRecord.create).toHaveBeenCalled();
    expect(harness.prisma.scheduleOccurrence.update).toHaveBeenCalled();
  });

  it('rejects pending payment consumption', async () => {
    const payment = makePayment({
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
    });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('Payment is not confirmed');
  });

  it('rejects failed payment consumption', async () => {
    const payment = makePayment({ status: PaymentTransactionStatus.FAILED });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('Payment is not confirmed');
  });

  it('rejects already consumed payment', async () => {
    const payment = makePayment({
      status: PaymentTransactionStatus.CONSUMED,
      consumedAt: new Date(),
    });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('already been consumed');
  });

  it('rejects wrong user', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    harness.prisma.paymentTransaction.findFirst.mockResolvedValue(null);
    await expect(
      harness.service.consume('wrong-user', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('Payment transaction not found');
  });

  it('rejects non-KES-20 payment', async () => {
    const payment = makePayment({ amount: 19 });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('KES 20');
  });

  it('enforces the three-override limit', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment, 3);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('override limit');
  });

  it('accepts a partial override with exactly 30 minutes', async () => {
    const payment = makePayment({
      task: { id: 'task-1', taskType: 'TIME', targetDurationMinutes: 30 },
    });
    const harness = makeHarness(payment);
    const result = await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.PARTIAL,
      newStartTime: '2026-12-01T20:00:00.000Z',
    });
    expect(result.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);
    const update =
      harness.prisma.scheduleOccurrence.update.mock.calls[0][0].data;
    expect(update.actualStartTime).toBeInstanceOf(Date);
    expect(update.actualEndTime).toBeInstanceOf(Date);
  });

  it('rejects a partial override below 30 minutes', async () => {
    const payment = makePayment({
      task: { id: 'task-1', taskType: 'TIME', targetDurationMinutes: 20 },
    });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-01T20:00:00.000Z',
      }),
    ).rejects.toThrow('30 minutes');
  });

  it('rejects a cross-day partial override', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-02T20:00:00.000Z',
      }),
    ).rejects.toThrow('occurrence date');
  });

  it('rejects a partial override that overlaps another occurrence', async () => {
    // occurrence day 2026-12-01, timezone Africa/Nairobi (UTC+3)
    // candidate: 20:30-21:30 EAT = 17:30Z-18:30Z
    // new start: 20:15 EAT = 17:15Z, duration 45m => ends 21:00 EAT = 18:00Z (overlaps)
    const payment = makePayment();
    const candidate = {
      id: 'occ-2',
      userId: 'user-1',
      scheduledDate: '2026-12-01',
      status: 'PENDING',
      actualStartTime: new Date('2026-12-01T17:30:00.000Z'),
      actualEndTime: new Date('2026-12-01T18:30:00.000Z'),
      timezone: 'Africa/Nairobi',
      template: {
        startTime: '20:30',
        endTime: '21:30',
        timezone: 'Africa/Nairobi',
      },
    };
    const harness = makeHarness(payment, 0, [candidate]);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-01T17:15:00.000Z',
      }),
    ).rejects.toThrow('overlaps');
  });

  it('handles null actual times safely during overlap checking', async () => {
    const payment = makePayment({
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: null,
        actualEndTime: null,
        timezone: 'Africa/Nairobi',
        template: {
          startTime: '09:00',
          endTime: '23:59',
          timezone: 'Africa/Nairobi',
        },
      },
    });
    const candidate = {
      id: 'occ-2',
      userId: 'user-1',
      scheduledDate: '2026-12-01',
      status: 'PENDING',
      actualStartTime: null,
      actualEndTime: null,
      timezone: 'Africa/Nairobi',
      template: {
        startTime: '22:00',
        endTime: '23:00',
        timezone: 'Africa/Nairobi',
      },
    };
    const harness = makeHarness(payment, 0, [candidate]);
    const result = await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.PARTIAL,
      newStartTime: '2026-12-01T20:00:00.000Z',
    });
    expect(result.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);
  });

  it('enforces the 30-minute minimum for movement tasks with time enforcement enabled', async () => {
    const payment = makePayment({
      task: {
        id: 'task-1',
        taskType: 'MOVEMENT',
        targetDurationMinutes: 20,
        enforceWithTime: true,
      },
    });
    const harness = makeHarness(payment);

    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-01T17:00:00.000Z',
      }),
    ).rejects.toThrow('30 minutes');
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('does not consume payment twice on retry', async () => {
    const payment = makePayment({
      status: PaymentTransactionStatus.CONSUMED,
      consumedAt: new Date(),
    });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('already been consumed');
    expect(harness.prisma.overrideRecord.create).not.toHaveBeenCalled();
  });

  it('FULL override records an override and does not affect future occurrences', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.FULL,
    });
    const update =
      harness.prisma.scheduleOccurrence.update.mock.calls[0][0].data;
    expect(update.status).toBe(OccurrenceStatus.CANCELLED);
    expect(harness.prisma.scheduleOccurrence.findMany).not.toHaveBeenCalled();
  });
});

describe('Batch 2B integrity corrections', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date('2026-12-01T06:30:00.000Z')); // 09:30 EAT
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  function makePayment(overrides: Partial<TestPaymentTransaction> = {}) {
    return {
      ...pendingTransaction(),
      status: PaymentTransactionStatus.PAID_AVAILABLE,
      amount: 20,
      task: { id: 'task-1', taskType: 'TIME', targetDurationMinutes: 45 },
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: new Date('2026-12-01T06:00:00.000Z'),
        actualEndTime: new Date('2026-12-01T20:59:00.000Z'),
        timezone: 'Africa/Nairobi',
        template: {
          startTime: '09:00',
          endTime: '23:59',
          timezone: 'Africa/Nairobi',
        },
      },
      ...overrides,
    } as TestPaymentTransaction & { task: any; occurrence: any };
  }

  function makeHarness(
    payment: any,
    opts: {
      consumedCount?: number;
      candidates?: any[];
      updateManyCount?: number;
      failOverrideCreate?: boolean;
      failOccurrenceUpdate?: boolean;
    } = {},
  ) {
    let current = { ...payment };
    const prisma: any = {
      paymentTransaction: {
        findFirst: vi.fn(async () => current),
        findUnique: vi.fn(async () => current),
        count: vi.fn(async () => opts.consumedCount ?? 0),
        update: vi.fn(async ({ data }: any) => {
          current = { ...current, ...data };
          return current;
        }),
        updateMany: vi.fn(async ({ where, data }: any) => {
          const forced = opts.updateManyCount;
          if (forced !== undefined) {
            if (forced > 0) current = { ...current, ...data };
            return { count: forced };
          }
          const statusOk =
            where.status === current.status ||
            (where.status?.in && where.status.in.includes(current.status));
          const consumedAtOk =
            where.consumedAt === undefined
              ? true
              : where.consumedAt === null
                ? current.consumedAt == null
                : current.consumedAt === where.consumedAt;
          const userOk =
            where.userId === undefined || where.userId === current.userId;
          if (where.id !== current.id || !statusOk || !consumedAtOk || !userOk)
            return { count: 0 };
          current = { ...current, ...data };
          return { count: 1 };
        }),
      },
      scheduleOccurrence: {
        findMany: vi.fn(async () => opts.candidates ?? []),
        update: vi.fn(async ({ data }: any) => {
          if (opts.failOccurrenceUpdate)
            throw new Error('occurrence update failed');
          current.occurrence = { ...current.occurrence, ...data };
          return current.occurrence;
        }),
      },
      overrideRecord: {
        create: vi.fn(async ({ data }: any) => {
          if (opts.failOverrideCreate)
            throw new Error('override create failed');
          return { id: 'override-1', ...data };
        }),
      },
      $transaction: vi.fn(async (cb: any) => cb(prisma)),
    };
    const daraja = { queryStkPush: vi.fn(), initiateStkPush: vi.fn() };
    return {
      prisma,
      daraja,
      service: new PaymentsService(prisma as any, daraja as any),
      current: () => current,
    };
  }

  it('conditional update requires PAID_AVAILABLE and consumedAt null (zero rows aborts)', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment, { updateManyCount: 0 });
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('no longer available');
    expect(harness.prisma.paymentTransaction.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          id: payment.id,
          userId: 'user-1',
          status: PaymentTransactionStatus.PAID_AVAILABLE,
          consumedAt: null,
        }),
      }),
    );
    expect(harness.prisma.overrideRecord.create).not.toHaveBeenCalled();
    expect(harness.prisma.scheduleOccurrence.update).not.toHaveBeenCalled();
  });

  it('does not create override when conditional consume fails', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment, { updateManyCount: 0 });
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toBeTruthy();
    expect(harness.prisma.overrideRecord.create).not.toHaveBeenCalled();
  });

  it('failure during override creation propagates (transaction rolls back atomically in real DB)', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment, { failOverrideCreate: true });
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('override create failed');
    // Unit-test level: we can only assert the error surfaced. Atomic rollback is a DB transaction guarantee.
  });

  it('failure during occurrence update propagates (transaction rolls back atomically in real DB)', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment, { failOccurrenceUpdate: true });
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('occurrence update failed');
  });

  it('rejects PARTIAL when schedule timezone is missing (NULL) and does not consume payment', async () => {
    const payment = makePayment({
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: null,
        actualEndTime: null,
        timezone: null,
        template: { startTime: '09:00', endTime: '23:59', timezone: null },
      },
    });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-01T17:00:00.000Z',
      }),
    ).rejects.toThrow(/timezone/i);
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
    expect(harness.prisma.overrideRecord.create).not.toHaveBeenCalled();
  });

  it('allows FULL override when schedule timezone is missing (NULL)', async () => {
    const payment = makePayment({
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: null,
        actualEndTime: null,
        timezone: null,
        template: { startTime: '09:00', endTime: '23:59', timezone: null },
      },
    });
    const harness = makeHarness(payment);
    const result = await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.FULL,
    });
    expect(result.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);
    expect(harness.prisma.overrideRecord.create).toHaveBeenCalled();
  });

  it('rejects PARTIAL when timezone is invalid and does not consume payment', async () => {
    const payment = makePayment({
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: null,
        actualEndTime: null,
        timezone: 'Not/AZone',
        template: {
          startTime: '09:00',
          endTime: '23:59',
          timezone: 'Not/AZone',
        },
      },
    });
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-01T17:00:00.000Z',
      }),
    ).rejects.toThrow(/timezone/i);
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });

  it('rejects cross-day PARTIAL in schedule local timezone (next day)', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-02T06:00:00.000Z', // 2026-12-02 in Nairobi
      }),
    ).rejects.toThrow(/occurrence date/i);
  });

  it('rejects previous-day PARTIAL in schedule local timezone', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-11-30T20:00:00.000Z',
      }),
    ).rejects.toThrow(/occurrence date|future/i);
  });

  it('accepts a same-day PARTIAL near midnight in schedule local timezone', async () => {
    // 23:00 EAT on 2026-12-01 = 20:00:00Z; duration 30m => ends 23:30 EAT, still same day
    const payment = makePayment({
      task: { id: 'task-1', taskType: 'TIME', targetDurationMinutes: 30 },
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: new Date('2026-12-01T06:00:00.000Z'),
        actualEndTime: new Date('2026-12-01T20:59:00.000Z'), // 23:59 EAT
        timezone: 'Africa/Nairobi',
        template: {
          startTime: '09:00',
          endTime: '23:59',
          timezone: 'Africa/Nairobi',
        },
      },
    });
    const harness = makeHarness(payment);
    const result = await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.PARTIAL,
      newStartTime: '2026-12-01T20:00:00.000Z', // 23:00 EAT
    });
    expect(result.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);
  });

  it('allows movement-only PARTIAL below 30 minutes when time enforcement is not enabled', async () => {
    const payment = makePayment({
      task: { id: 'task-1', taskType: 'MOVEMENT', targetDurationMinutes: 10 },
    });
    const harness = makeHarness(payment);
    const result = await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.PARTIAL,
      newStartTime: '2026-12-01T17:00:00.000Z',
    });
    expect(result.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);
  });

  it('rejects adjacent? no - allows adjacent intervals (end == start) without overlap', async () => {
    // candidate ends 20:15 EAT (17:15Z), new starts 20:15 EAT => adjacent, allowed
    const payment = makePayment({
      task: { id: 'task-1', taskType: 'TIME', targetDurationMinutes: 30 },
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: new Date('2026-12-01T06:00:00.000Z'),
        actualEndTime: new Date('2026-12-01T20:59:00.000Z'),
        timezone: 'Africa/Nairobi',
        template: {
          startTime: '09:00',
          endTime: '23:59',
          timezone: 'Africa/Nairobi',
        },
      },
    });
    const candidate = {
      id: 'occ-2',
      userId: 'user-1',
      scheduledDate: '2026-12-01',
      status: 'PENDING',
      actualStartTime: new Date('2026-12-01T16:00:00.000Z'), // 19:00 EAT
      actualEndTime: new Date('2026-12-01T17:15:00.000Z'), // 20:15 EAT
      timezone: 'Africa/Nairobi',
      template: {
        startTime: '19:00',
        endTime: '20:15',
        timezone: 'Africa/Nairobi',
      },
    };
    const harness = makeHarness(payment, { candidates: [candidate] });
    const result = await harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.PARTIAL,
      newStartTime: '2026-12-01T17:15:00.000Z', // starts exactly when candidate ends
    });
    expect(result.transaction.status).toBe(PaymentTransactionStatus.CONSUMED);
  });

  it('returns controlled retryable error on Prisma P2034 serialization conflict', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    const p2034 = Object.assign(new Error('Serialization failure'), {
      code: 'P2034',
    });
    harness.prisma.$transaction.mockRejectedValue(p2034);
    const consumption = harness.service.consume('user-1', 'tx-123', {
      overrideType: PaidOverrideTypeDto.FULL,
    });
    const rejection = expect(consumption).rejects.toThrow(/temporarily busy/i);
    await vi.runAllTimersAsync();
    await rejection;
    // bounded retries: initial + 2 retries = 3 attempts
    expect(harness.prisma.$transaction).toHaveBeenCalledTimes(3);
  });

  it('does not retry non-P2034 errors', async () => {
    const payment = makePayment();
    const harness = makeHarness(payment);
    harness.prisma.$transaction.mockRejectedValue(new Error('db down'));
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.FULL,
      }),
    ).rejects.toThrow('db down');
    expect(harness.prisma.$transaction).toHaveBeenCalledTimes(1);
  });

  it('rejects PARTIAL when overlapping candidate has no timezone and null actuals (cannot safely fallback)', async () => {
    const payment = makePayment();
    const candidate = {
      id: 'occ-2',
      userId: 'user-1',
      scheduledDate: '2026-12-01',
      status: 'PENDING',
      actualStartTime: null,
      actualEndTime: null,
      timezone: null,
      template: { startTime: '20:00', endTime: '21:00', timezone: null },
    };
    const harness = makeHarness(payment, { candidates: [candidate] });
    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-01T17:15:00.000Z',
      }),
    ).rejects.toThrow(/timezone/i);
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
    expect(harness.prisma.overrideRecord.create).not.toHaveBeenCalled();
  });

  it('detects an overlap across adjacent local dates in different timezones', async () => {
    const payment = makePayment({
      occurrence: {
        id: 'occ-1',
        userId: 'user-1',
        scheduledDate: '2026-12-01',
        status: 'PENDING',
        actualStartTime: new Date('2026-12-01T12:00:00.000Z'),
        actualEndTime: new Date('2026-12-02T11:59:00.000Z'),
        timezone: 'Etc/GMT+12',
        template: {
          startTime: '00:00',
          endTime: '23:59',
          timezone: 'Etc/GMT+12',
        },
      },
    });
    const candidate = {
      id: 'occ-2',
      userId: 'user-1',
      scheduledDate: '2026-12-03',
      status: 'PENDING',
      actualStartTime: null,
      actualEndTime: null,
      timezone: 'Pacific/Kiritimati',
      template: {
        startTime: '00:00',
        endTime: '00:30',
        timezone: 'Pacific/Kiritimati',
      },
    };
    const harness = makeHarness(payment, { candidates: [candidate] });

    await expect(
      harness.service.consume('user-1', 'tx-123', {
        overrideType: PaidOverrideTypeDto.PARTIAL,
        newStartTime: '2026-12-02T10:00:00.000Z',
      }),
    ).rejects.toThrow(/overlaps/i);
    expect(harness.prisma.paymentTransaction.updateMany).not.toHaveBeenCalled();
  });
});
