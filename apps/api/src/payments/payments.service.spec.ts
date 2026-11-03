import { describe, expect, it, vi } from 'vitest';
import { PaymentTransactionStatus } from '@prisma/client';
import { PaymentsService } from './payments.service.js';
import { DarajaClient } from './daraja.client.js';
import { PrismaService } from '../prisma/prisma.service.js';

describe('PaymentsService', () => {
  it('returns the existing transaction for a repeated idempotency key', async () => {
    const existing = {
      id: 'tx-1', occurrenceId: 'occ-1', amount: 20, status: PaymentTransactionStatus.PENDING_USER_INPUT,
      phoneNumber: '254712345678', merchantRequestId: 'm-1', checkoutRequestId: 'c-1', resultCode: null,
      resultDescription: null, mpesaReceiptNumber: null, overrideType: null, partialStartTime: null,
      consumedAt: null, createdAt: new Date(), updatedAt: new Date(),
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
    const result = await service.initiate('user-1', { occurrenceId: 'occ-1', phoneNumber: '0712345678', idempotencyKey: 'attempt-1' });
    expect(result.id).toBe('tx-1');
    expect(daraja.initiateStkPush).not.toHaveBeenCalled();
  });

  it('does not acknowledge an unknown callback as a payment success', async () => {
    const prisma = { paymentTransaction: { findUnique: vi.fn().mockResolvedValue(null) } };
    const service = new PaymentsService(prisma as unknown as PrismaService, {} as DarajaClient);
    const result = await service.handleCallback({ Body: { stkCallback: { CheckoutRequestID: 'unknown', ResultCode: 0 } } });
    expect(result).toEqual({ accepted: false });
  });
});
