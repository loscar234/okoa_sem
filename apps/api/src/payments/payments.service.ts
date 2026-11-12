import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { PaymentTransactionStatus, Prisma, PaidOverrideType, OccurrenceStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { DarajaClient, mapResultCodeToDescription } from './daraja.client.js';
import { ConsumeEntitlementDto, PaidOverrideTypeDto } from './dto/consume-entitlement.dto.js';
import { InitiatePaymentDto } from './dto/initiate-payment.dto.js';

const PAYMENT_AMOUNT = Number(process.env.PAID_OVERRIDE_AMOUNT_KES ?? 20);
const PENDING_STATUSES: PaymentTransactionStatus[] = [
  PaymentTransactionStatus.DISPATCHING,
  PaymentTransactionStatus.PENDING_USER_INPUT,
  PaymentTransactionStatus.PENDING_GATEWAY_VERIFICATION,
  PaymentTransactionStatus.PENDING_PAYMENT_EVIDENCE,
  PaymentTransactionStatus.DISPATCH_UNCERTAIN,
];

@Injectable()
export class PaymentsService {
  private readonly logger = new Logger(PaymentsService.name);

  constructor(private readonly prisma: PrismaService, private readonly daraja: DarajaClient) {}

  private normalizePhone(value: string): string {
    const digits = value.replace(/\D/g, '');
    if (digits.startsWith('07') || digits.startsWith('01')) return `254${digits.slice(1)}`;
    if (digits.startsWith('7') || digits.startsWith('1')) return `254${digits}`;
    if (digits.startsWith('254') && digits.length === 12) return digits;
    return digits;
  }

  private publicTransaction(tx: any) {
    return {
      id: tx.id,
      occurrenceId: tx.occurrenceId,
      taskId: tx.taskId ?? null,
      amount: Number(tx.amount),
      status: tx.status,
      phoneNumber: tx.phoneNumber,
      merchantRequestId: tx.merchantRequestId,
      checkoutRequestId: tx.checkoutRequestId,
      resultCode: tx.resultCode,
      resultDescription: tx.resultDescription,
      mpesaReceiptNumber: tx.mpesaReceiptNumber,
      overrideType: tx.overrideType,
      partialStartTime: tx.partialStartTime,
      consumedAt: tx.consumedAt,
      createdAt: tx.createdAt,
      updatedAt: tx.updatedAt,
    };
  }

  async initiate(userId: string, dto: InitiatePaymentDto) {
    let occurrence = await this.prisma.scheduleOccurrence.findFirst({ where: { id: dto.occurrenceId, userId } });
    if (!occurrence) {
      // In offline-first architecture, the user may have created the schedule occurrence locally on mobile.
      // Auto-provision a template and occurrence for this user so they can initiate payment and receive their STK prompt.
      let template = await this.prisma.scheduleTemplate.findFirst({ where: { userId } });
      if (!template) {
        template = await this.prisma.scheduleTemplate.create({
          data: {
            userId,
            name: 'Local Mobile Schedule',
            startTime: '00:00',
            endTime: '23:59',
            daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
            recurrenceType: 'daily',
            isActive: true,
          },
        });
      }
      occurrence = await this.prisma.scheduleOccurrence.create({
        data: {
          id: dto.occurrenceId,
          templateId: template.id,
          userId,
          scheduledDate: new Date().toISOString().slice(0, 10),
          status: OccurrenceStatus.PENDING,
        },
      });
      this.logger.log(`Provisioned missing local occurrence ${dto.occurrenceId} for user ${userId}`);
    }
    if (
      occurrence.status === OccurrenceStatus.COMPLETED ||
      occurrence.status === OccurrenceStatus.CANCELLED ||
      occurrence.status === OccurrenceStatus.MISSED
    ) {
      throw new ConflictException('This schedule occurrence is not eligible for a paid override.');
    }
    const consumedCount = await this.prisma.paymentTransaction.count({
      where: { userId, occurrenceId: occurrence.id, status: PaymentTransactionStatus.CONSUMED },
    });
    if (consumedCount >= 3) throw new ConflictException('The paid override limit for this occurrence has been reached.');

    const existingByKey = await this.prisma.paymentTransaction.findUnique({
      where: { userId_idempotencyKey: { userId, idempotencyKey: dto.idempotencyKey } },
    });
    if (existingByKey) return this.publicTransaction(existingByKey);

    // If an active unresolved transaction was created very recently (< 2 min), reuse it to avoid duplicate STK pushes
    const unresolved = await this.prisma.paymentTransaction.findFirst({
      where: { userId, occurrenceId: occurrence.id, status: { in: PENDING_STATUSES }, consumedAt: null },
      orderBy: { createdAt: 'desc' },
    });
    if (unresolved) {
      const ageMs = Date.now() - unresolved.createdAt.getTime();
      if (ageMs < 120000) {
        this.logger.log(`Reusing existing pending transaction ${unresolved.id} (${Math.round(ageMs / 1000)}s old)`);
        return this.publicTransaction(unresolved);
      }
    }

    let validTaskId: string | undefined = undefined;
    if (dto.taskId) {
      const task = await this.prisma.task.findFirst({ where: { id: dto.taskId, userId } });
      if (task) {
        validTaskId = task.id;
      }
    }

    const normalizedPhone = this.normalizePhone(dto.phoneNumber);
    const tx = await this.prisma.paymentTransaction.create({
      data: {
        userId,
        occurrenceId: occurrence.id,
        taskId: validTaskId,
        idempotencyKey: dto.idempotencyKey,
        phoneNumber: normalizedPhone,
        amount: new Prisma.Decimal(PAYMENT_AMOUNT),
        status: PaymentTransactionStatus.DISPATCHING,
      },
    });

    try {
      const result = await this.daraja.initiateStkPush(tx.phoneNumber, PAYMENT_AMOUNT, `OKOA-${tx.id.slice(0, 12)}`);
      const updated = await this.prisma.paymentTransaction.update({
        where: { id: tx.id },
        data: {
          status: PaymentTransactionStatus.PENDING_USER_INPUT,
          merchantRequestId: result.merchantRequestId,
          checkoutRequestId: result.checkoutRequestId,
          resultDescription: result.responseDescription,
        },
      });
      return this.publicTransaction(updated);
    } catch (error) {
      await this.prisma.paymentTransaction.update({
        where: { id: tx.id },
        data: {
          status: PaymentTransactionStatus.DISPATCH_UNCERTAIN,
          resultDescription: 'Payment dispatch could not be confirmed. Reconcile this transaction before retrying.',
        },
      });
      if (error instanceof ServiceUnavailableException) {
        return this.publicTransaction({
          ...tx,
          status: PaymentTransactionStatus.DISPATCH_UNCERTAIN,
          resultDescription: 'Payment dispatch could not be confirmed. Reconcile this transaction before retrying.',
        });
      }
      throw error;
    }
  }

  async getForUser(userId: string, transactionId: string) {
    const tx = await this.prisma.paymentTransaction.findFirst({ where: { id: transactionId, userId } });
    if (!tx) throw new NotFoundException('Payment transaction not found.');
    return this.publicTransaction(tx);
  }

  async activeForOccurrence(userId: string, occurrenceId: string) {
    const tx = await this.prisma.paymentTransaction.findFirst({
      where: {
        userId,
        occurrenceId,
        OR: [{ status: { in: PENDING_STATUSES } }, { status: PaymentTransactionStatus.PAID_AVAILABLE }],
      },
      orderBy: { updatedAt: 'desc' },
    });
    return tx ? this.publicTransaction(tx) : null;
  }

  async refresh(userId: string, transactionId: string) {
    const tx = await this.prisma.paymentTransaction.findFirst({ where: { id: transactionId, userId } });
    if (!tx) throw new NotFoundException('Payment transaction not found.');
    if (!tx.checkoutRequestId || !PENDING_STATUSES.includes(tx.status)) {
      return this.publicTransaction(tx);
    }

    try {
      const result = await this.daraja.queryStkPush(tx.checkoutRequestId);
      if (result.isPending) {
        // Still pending user PIN entry or Safaricom background processing
        return this.publicTransaction(tx);
      }

      if (result.resultCode === 0) {
        this.logger.log(`Reconciled tx ${tx.id} to PAID_AVAILABLE via STK query`);
        const updated = await this.prisma.paymentTransaction.update({
          where: { id: tx.id },
          data: {
            status: PaymentTransactionStatus.PAID_AVAILABLE,
            resultCode: 0,
            resultDescription: result.resultDescription,
            mpesaReceiptNumber: result.receiptNumber ?? tx.mpesaReceiptNumber,
            confirmedAt: tx.confirmedAt ?? new Date(),
          },
        });
        return this.publicTransaction(updated);
      } else {
        this.logger.warn(`Reconciled tx ${tx.id} to FAILED via STK query: code ${result.resultCode} - ${result.resultDescription}`);
        const updated = await this.prisma.paymentTransaction.update({
          where: { id: tx.id },
          data: {
            status: PaymentTransactionStatus.FAILED,
            resultCode: result.resultCode,
            resultDescription: result.resultDescription,
          },
        });
        return this.publicTransaction(updated);
      }
    } catch (error) {
      this.logger.warn(`Payment status reconciliation failed for transaction ${tx.id}: ${(error as Error).message}`);
      return this.publicTransaction(tx);
    }
  }

  async handleCallback(payload: Record<string, unknown>) {
    const body = (payload.Body ?? payload.body) as Record<string, unknown> | undefined;
    const callback = (body?.stkCallback ?? body?.StkCallback) as Record<string, unknown> | undefined;
    const checkoutRequestId = callback?.CheckoutRequestID ?? callback?.checkoutRequestId;
    if (typeof checkoutRequestId !== 'string') {
      this.logger.warn('Callback missing CheckoutRequestID; ignoring.');
      return { accepted: false };
    }

    const rawResultCode = callback?.ResultCode ?? callback?.resultCode;
    const resultCode = Number(rawResultCode);
    this.logger.log(`Received Daraja callback for checkoutRequestId=${checkoutRequestId} resultCode=${resultCode}`);
    const rawDesc =
      typeof callback?.ResultDesc === 'string'
        ? callback.ResultDesc
        : typeof callback?.resultDesc === 'string'
          ? callback.resultDesc
          : undefined;
    const resultDescription = rawDesc ?? mapResultCodeToDescription(resultCode);

    const tx = await this.prisma.paymentTransaction.findUnique({ where: { checkoutRequestId } });
    if (!tx) {
      this.logger.warn(`No transaction found for checkoutRequestId ${checkoutRequestId}`);
      return { accepted: false };
    }

    // Idempotency: if already confirmed or consumed, do not re-process
    if (tx.status === PaymentTransactionStatus.PAID_AVAILABLE || tx.status === PaymentTransactionStatus.CONSUMED) {
      this.logger.log(`Transaction ${tx.id} is already ${tx.status}; skipping duplicate callback.`);
      return { accepted: true, ResultCode: 0, ResultDesc: 'Accepted' };
    }

    const metadata = (callback?.CallbackMetadata ?? callback?.callbackMetadata) as
      | { Item?: Array<{ Name?: string; Value?: string | number }> }
      | undefined;
    const items = metadata?.Item ?? [];
    const amountVal = items.find((item) => item.Name === 'Amount')?.Value;
    const receipt = items.find((item) => item.Name === 'MpesaReceiptNumber')?.Value;

    if (resultCode === 0) {
      // Validate payment amount if present in metadata
      if (amountVal !== undefined && amountVal !== null) {
        const received = Math.round(Number(amountVal));
        const expected = Math.round(PAYMENT_AMOUNT);
        if (received !== expected) {
          this.logger.error(`Amount mismatch for tx ${tx.id}: received ${received}, expected ${expected}`);
          await this.prisma.paymentTransaction.update({
            where: { id: tx.id },
            data: {
              status: PaymentTransactionStatus.FAILED,
              resultCode: 4001,
              resultDescription: 'Payment amount mismatch.',
              callbackPayload: payload as Prisma.InputJsonValue,
            },
          });
          return { accepted: true, ResultCode: 0, ResultDesc: 'Accepted' };
        }
      }

      this.logger.log(`Payment confirmed for tx ${tx.id}. Receipt: ${receipt}`);
      await this.prisma.paymentTransaction.update({
        where: { id: tx.id },
        data: {
          status: PaymentTransactionStatus.PAID_AVAILABLE,
          resultCode: 0,
          resultDescription: 'Payment confirmed successfully.',
          mpesaReceiptNumber: typeof receipt === 'string' ? receipt : undefined,
          confirmedAt: tx.confirmedAt ?? new Date(),
          callbackPayload: payload as Prisma.InputJsonValue,
        },
      });
    } else {
      this.logger.warn(`Payment failed for tx ${tx.id}: ResultCode ${resultCode} - ${resultDescription}`);
      await this.prisma.paymentTransaction.update({
        where: { id: tx.id },
        data: {
          status: PaymentTransactionStatus.FAILED,
          resultCode,
          resultDescription,
          callbackPayload: payload as Prisma.InputJsonValue,
        },
      });
    }

    return { accepted: true, ResultCode: 0, ResultDesc: 'Accepted' };
  }

  async consume(userId: string, transactionId: string, dto: ConsumeEntitlementDto) {
    if (dto.overrideType === PaidOverrideTypeDto.PARTIAL && !dto.newStartTime) {
      throw new BadRequestException('newStartTime is required for a partial paid override.');
    }
    return this.prisma.$transaction(
      async (tx) => {
        const payment = await tx.paymentTransaction.findFirst({
          where: { id: transactionId, userId },
          include: { occurrence: true },
        });
        if (!payment) throw new NotFoundException('Payment transaction not found.');
        if (payment.status === PaymentTransactionStatus.CONSUMED || payment.consumedAt) {
          throw new ConflictException('This paid entitlement has already been consumed.');
        }
        if (payment.status !== PaymentTransactionStatus.PAID_AVAILABLE) {
          throw new ConflictException('Payment is not confirmed and available for consumption.');
        }
        const consumedCount = await tx.paymentTransaction.count({
          where: { userId, occurrenceId: payment.occurrenceId, status: PaymentTransactionStatus.CONSUMED },
        });
        if (consumedCount >= 3) {
          throw new ConflictException('The paid override limit for this occurrence has been reached.');
        }
        const now = new Date();
        let partialStartTime: Date | undefined;
        if (dto.overrideType === PaidOverrideTypeDto.PARTIAL) {
          partialStartTime = new Date(dto.newStartTime!);
          if (Number.isNaN(partialStartTime.getTime())) {
            throw new BadRequestException('newStartTime is invalid.');
          }
          const day = payment.occurrence.scheduledDate;
          if (partialStartTime.toISOString().slice(0, 10) !== day || partialStartTime <= now) {
            throw new BadRequestException('Partial reschedule must be later today and on the occurrence date.');
          }
          if (payment.occurrence.actualEndTime && partialStartTime >= payment.occurrence.actualEndTime) {
            throw new BadRequestException('Partial reschedule must remain before the scheduled end time.');
          }
        }
        const occurrence = await tx.scheduleOccurrence.update({
          where: { id: payment.occurrenceId },
          data:
            dto.overrideType === PaidOverrideTypeDto.FULL
              ? { status: OccurrenceStatus.CANCELLED, version: { increment: 1 } }
              : { actualStartTime: partialStartTime, version: { increment: 1 } },
        });
        const expiresAt = occurrence.actualEndTime ?? new Date(`${occurrence.scheduledDate}T23:59:59.999Z`);
        const override = await tx.overrideRecord.create({
          data: {
            userId,
            occurrenceId: payment.occurrenceId,
            taskId: payment.taskId,
            createdAt: now,
            expiresAt,
            localDayKey: occurrence.scheduledDate,
            status: 'ACTIVE',
            isEmergency: false,
            reason: `Paid ${dto.overrideType.toLowerCase()} override`,
            paymentTransactionId: payment.id,
          },
        });
        const updated = await tx.paymentTransaction.update({
          where: { id: payment.id },
          data: {
            status: PaymentTransactionStatus.CONSUMED,
            overrideType: dto.overrideType as PaidOverrideType,
            partialStartTime,
            consumedAt: now,
          },
        });
        return {
          transaction: this.publicTransaction(updated),
          overrideRecordId: override.id,
          occurrenceId: payment.occurrenceId,
        };
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    );
  }
}
