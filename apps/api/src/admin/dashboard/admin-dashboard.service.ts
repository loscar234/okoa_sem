import { Injectable } from '@nestjs/common';
import { PaymentTransactionStatus } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';

export interface DashboardOverview {
  users: {
    total: number;
    activeToday: number;
    suspended: number;
    newPast7Days: number;
  };
  tasks: {
    total: number;
    activeToday: number;
    completedToday: number;
  };
  restrictions: {
    totalEvents: number;
    activeToday: number;
    overridesToday: number;
  };
  payments: {
    totalRevenueKes: number;
    paidAvailableCount: number;
    consumedOverridesCount: number;
    failedCount: number;
  };
}

export interface DailyTrendPoint {
  date: string;
  tasksCreated: number;
  completions: number;
  restrictions: number;
  paidOverrides: number;
}

@Injectable()
export class AdminDashboardService {
  constructor(private readonly prisma: PrismaService) {}

  async getOverview(): Promise<DashboardOverview> {
    const now = new Date();
    const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const sevenDaysAgo = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
    const todayKey = now.toISOString().slice(0, 10);

    const [
      totalUsers,
      activeTodayUsers,
      suspendedUsers,
      newPast7DaysUsers,
      totalTasks,
      activeTodayTasks,
      completedTodayTasks,
      totalRestrictions,
      todayRestrictions,
      todayOverrides,
      paidTransactions,
      consumedTransactions,
      failedTransactions,
    ] = await Promise.all([
      this.prisma.user.count(),
      this.prisma.user.count({ where: { lastLoginAt: { gte: todayStart } } }),
      this.prisma.user.count({ where: { status: 'SUSPENDED' } }),
      this.prisma.user.count({ where: { createdAt: { gte: sevenDaysAgo } } }),

      this.prisma.task.count({ where: { deletedAt: null } }),
      this.prisma.scheduleOccurrence.count({
        where: { scheduledDate: todayKey, status: 'ACTIVE' },
      }),
      this.prisma.completionRecord.count({
        where: { completedAt: { gte: todayStart } },
      }),

      this.prisma.restrictionEvent.count(),
      this.prisma.restrictionEvent.count({
        where: { occurredAt: { gte: todayStart } },
      }),
      this.prisma.overrideRecord.count({
        where: { localDayKey: todayKey },
      }),

      this.prisma.paymentTransaction.findMany({
        where: {
          status: {
            in: [
              PaymentTransactionStatus.PAID_AVAILABLE,
              PaymentTransactionStatus.CONSUMED,
            ],
          },
        },
        select: { amount: true },
      }),
      this.prisma.paymentTransaction.count({
        where: { status: PaymentTransactionStatus.CONSUMED },
      }),
      this.prisma.paymentTransaction.count({
        where: { status: PaymentTransactionStatus.FAILED },
      }),
    ]);

    const totalRevenueKes = paidTransactions.reduce(
      (sum, tx) => sum + Number(tx.amount),
      0,
    );

    return {
      users: {
        total: totalUsers,
        activeToday: activeTodayUsers,
        suspended: suspendedUsers,
        newPast7Days: newPast7DaysUsers,
      },
      tasks: {
        total: totalTasks,
        activeToday: activeTodayTasks,
        completedToday: completedTodayTasks,
      },
      restrictions: {
        totalEvents: totalRestrictions,
        activeToday: todayRestrictions,
        overridesToday: todayOverrides,
      },
      payments: {
        totalRevenueKes,
        paidAvailableCount: paidTransactions.length - consumedTransactions,
        consumedOverridesCount: consumedTransactions,
        failedCount: failedTransactions,
      },
    };
  }

  async getTrends(days: number = 14): Promise<DailyTrendPoint[]> {
    const safeDays = Math.min(Math.max(days, 3), 30);
    const result: DailyTrendPoint[] = [];

    const now = new Date();
    for (let i = safeDays - 1; i >= 0; i -= 1) {
      const d = new Date(now.getTime() - i * 24 * 60 * 60 * 1000);
      const dayStart = new Date(d.getFullYear(), d.getMonth(), d.getDate());
      const dayEnd = new Date(d.getFullYear(), d.getMonth(), d.getDate(), 23, 59, 59, 999);
      const dateKey = dayStart.toISOString().slice(0, 10);

      const [tasksCreated, completions, restrictions, paidOverrides] =
        await Promise.all([
          this.prisma.task.count({
            where: { createdAt: { gte: dayStart, lte: dayEnd } },
          }),
          this.prisma.completionRecord.count({
            where: { completedAt: { gte: dayStart, lte: dayEnd } },
          }),
          this.prisma.restrictionEvent.count({
            where: { occurredAt: { gte: dayStart, lte: dayEnd } },
          }),
          this.prisma.paymentTransaction.count({
            where: {
              status: PaymentTransactionStatus.CONSUMED,
              consumedAt: { gte: dayStart, lte: dayEnd },
            },
          }),
        ]);

      result.push({
        date: dateKey,
        tasksCreated,
        completions,
        restrictions,
        paidOverrides,
      });
    }

    return result;
  }

  async getRecentActivity(limit: number = 20) {
    const safeLimit = Math.min(Math.max(limit, 5), 50);

    const [recentRestrictions, recentCompletions, recentPayments, recentAudits] =
      await Promise.all([
        this.prisma.restrictionEvent.findMany({
          take: safeLimit,
          orderBy: { occurredAt: 'desc' },
          include: {
            user: { select: { id: true, email: true, displayName: true } },
          },
        }),
        this.prisma.completionRecord.findMany({
          take: safeLimit,
          orderBy: { completedAt: 'desc' },
          include: {
            user: { select: { id: true, email: true, displayName: true } },
            task: { select: { id: true, title: true, taskType: true } },
          },
        }),
        this.prisma.paymentTransaction.findMany({
          take: safeLimit,
          orderBy: { createdAt: 'desc' },
          include: {
            user: { select: { id: true, email: true, displayName: true } },
          },
        }),
        this.prisma.adminAuditLog.findMany({
          take: safeLimit,
          orderBy: { createdAt: 'desc' },
        }),
      ]);

    const feed = [
      ...recentRestrictions.map((r) => ({
        type: 'RESTRICTION' as const,
        id: r.id,
        timestamp: r.occurredAt,
        user: r.user,
        description: `Restriction ${r.eventType} ${r.outcome}: ${r.reason}`,
      })),
      ...recentCompletions.map((c) => ({
        type: 'COMPLETION' as const,
        id: c.id,
        timestamp: c.completedAt,
        user: c.user,
        description: `Completed task: ${c.task.title}`,
      })),
      ...recentPayments.map((p) => ({
        type: 'PAYMENT' as const,
        id: p.id,
        timestamp: p.createdAt,
        user: p.user,
        description: `M-Pesa payment KES ${Number(p.amount).toFixed(2)} (${p.status})`,
      })),
      ...recentAudits.map((a) => ({
        type: 'AUDIT' as const,
        id: a.id,
        timestamp: a.createdAt,
        user: { id: a.actorAdminId ?? 'system', email: a.actorEmail, displayName: 'Admin' },
        description: `Admin action: ${a.action} (${a.outcome})`,
      })),
    ];

    feed.sort((a, b) => b.timestamp.getTime() - a.timestamp.getTime());
    return feed.slice(0, safeLimit);
  }
}
