import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import {
  PaymentTransactionStatus,
  Prisma,
  PaidOverrideType,
  OccurrenceStatus,
} from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { DarajaClient, mapResultCodeToDescription } from './daraja.client.js';
import { validateTaskDuration } from '../common/task-duration.js';
import {
  ConsumeEntitlementDto,
  PaidOverrideTypeDto,
} from './dto/consume-entitlement.dto.js';
import { InitiatePaymentDto } from './dto/initiate-payment.dto.js';
import {
  localDayKey,
  localTimeToUtc,
  getTimezoneOffsetMinutes,
  isValidTimezone,
} from './schedule-timezone.util.js';

export const PAYMENT_AMOUNT_KES = 20;

/** Maximum retries for Prisma P2034 serializable write conflicts. */
const MAX_SERIALIZE_RETRIES = 3;

export function validatePaymentAmountConfiguration(
  configuredAmount = process.env.PAID_OVERRIDE_AMOUNT_KES,
): 20 {
  if (
    configuredAmount !== undefined &&
    Number(configuredAmount) !== PAYMENT_AMOUNT_KES
  ) {
    throw new Error('PAID_OVERRIDE_AMOUNT_KES must be exactly 20.');
  }
  return PAYMENT_AMOUNT_KES;
}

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
  private readonly paymentAmount = validatePaymentAmountConfiguration();

  constructor(
    private readonly prisma: PrismaService,
    private readonly daraja: DarajaClient,
  ) {}

  private normalizePhone(value: string): string {
    const digits = value.replace(/\D/g, '');
    if (digits.startsWith('07') || digits.startsWith('01'))
      return `254${digits.slice(1)}`;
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
    let occurrence = await this.prisma.scheduleOccurrence.findFirst({
      where: { id: dto.occurrenceId, userId },
    });
    if (!occurrence) {
      // In offline-first architecture, the user may have created the schedule occurrence locally on mobile.
      // Auto-provision a template and occurrence for this user so they can initiate payment and receive their STK prompt.
      let template = await this.prisma.scheduleTemplate.findFirst({
        where: { userId },
      });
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
      this.logger.log(
        `Provisioned missing local occurrence ${dto.occurrenceId} for user ${userId}`,
      );
    }
    if (
      occurrence.status === OccurrenceStatus.COMPLETED ||
      occurrence.status === OccurrenceStatus.CANCELLED ||
      occurrence.status === OccurrenceStatus.MISSED
    ) {
      throw new ConflictException(
        'This schedule occurrence is not eligible for a paid override.',
      );
    }
    const consumedCount = await this.prisma.paymentTransaction.count({
      where: {
        userId,
        occurrenceId: occurrence.id,
        status: PaymentTransactionStatus.CONSUMED,
      },
    });
    if (consumedCount >= 3)
      throw new ConflictException(
        'The paid override limit for this occurrence has been reached.',
      );

    const existingByKey = await this.prisma.paymentTransaction.findUnique({
      where: {
        userId_idempotencyKey: { userId, idempotencyKey: dto.idempotencyKey },
      },
    });
    if (existingByKey) return this.publicTransaction(existingByKey);

    // If an active unresolved transaction was created very recently (< 2 min), reuse it to avoid duplicate STK pushes
    const unresolved = await this.prisma.paymentTransaction.findFirst({
      where: {
        userId,
        occurrenceId: occurrence.id,
        status: { in: PENDING_STATUSES },
        consumedAt: null,
      },
      orderBy: { createdAt: 'desc' },
    });
    if (unresolved) {
      const ageMs = Date.now() - unresolved.createdAt.getTime();
      if (ageMs < 120000) {
        this.logger.log(
          `Reusing existing pending transaction ${unresolved.id} (${Math.round(ageMs / 1000)}s old)`,
        );
        return this.publicTransaction(unresolved);
      }
    }

    let validTaskId: string | undefined = undefined;
    if (dto.taskId) {
      const task = await this.prisma.task.findFirst({
        where: { id: dto.taskId, userId },
      });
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
        amount: new Prisma.Decimal(this.paymentAmount),
        status: PaymentTransactionStatus.DISPATCHING,
      },
    });

    try {
      const result = await this.daraja.initiateStkPush(
        tx.phoneNumber,
        this.paymentAmount,
        `OKOA-${tx.id.slice(0, 12)}`,
      );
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
          resultDescription:
            'Payment dispatch could not be confirmed. Reconcile this transaction before retrying.',
        },
      });
      if (error instanceof ServiceUnavailableException) {
        return this.publicTransaction({
          ...tx,
          status: PaymentTransactionStatus.DISPATCH_UNCERTAIN,
          resultDescription:
            'Payment dispatch could not be confirmed. Reconcile this transaction before retrying.',
        });
      }
      throw error;
    }
  }

  async getForUser(userId: string, transactionId: string) {
    const tx = await this.prisma.paymentTransaction.findFirst({
      where: { id: transactionId, userId },
    });
    if (!tx) throw new NotFoundException('Payment transaction not found.');
    return this.publicTransaction(tx);
  }

  async activeForOccurrence(userId: string, occurrenceId: string) {
    const tx = await this.prisma.paymentTransaction.findFirst({
      where: {
        userId,
        occurrenceId,
        OR: [
          { status: { in: PENDING_STATUSES } },
          { status: PaymentTransactionStatus.PAID_AVAILABLE },
        ],
      },
      orderBy: { updatedAt: 'desc' },
    });
    return tx ? this.publicTransaction(tx) : null;
  }

  async refresh(userId: string, transactionId: string) {
    const tx = await this.prisma.paymentTransaction.findFirst({
      where: { id: transactionId, userId },
    });
    if (!tx) throw new NotFoundException('Payment transaction not found.');
    if (!tx.checkoutRequestId || !PENDING_STATUSES.includes(tx.status)) {
      return this.publicTransaction(tx);
    }

    try {
      return this.publicTransaction(await this.reconcileFromSafaricom(tx));
    } catch (error) {
      this.logger.warn(
        `Payment status reconciliation failed for transaction ${tx.id}: ${(error as Error).message}`,
      );
      return this.publicTransaction(tx);
    }
  }

  async handleCallback(payload: Record<string, unknown>) {
    const body = (payload.Body ?? payload.body) as
      Record<string, unknown> | undefined;
    const callback = (body?.stkCallback ?? body?.StkCallback) as
      Record<string, unknown> | undefined;
    const checkoutRequestId =
      callback?.CheckoutRequestID ?? callback?.checkoutRequestId;
    if (typeof checkoutRequestId !== 'string') {
      this.logger.warn('Callback missing CheckoutRequestID; ignoring.');
      return { accepted: false };
    }

    const tx = await this.prisma.paymentTransaction.findUnique({
      where: { checkoutRequestId },
    });
    if (!tx) {
      this.logger.warn(
        `No transaction found for checkoutRequestId ${checkoutRequestId}`,
      );
      return { accepted: false };
    }

    const callbackMerchantId =
      callback?.MerchantRequestID ?? callback?.merchantRequestId;
    if (
      callbackMerchantId !== undefined &&
      typeof callbackMerchantId !== 'string'
    ) {
      return { accepted: false };
    }
    if (
      typeof callbackMerchantId === 'string' &&
      tx.merchantRequestId &&
      callbackMerchantId !== tx.merchantRequestId
    ) {
      this.logger.warn(
        `Callback merchant request ID did not match transaction ${tx.id}.`,
      );
      return { accepted: false };
    }

    if (
      !this.callbackMetadataMatches(callback ?? {}, tx.amount, tx.phoneNumber)
    ) {
      this.logger.warn(
        `Callback metadata did not match transaction ${tx.id}; leaving it unresolved.`,
      );
      return { accepted: false };
    }

    if (!tx.checkoutRequestId || !PENDING_STATUSES.includes(tx.status)) {
      return {
        accepted:
          tx.status === PaymentTransactionStatus.PAID_AVAILABLE ||
          tx.status === PaymentTransactionStatus.FAILED ||
          tx.status === PaymentTransactionStatus.CONSUMED,
      };
    }

    try {
      await this.reconcileFromSafaricom(tx);
      return { accepted: true, ResultCode: 0, ResultDesc: 'Accepted' };
    } catch (error) {
      this.logger.warn(
        `Callback reconciliation failed for transaction ${tx.id}: ${(error as Error).message}`,
      );
      return { accepted: false };
    }
  }

  private callbackMetadataMatches(
    callback: Record<string, unknown>,
    expectedAmount: Prisma.Decimal,
    expectedPhoneNumber: string,
  ): boolean {
    const metadata = callback.CallbackMetadata ?? callback.callbackMetadata;
    if (metadata === undefined) return true;
    if (typeof metadata !== 'object' || metadata === null) return false;

    const items = (metadata as { Item?: unknown }).Item;
    if (items === undefined) return true;
    if (!Array.isArray(items)) return false;

    const amountItem = items.find(
      (item) =>
        typeof item === 'object' &&
        item !== null &&
        (item as { Name?: unknown }).Name === 'Amount',
    ) as { Value?: unknown } | undefined;
    if (amountItem) {
      if (
        (typeof amountItem.Value !== 'string' &&
          typeof amountItem.Value !== 'number') ||
        !Number.isFinite(Number(amountItem.Value)) ||
        Number(amountItem.Value) !== Number(expectedAmount)
      ) {
        return false;
      }
    }

    const phoneItem = items.find(
      (item) =>
        typeof item === 'object' &&
        item !== null &&
        (item as { Name?: unknown }).Name === 'PhoneNumber',
    ) as { Value?: unknown } | undefined;
    if (phoneItem) {
      if (
        (typeof phoneItem.Value !== 'string' &&
          typeof phoneItem.Value !== 'number') ||
        this.normalizePhone(String(phoneItem.Value)) !== expectedPhoneNumber
      ) {
        return false;
      }
    }

    return true;
  }

  private async reconcileFromSafaricom(tx: {
    id: string;
    status: PaymentTransactionStatus;
    checkoutRequestId: string | null;
    merchantRequestId: string | null;
    phoneNumber: string;
    amount: Prisma.Decimal;
    confirmedAt?: Date | null;
    mpesaReceiptNumber?: string | null;
  }) {
    if (!tx.checkoutRequestId || !PENDING_STATUSES.includes(tx.status))
      return tx;

    const result = await this.daraja.queryStkPush(tx.checkoutRequestId);
    if (result.isPending) return tx;
    if (
      (result.checkoutRequestId !== undefined &&
        result.checkoutRequestId !== tx.checkoutRequestId) ||
      (result.merchantRequestId !== undefined &&
        result.merchantRequestId !== tx.merchantRequestId)
    ) {
      throw new ServiceUnavailableException(
        'M-Pesa status identifiers did not match the payment transaction.',
      );
    }

    const data: Prisma.PaymentTransactionUpdateManyMutationInput =
      result.resultCode === 0
        ? {
            status: PaymentTransactionStatus.PAID_AVAILABLE,
            resultCode: 0,
            resultDescription: 'Payment confirmed successfully.',
            mpesaReceiptNumber: result.receiptNumber,
            confirmedAt: tx.confirmedAt ?? new Date(),
          }
        : {
            status: PaymentTransactionStatus.FAILED,
            resultCode: result.resultCode,
            resultDescription:
              result.resultDescription ||
              mapResultCodeToDescription(result.resultCode),
          };

    if (result.resultCode === 0) {
      if (Number(tx.amount) !== this.paymentAmount) {
        data.status = PaymentTransactionStatus.FAILED;
        data.resultCode = 4001;
        data.resultDescription =
          'Stored payment amount does not match the required KES 20.';
      } else {
        if (
          result.amount !== undefined &&
          result.amount !== this.paymentAmount
        ) {
          data.status = PaymentTransactionStatus.FAILED;
          data.resultCode = 4001;
          data.resultDescription =
            'Verified payment amount does not match the required KES 20.';
        }
        if (
          result.phoneNumber !== undefined &&
          this.normalizePhone(result.phoneNumber) !== tx.phoneNumber
        ) {
          data.status = PaymentTransactionStatus.FAILED;
          data.resultCode = 4002;
          data.resultDescription =
            'Verified payment phone number did not match the initiated number.';
        }
      }
    }

    await this.prisma.paymentTransaction.updateMany({
      where: { id: tx.id, status: { in: PENDING_STATUSES } },
      data,
    });
    const current = await this.prisma.paymentTransaction.findUnique({
      where: { id: tx.id },
    });
    if (!current) throw new NotFoundException('Payment transaction not found.');
    return current;
  }

  async consume(
    userId: string,
    transactionId: string,
    dto: ConsumeEntitlementDto,
  ) {
    if (dto.overrideType === PaidOverrideTypeDto.PARTIAL && !dto.newStartTime) {
      throw new BadRequestException(
        'newStartTime is required for a partial paid override.',
      );
    }

    // Bounded retry for Prisma P2034 serialization conflicts.
    // Safe to retry because: (1) eligibility checks are inside the transaction,
    // (2) payment consumption uses conditional updateMany (PAID_AVAILABLE + consumedAt null),
    // (3) override creation is keyed to this payment/occurrence and only happens after
    //     a successful conditional consume (count==1), so a retried attempt cannot consume twice.
    for (let attempt = 0; attempt < MAX_SERIALIZE_RETRIES; attempt++) {
      try {
        return await this.prisma.$transaction(
          async (tx) => {
            const payment = await tx.paymentTransaction.findFirst({
              where: { id: transactionId, userId },
              include: {
                occurrence: { include: { template: true } },
                task: true,
              },
            });
            if (!payment)
              throw new NotFoundException('Payment transaction not found.');
            if (
              payment.status === PaymentTransactionStatus.CONSUMED ||
              payment.consumedAt
            ) {
              throw new ConflictException(
                'This paid entitlement has already been consumed.',
              );
            }
            if (payment.status !== PaymentTransactionStatus.PAID_AVAILABLE) {
              throw new ConflictException(
                'Payment is not confirmed and available for consumption.',
              );
            }
            if (Number(payment.amount) !== this.paymentAmount) {
              throw new ConflictException(
                'Payment amount does not match the required KES 20.',
              );
            }
            const consumedCount = await tx.paymentTransaction.count({
              where: {
                userId,
                occurrenceId: payment.occurrenceId,
                status: PaymentTransactionStatus.CONSUMED,
              },
            });
            if (consumedCount >= 3) {
              throw new ConflictException(
                'The paid override limit for this occurrence has been reached.',
              );
            }
            const now = new Date();
            let partialStartTime: Date | undefined;
            let partialEndTime: Date | undefined;
            if (dto.overrideType === PaidOverrideTypeDto.PARTIAL) {
              partialStartTime = new Date(dto.newStartTime!);
              if (Number.isNaN(partialStartTime.getTime())) {
                throw new BadRequestException('newStartTime is invalid.');
              }

              const occurrence = payment.occurrence;
              const tz =
                occurrence.timezone ?? occurrence.template?.timezone ?? null;
              // Decision 2: if timezone cannot be established reliably, reject PARTIAL safely.
              // FULL override may continue. Do NOT default to UTC or server timezone.
              if (!tz || !isValidTimezone(tz)) {
                throw new BadRequestException(
                  'Schedule timezone is not established. A PARTIAL override cannot be validated safely for this schedule. ' +
                    'Establish the schedule timezone before attempting a PARTIAL override, or use a FULL override.',
                );
              }

              const day = payment.occurrence.scheduledDate;
              const localDay = localDayKey(tz, partialStartTime);
              if (localDay !== day) {
                throw new BadRequestException(
                  "Partial reschedule must be on the occurrence date in the schedule's timezone.",
                );
              }
              if (partialStartTime <= now) {
                throw new BadRequestException(
                  'Partial reschedule must be in the future.',
                );
              }

              const durationMinutes =
                payment.task?.targetDurationMinutes ??
                (payment.occurrence.actualEndTime &&
                payment.occurrence.actualStartTime
                  ? Math.round(
                      (payment.occurrence.actualEndTime.getTime() -
                        payment.occurrence.actualStartTime.getTime()) /
                        60000,
                    )
                  : 30);
              try {
                validateTaskDuration(
                  durationMinutes,
                  payment.task?.taskType ?? 'TIME',
                  payment.task?.enforceWithTime ?? false,
                );
              } catch (error) {
                throw new BadRequestException((error as Error).message);
              }

              partialEndTime = new Date(
                partialStartTime.getTime() + durationMinutes * 60000,
              );

              const occurrenceEndTime =
                payment.occurrence.actualEndTime ??
                (() => {
                  const [hour, minute] = (
                    payment.occurrence.template?.endTime ?? '23:59'
                  ).split(':');
                  return localTimeToUtc(
                    tz,
                    day,
                    `${hour.padStart(2, '0')}:${minute.padStart(2, '0')}`,
                  );
                })();
              if (partialEndTime > occurrenceEndTime) {
                throw new BadRequestException(
                  'Partial reschedule must remain before the scheduled end time.',
                );
              }
              const localEndDay = localDayKey(tz, partialEndTime);
              if (localEndDay !== day) {
                throw new BadRequestException(
                  "Partial reschedule must remain on the same day in the schedule's timezone.",
                );
              }

              const parseOccurrenceTime = (
                value: string,
                zone: string,
                occurrenceDay: string,
              ) => {
                const [hour, minute] = value.split(':');
                return localTimeToUtc(
                  zone,
                  occurrenceDay,
                  `${hour.padStart(2, '0')}:${minute.padStart(2, '0')}`,
                );
              };
              const previousDay = new Date(`${day}T12:00:00.000Z`);
              previousDay.setUTCDate(previousDay.getUTCDate() - 2);
              const nextDay = new Date(`${day}T12:00:00.000Z`);
              nextDay.setUTCDate(nextDay.getUTCDate() + 2);
              const candidateOccurrences = await tx.scheduleOccurrence.findMany(
                {
                  where: {
                    userId,
                    scheduledDate: {
                      gte: previousDay.toISOString().slice(0, 10),
                      lte: nextDay.toISOString().slice(0, 10),
                    },
                    id: { not: payment.occurrenceId },
                    status: {
                      notIn: [
                        OccurrenceStatus.CANCELLED,
                        OccurrenceStatus.COMPLETED,
                        OccurrenceStatus.MISSED,
                      ],
                    },
                  },
                  include: { template: true },
                },
              );
              for (const candidate of candidateOccurrences) {
                const tzCandidate =
                  candidate.timezone ?? candidate.template?.timezone ?? null;
                const needsTemplateFallback =
                  !candidate.actualStartTime || !candidate.actualEndTime;
                if (
                  needsTemplateFallback &&
                  (!tzCandidate || !isValidTimezone(tzCandidate))
                ) {
                  throw new ConflictException(
                    'Cannot safely validate overlap against another schedule whose timezone is not established. ' +
                      'Establish schedule timezones before attempting a PARTIAL override.',
                  );
                }
                const effectiveTz =
                  tzCandidate && isValidTimezone(tzCandidate)
                    ? tzCandidate
                    : tz;
                const candidateStart =
                  candidate.actualStartTime ??
                  parseOccurrenceTime(
                    candidate.template?.startTime ?? '00:00',
                    effectiveTz,
                    candidate.scheduledDate,
                  );
                const candidateEnd =
                  candidate.actualEndTime ??
                  parseOccurrenceTime(
                    candidate.template?.endTime ?? '23:59',
                    effectiveTz,
                    candidate.scheduledDate,
                  );
                // Adjacent intervals (end == start) are allowed.
                if (
                  candidateStart < partialEndTime &&
                  candidateEnd > partialStartTime
                ) {
                  throw new ConflictException(
                    'Partial reschedule overlaps another scheduled task.',
                  );
                }
              }
            }

            // Conditional update: only consume if still PAID_AVAILABLE and unconsumed.
            // This is the atomic gate that prevents double-consumption.
            const updateResult = await tx.paymentTransaction.updateMany({
              where: {
                id: payment.id,
                userId,
                status: PaymentTransactionStatus.PAID_AVAILABLE,
                consumedAt: null,
              },
              data: {
                status: PaymentTransactionStatus.CONSUMED,
                overrideType: dto.overrideType as PaidOverrideType,
                partialStartTime,
                consumedAt: now,
              },
            });
            if (updateResult.count !== 1) {
              throw new ConflictException(
                'Payment was already consumed or is no longer available for consumption.',
              );
            }

            const updatedOccurrence = await tx.scheduleOccurrence.update({
              where: { id: payment.occurrenceId },
              data:
                dto.overrideType === PaidOverrideTypeDto.FULL
                  ? {
                      status: OccurrenceStatus.CANCELLED,
                      version: { increment: 1 },
                    }
                  : {
                      actualStartTime: partialStartTime,
                      actualEndTime:
                        partialEndTime ?? payment.occurrence.actualEndTime,
                      version: { increment: 1 },
                    },
            });
            const expiresAt =
              updatedOccurrence.actualEndTime ??
              new Date(`${updatedOccurrence.scheduledDate}T23:59:59.999Z`);
            const override = await tx.overrideRecord.create({
              data: {
                userId,
                occurrenceId: payment.occurrenceId,
                taskId: payment.taskId,
                createdAt: now,
                expiresAt,
                localDayKey: updatedOccurrence.scheduledDate,
                status: 'ACTIVE',
                isEmergency: false,
                reason: `Paid ${dto.overrideType.toLowerCase()} override`,
                paymentTransactionId: payment.id,
              },
            });
            const updated = await tx.paymentTransaction.findUnique({
              where: { id: payment.id },
            });
            if (!updated) {
              throw new NotFoundException(
                'Payment transaction not found after consumption.',
              );
            }
            return {
              transaction: this.publicTransaction(updated),
              overrideRecordId: override.id,
              occurrenceId: payment.occurrenceId,
            };
          },
          { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
        );
      } catch (error) {
        // Prisma P2034 = write conflict / serialization failure in Serializable isolation.
        if (
          error instanceof Error &&
          'code' in error &&
          (error as { code?: string }).code === 'P2034'
        ) {
          if (attempt < MAX_SERIALIZE_RETRIES - 1) {
            await new Promise((r) => setTimeout(r, 50 * (attempt + 1)));
            continue;
          }
          throw new ServiceUnavailableException(
            'The payment service is temporarily busy. Please retry.',
          );
        }
        throw error;
      }
    }
    throw new ServiceUnavailableException(
      'The payment service is temporarily busy. Please retry.',
    );
  }
}
