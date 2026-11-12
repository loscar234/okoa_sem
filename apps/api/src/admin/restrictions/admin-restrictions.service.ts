import { Injectable } from '@nestjs/common';
import {
  OverrideRecordStatus,
  Prisma,
  RestrictionEventType,
  RestrictionOutcome,
} from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import {
  AdminPaginationQueryDto,
  buildPaginatedResult,
} from '../common/admin-pagination.dto.js';

@Injectable()
export class AdminRestrictionsService {
  constructor(private readonly prisma: PrismaService) {}

  async listRestrictionEvents(
    query: AdminPaginationQueryDto & {
      eventType?: RestrictionEventType;
      outcome?: RestrictionOutcome;
      userId?: string;
      localDayKey?: string;
    },
  ) {
    const where: Prisma.RestrictionEventWhereInput = {};

    if (query.eventType) {
      where.eventType = query.eventType;
    }
    if (query.outcome) {
      where.outcome = query.outcome;
    }
    if (query.userId) {
      where.userId = query.userId;
    }
    if (query.localDayKey) {
      where.localDayKey = query.localDayKey;
    }

    const [total, events] = await Promise.all([
      this.prisma.restrictionEvent.count({ where }),
      this.prisma.restrictionEvent.findMany({
        where,
        skip: query.skip,
        take: query.limit,
        orderBy: { occurredAt: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
        },
      }),
    ]);

    return buildPaginatedResult(events, total, query.page, query.limit);
  }

  async listOverrides(
    query: AdminPaginationQueryDto & {
      status?: OverrideRecordStatus;
      userId?: string;
      localDayKey?: string;
    },
  ) {
    const where: Prisma.OverrideRecordWhereInput = {};

    if (query.status) {
      where.status = query.status;
    }
    if (query.userId) {
      where.userId = query.userId;
    }
    if (query.localDayKey) {
      where.localDayKey = query.localDayKey;
    }

    const [total, overrides] = await Promise.all([
      this.prisma.overrideRecord.count({ where }),
      this.prisma.overrideRecord.findMany({
        where,
        skip: query.skip,
        take: query.limit,
        orderBy: { createdAt: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
          task: { select: { id: true, title: true, taskType: true } },
          paymentTransaction: {
            select: {
              id: true,
              amount: true,
              status: true,
              mpesaReceiptNumber: true,
              overrideType: true,
            },
          },
        },
      }),
    ]);

    return buildPaginatedResult(overrides, total, query.page, query.limit);
  }
}
