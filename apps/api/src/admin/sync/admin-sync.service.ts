import { Injectable } from '@nestjs/common';
import { Prisma, SyncBatchOutcome } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import {
  AdminPaginationQueryDto,
  buildPaginatedResult,
} from '../common/admin-pagination.dto.js';

@Injectable()
export class AdminSyncService {
  constructor(private readonly prisma: PrismaService) {}

  async listBatches(
    query: AdminPaginationQueryDto & {
      outcome?: SyncBatchOutcome;
      userId?: string;
    },
  ) {
    const where: Prisma.SyncBatchLogWhereInput = {};

    if (query.outcome) {
      where.outcome = query.outcome;
    }
    if (query.userId) {
      where.userId = query.userId;
    }

    const [total, batches] = await Promise.all([
      this.prisma.syncBatchLog.count({ where }),
      this.prisma.syncBatchLog.findMany({
        where,
        skip: query.skip,
        take: query.limit,
        orderBy: { receivedAt: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
        },
      }),
    ]);

    return buildPaginatedResult(batches, total, query.page, query.limit);
  }

  async getSummary() {
    const past24h = new Date(Date.now() - 24 * 60 * 60 * 1000);

    const [
      totalPast24h,
      outcomeGroups,
      pendingUsers,
      recentFailures,
      processedMutations,
    ] = await Promise.all([
      this.prisma.syncBatchLog.count({
        where: { receivedAt: { gte: past24h } },
      }),
      this.prisma.syncBatchLog.groupBy({
        by: ['outcome'],
        where: { receivedAt: { gte: past24h } },
        _count: { _all: true },
      }),
      this.prisma.user.findMany({
        where: { lastReportedPendingCount: { gt: 0 } },
        take: 10,
        orderBy: { lastReportedPendingCount: 'desc' },
        select: {
          id: true,
          email: true,
          displayName: true,
          lastReportedPendingCount: true,
          lastSyncSuccessAt: true,
          lastSyncStatus: true,
        },
      }),
      this.prisma.syncBatchLog.findMany({
        where: { outcome: { in: ['FAILED', 'PARTIAL'] } },
        take: 10,
        orderBy: { receivedAt: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
        },
      }),
      this.prisma.syncBatchLog.aggregate({
        where: { receivedAt: { gte: past24h } },
        _sum: { acceptedCount: true },
      }),
    ]);

    const outcomes: Record<string, number> = {
      SUCCESS: 0,
      PARTIAL: 0,
      FAILED: 0,
    };
    for (const g of outcomeGroups) {
      if (g.outcome) {
        outcomes[g.outcome] = g._count._all;
      }
    }

    const successCount = outcomes.SUCCESS ?? 0;
    const successRatePercent =
      totalPast24h > 0 ? Math.round((successCount / totalPast24h) * 100) : 100;

    return {
      totalPast24h,
      processedMutations: processedMutations._sum.acceptedCount ?? 0,
      successRatePercent,
      outcomes,
      pendingUsers,
      recentFailures,
    };
  }
}
