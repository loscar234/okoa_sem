import { Injectable, NotFoundException } from '@nestjs/common';
import { PaymentTransactionStatus, Prisma } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import {
  AdminPaginationQueryDto,
  buildPaginatedResult,
} from '../common/admin-pagination.dto.js';

export function maskPhoneNumber(phone: string): string {
  if (!phone || phone.length < 8) return '****';
  const head = phone.slice(0, 4);
  const tail = phone.slice(-2);
  return `${head}******${tail}`;
}

@Injectable()
export class AdminPaymentsService {
  constructor(private readonly prisma: PrismaService) {}

  async listPayments(
    query: AdminPaginationQueryDto & {
      status?: PaymentTransactionStatus;
      userId?: string;
    },
  ) {
    const where: Prisma.PaymentTransactionWhereInput = {};

    if (query.status) {
      where.status = query.status;
    }
    if (query.userId) {
      where.userId = query.userId;
    }
    if (query.q && query.q.trim()) {
      where.mpesaReceiptNumber = {
        contains: query.q.trim(),
        mode: 'insensitive',
      };
    }

    const [total, transactions] = await Promise.all([
      this.prisma.paymentTransaction.count({ where }),
      this.prisma.paymentTransaction.findMany({
        where,
        skip: query.skip,
        take: query.limit,
        orderBy: { createdAt: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
          task: { select: { id: true, title: true, taskType: true } },
          occurrence: { select: { id: true, scheduledDate: true, status: true } },
        },
      }),
    ]);

    const sanitized = transactions.map((t) => ({
      id: t.id,
      userId: t.userId,
      user: t.user,
      taskId: t.taskId,
      task: t.task,
      occurrenceId: t.occurrenceId,
      occurrence: t.occurrence,
      amount: Number(t.amount),
      status: t.status,
      maskedPhone: maskPhoneNumber(t.phoneNumber),
      mpesaReceiptNumber: t.mpesaReceiptNumber,
      resultCode: t.resultCode,
      resultDescription: t.resultDescription,
      overrideType: t.overrideType,
      createdAt: t.createdAt,
      confirmedAt: t.confirmedAt,
      consumedAt: t.consumedAt,
    }));

    return buildPaginatedResult(sanitized, total, query.page, query.limit);
  }

  async getPaymentById(id: string) {
    const t = await this.prisma.paymentTransaction.findUnique({
      where: { id },
      include: {
        user: { select: { id: true, email: true, displayName: true } },
        task: { select: { id: true, title: true, taskType: true } },
        occurrence: true,
        overrideRecord: true,
      },
    });

    if (!t) {
      throw new NotFoundException('Payment transaction not found.');
    }

    return {
      id: t.id,
      userId: t.userId,
      user: t.user,
      taskId: t.taskId,
      task: t.task,
      occurrenceId: t.occurrenceId,
      occurrence: t.occurrence,
      amount: Number(t.amount),
      status: t.status,
      maskedPhone: maskPhoneNumber(t.phoneNumber),
      merchantRequestId: t.merchantRequestId,
      checkoutRequestId: t.checkoutRequestId,
      mpesaReceiptNumber: t.mpesaReceiptNumber,
      resultCode: t.resultCode,
      resultDescription: t.resultDescription,
      overrideType: t.overrideType,
      partialStartTime: t.partialStartTime,
      overrideRecord: t.overrideRecord,
      createdAt: t.createdAt,
      confirmedAt: t.confirmedAt,
      consumedAt: t.consumedAt,
    };
  }

  async getSummary() {
    const [statusCounts, revenueAgg] = await Promise.all([
      this.prisma.paymentTransaction.groupBy({
        by: ['status'],
        _count: { _all: true },
      }),
      this.prisma.paymentTransaction.aggregate({
        where: {
          status: {
            in: [
              PaymentTransactionStatus.PAID_AVAILABLE,
              PaymentTransactionStatus.CONSUMED,
            ],
          },
        },
        _sum: { amount: true },
      }),
    ]);

    const counts: Record<string, number> = {};
    for (const group of statusCounts) {
      counts[group.status] = group._count._all;
    }

    return {
      totalRevenueKes: Number(revenueAgg._sum.amount ?? 0),
      counts,
    };
  }
}
