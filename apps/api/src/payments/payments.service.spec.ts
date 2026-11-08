import { describe, expect, it, vi } from 'vitest';
import { PaymentTransactionStatus } from '@prisma/client';
import { PaymentsService } from './payments.service.js';
import { DarajaClient, mapResultCodeToDescription } from './daraja.client.js';
import { PrismaService } from '../prisma/prisma.service.js';

describe('PaymentsService', () => {
  it('returns the existing transaction for a repeated idempotency key', async () => {
    const existing = {
      id: 'tx-1',
      occurrenceId: 'occ-1',
      taskId: null,
      amount: 20,
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
      phoneNumber: '254712345678',
      merchantRequestId: 'm-1',
      checkoutRequestId: 'c-1',
      resultCode: null,
      resultDescription: null,
      mpesaReceiptNumber: null,
      overrideType: null,
      partialStartTime: null,
      consumedAt: null,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    const prisma = {
      scheduleOccurrence: { findFirst: vi.fn().mockResolvedValue({ id: 'occ-1', status: 'PENDING' }) },
      paymentTransaction: {
        count: vi.fn().mockResolvedValue(0),
        findUnique: vi.fn().mockResolvedValue(existing),
        findFirst: vi.fn(),
        create: vi.fn(),
      },
    };
    const daraja = { initiateStkPush: vi.fn() };
    const service = new PaymentsService(prisma as unknown as PrismaService, daraja as unknown as DarajaClient);
    const result = await service.initiate('user-1', {
      occurrenceId: 'occ-1',
      phoneNumber: '0712345678',
      idempotencyKey: 'attempt-1',
    });
    expect(result.id).toBe('tx-1');
    expect(daraja.initiateStkPush).not.toHaveBeenCalled();
  });

  it('does not acknowledge an unknown callback as a payment success', async () => {
    const prisma = { paymentTransaction: { findUnique: vi.fn().mockResolvedValue(null) } };
    const service = new PaymentsService(prisma as unknown as PrismaService, {} as DarajaClient);
    const result = await service.handleCallback({
      Body: { stkCallback: { CheckoutRequestID: 'unknown', ResultCode: 0 } },
    });
    expect(result).toEqual({ accepted: false });
  });

  it('marks transaction as PAID_AVAILABLE and saves receipt on successful callback (ResultCode: 0)', async () => {
    const existing = {
      id: 'tx-123',
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
      checkoutRequestId: 'ws_CO_123',
    };
    const updateMock = vi.fn().mockResolvedValue({});
    const prisma = {
      paymentTransaction: {
        findUnique: vi.fn().mockResolvedValue(existing),
        update: updateMock,
      },
    };
    const service = new PaymentsService(prisma as unknown as PrismaService, {} as DarajaClient);
    const callbackPayload = {
      Body: {
        stkCallback: {
          MerchantRequestID: 'm-123',
          CheckoutRequestID: 'ws_CO_123',
          ResultCode: 0,
          ResultDesc: 'The service request is processed successfully.',
          CallbackMetadata: {
            Item: [
              { Name: 'Amount', Value: 20 },
              { Name: 'MpesaReceiptNumber', Value: 'QWE123RTY' },
              { Name: 'PhoneNumber', Value: 254712345678 },
            ],
          },
        },
      },
    };
    const result = await service.handleCallback(callbackPayload);
    expect(result.accepted).toBe(true);
    expect(updateMock).toHaveBeenCalledWith({
      where: { id: 'tx-123' },
      data: expect.objectContaining({
        status: PaymentTransactionStatus.PAID_AVAILABLE,
        resultCode: 0,
        resultDescription: 'Payment confirmed successfully.',
        mpesaReceiptNumber: 'QWE123RTY',
      }),
    });
  });

  it('marks transaction as FAILED on failed callback (e.g. ResultCode: 2001 wrong PIN)', async () => {
    const existing = {
      id: 'tx-123',
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
      checkoutRequestId: 'ws_CO_123',
    };
    const updateMock = vi.fn().mockResolvedValue({});
    const prisma = {
      paymentTransaction: {
        findUnique: vi.fn().mockResolvedValue(existing),
        update: updateMock,
      },
    };
    const service = new PaymentsService(prisma as unknown as PrismaService, {} as DarajaClient);
    const callbackPayload = {
      Body: {
        stkCallback: {
          MerchantRequestID: 'm-123',
          CheckoutRequestID: 'ws_CO_123',
          ResultCode: 2001,
          ResultDesc: 'The initiator information that was submitted is invalid.',
        },
      },
    };
    const result = await service.handleCallback(callbackPayload);
    expect(result.accepted).toBe(true);
    expect(updateMock).toHaveBeenCalledWith({
      where: { id: 'tx-123' },
      data: expect.objectContaining({
        status: PaymentTransactionStatus.FAILED,
        resultCode: 2001,
      }),
    });
  });

  it('handles duplicate callbacks idempotently without modifying already confirmed transaction', async () => {
    const existing = {
      id: 'tx-123',
      status: PaymentTransactionStatus.PAID_AVAILABLE,
      checkoutRequestId: 'ws_CO_123',
    };
    const updateMock = vi.fn();
    const prisma = {
      paymentTransaction: {
        findUnique: vi.fn().mockResolvedValue(existing),
        update: updateMock,
      },
    };
    const service = new PaymentsService(prisma as unknown as PrismaService, {} as DarajaClient);
    const callbackPayload = {
      Body: {
        stkCallback: {
          CheckoutRequestID: 'ws_CO_123',
          ResultCode: 0,
        },
      },
    };
    const result = await service.handleCallback(callbackPayload);
    expect(result.accepted).toBe(true);
    expect(updateMock).not.toHaveBeenCalled();
  });

  it('refresh reconciles status to PAID_AVAILABLE when STK query succeeds', async () => {
    const existing = {
      id: 'tx-123',
      userId: 'user-1',
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
      checkoutRequestId: 'ws_CO_123',
      amount: 20,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    const updateMock = vi.fn().mockResolvedValue({
      ...existing,
      status: PaymentTransactionStatus.PAID_AVAILABLE,
      resultCode: 0,
      resultDescription: 'Payment confirmed successfully.',
    });
    const prisma = {
      paymentTransaction: {
        findFirst: vi.fn().mockResolvedValue(existing),
        update: updateMock,
      },
    };
    const daraja = {
      queryStkPush: vi.fn().mockResolvedValue({
        isPending: false,
        resultCode: 0,
        resultDescription: 'Payment confirmed successfully.',
        receiptNumber: 'REC12345',
      }),
    };
    const service = new PaymentsService(prisma as unknown as PrismaService, daraja as unknown as DarajaClient);
    const refreshed = await service.refresh('user-1', 'tx-123');
    expect(refreshed.status).toBe(PaymentTransactionStatus.PAID_AVAILABLE);
    expect(updateMock).toHaveBeenCalledWith({
      where: { id: 'tx-123' },
      data: expect.objectContaining({
        status: PaymentTransactionStatus.PAID_AVAILABLE,
        resultCode: 0,
      }),
    });
  });

  it('refresh reconciles status to FAILED when STK query reports failure (e.g. wrong PIN code 2001)', async () => {
    const existing = {
      id: 'tx-123',
      userId: 'user-1',
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
      checkoutRequestId: 'ws_CO_123',
      amount: 20,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    const updateMock = vi.fn().mockResolvedValue({
      ...existing,
      status: PaymentTransactionStatus.FAILED,
      resultCode: 2001,
      resultDescription: 'Incorrect M-Pesa PIN or invalid initiator information.',
    });
    const prisma = {
      paymentTransaction: {
        findFirst: vi.fn().mockResolvedValue(existing),
        update: updateMock,
      },
    };
    const daraja = {
      queryStkPush: vi.fn().mockResolvedValue({
        isPending: false,
        resultCode: 2001,
        resultDescription: 'Incorrect M-Pesa PIN or invalid initiator information.',
      }),
    };
    const service = new PaymentsService(prisma as unknown as PrismaService, daraja as unknown as DarajaClient);
    const refreshed = await service.refresh('user-1', 'tx-123');
    expect(refreshed.status).toBe(PaymentTransactionStatus.FAILED);
    expect(updateMock).toHaveBeenCalledWith({
      where: { id: 'tx-123' },
      data: expect.objectContaining({
        status: PaymentTransactionStatus.FAILED,
        resultCode: 2001,
      }),
    });
  });

  it('refresh keeps status unchanged when STK query reports transaction still pending/processing', async () => {
    const existing = {
      id: 'tx-123',
      userId: 'user-1',
      status: PaymentTransactionStatus.PENDING_USER_INPUT,
      checkoutRequestId: 'ws_CO_123',
      amount: 20,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    const updateMock = vi.fn();
    const prisma = {
      paymentTransaction: {
        findFirst: vi.fn().mockResolvedValue(existing),
        update: updateMock,
      },
    };
    const daraja = {
      queryStkPush: vi.fn().mockResolvedValue({
        isPending: true,
        resultCode: -1,
        resultDescription: 'Transaction is currently being processed by user.',
      }),
    };
    const service = new PaymentsService(prisma as unknown as PrismaService, daraja as unknown as DarajaClient);
    const refreshed = await service.refresh('user-1', 'tx-123');
    expect(refreshed.status).toBe(PaymentTransactionStatus.PENDING_USER_INPUT);
    expect(updateMock).not.toHaveBeenCalled();
  });
});

describe('mapResultCodeToDescription', () => {
  it('maps known Safaricom ResultCodes to clear human-readable messages', () => {
    expect(mapResultCodeToDescription(0)).toBe('Payment confirmed successfully.');
    expect(mapResultCodeToDescription(1)).toBe('Insufficient M-Pesa account balance.');
    expect(mapResultCodeToDescription(1032)).toBe('Payment request was cancelled by the user.');
    expect(mapResultCodeToDescription(2001)).toBe('Incorrect M-Pesa PIN or invalid initiator information.');
    expect(mapResultCodeToDescription(1037)).toBe('M-Pesa prompt timed out. Could not reach user phone.');
  });
});
