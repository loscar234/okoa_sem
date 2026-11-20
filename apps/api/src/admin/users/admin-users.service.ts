import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AccountStatus, Prisma, UserRole } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { AdminAuditService } from '../audit/admin-audit.service.js';
import { toAdminTaskDto } from '../tasks/admin-tasks.service.js';
import type { AdminPrincipal } from '../auth/decorators/current-admin.decorator.js';
import {
  AdminPaginationQueryDto,
  buildPaginatedResult,
  PaginatedResult,
} from '../common/admin-pagination.dto.js';

export interface AdminUserListItem {
  id: string;
  email: string;
  displayName: string;
  role: UserRole;
  status: AccountStatus;
  createdAt: Date;
  lastLoginAt: Date | null;
  lastSyncAttemptAt: Date | null;
  lastSyncSuccessAt: Date | null;
  lastSyncStatus: string | null;
  lastReportedPendingCount: number;
  activeSyncBatchId: string | null;
  activeSyncStatus: string | null;
  activeSyncTotalItems: number | null;
  activeSyncProcessedItems: number | null;
  activeSyncSuccessfulItems: number | null;
  activeSyncFailedItems: number | null;
  activeSyncStage: string | null;
  activeSyncStartedAt: Date | null;
  activeSyncUpdatedAt: Date | null;
  tasksCount: number;
  completionsCount: number;
  restrictionsCount: number;
  paymentsCount: number;
}

@Injectable()
export class AdminUsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly auditService: AdminAuditService,
  ) {}

  async listUsers(
    query: AdminPaginationQueryDto & {
      role?: UserRole;
      status?: AccountStatus;
    },
  ): Promise<PaginatedResult<AdminUserListItem>> {
    const where: Prisma.UserWhereInput = {};

    if (query.role) {
      where.role = query.role;
    }
    if (query.status) {
      where.status = query.status;
    }
    if (query.q && query.q.trim()) {
      const q = query.q.trim();
      where.OR = [
        { email: { contains: q, mode: 'insensitive' } },
        { displayName: { contains: q, mode: 'insensitive' } },
      ];
    }

    const [total, users] = await Promise.all([
      this.prisma.user.count({ where }),
      this.prisma.user.findMany({
        where,
        skip: query.skip,
        take: query.limit,
        orderBy: { createdAt: 'desc' },
        select: {
          id: true,
          email: true,
          displayName: true,
          role: true,
          status: true,
          createdAt: true,
          lastLoginAt: true,
          lastSyncAttemptAt: true,
          lastSyncSuccessAt: true,
          lastSyncStatus: true,
          lastReportedPendingCount: true,
          _count: {
            select: {
              tasks: true,
              completionRecords: true,
              restrictionEvents: true,
              paymentTransactions: true,
            },
          },
        },
      }),
    ]);

    const latestBatches = await this.prisma.syncBatchLog.findMany({
      where: { userId: { in: users.map((u) => u.id) } },
      orderBy: { startedAt: 'desc' },
      distinct: ['userId'],
      select: {
        userId: true,
        batchId: true,
        status: true,
        totalItems: true,
        processedItems: true,
        successfulItems: true,
        failedItems: true,
        currentStage: true,
        startedAt: true,
        updatedAt: true,
      },
    });
    const latestBatchByUser = new Map(
      latestBatches.map((batch) => [batch.userId, batch]),
    );

    const items: AdminUserListItem[] = users.map((u) => {
      const latestBatch = latestBatchByUser.get(u.id);
      return {
        id: u.id,
        email: u.email,
        displayName: u.displayName,
        role: u.role,
        status: u.status,
        createdAt: u.createdAt,
        lastLoginAt: u.lastLoginAt,
        lastSyncAttemptAt: u.lastSyncAttemptAt,
        lastSyncSuccessAt: u.lastSyncSuccessAt,
        lastSyncStatus: u.lastSyncStatus,
        lastReportedPendingCount: u.lastReportedPendingCount,
        activeSyncBatchId: latestBatch?.batchId ?? null,
        activeSyncStatus: latestBatch?.status ?? null,
        activeSyncTotalItems: latestBatch?.totalItems ?? null,
        activeSyncProcessedItems: latestBatch?.processedItems ?? null,
        activeSyncSuccessfulItems: latestBatch?.successfulItems ?? null,
        activeSyncFailedItems: latestBatch?.failedItems ?? null,
        activeSyncStage: latestBatch?.currentStage ?? null,
        activeSyncStartedAt: latestBatch?.startedAt ?? null,
        activeSyncUpdatedAt: latestBatch?.updatedAt ?? null,
        tasksCount: u._count.tasks,
        completionsCount: u._count.completionRecords,
        restrictionsCount: u._count.restrictionEvents,
        paymentsCount: u._count.paymentTransactions,
      };
    });

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getUserById(id: string) {
    const user = await this.prisma.user.findUnique({
      where: { id },
      select: {
        id: true,
        email: true,
        displayName: true,
        role: true,
        status: true,
        createdAt: true,
        updatedAt: true,
        lastLoginAt: true,
        lastSyncAttemptAt: true,
        lastSyncSuccessAt: true,
        lastSyncStatus: true,
        lastReportedPendingCount: true,
        failedLoginAttempts: true,
        lockedUntil: true,
        _count: {
          select: {
            tasks: true,
            scheduleTemplates: true,
            scheduleOccurrences: true,
            completionRecords: true,
            overrideRecords: true,
            restrictionEvents: true,
            paymentTransactions: true,
            syncBatchLogs: true,
          },
        },
      },
    });

    if (!user) {
      throw new NotFoundException('User not found.');
    }

    const [
      recentTasks,
      recentCompletions,
      recentRestrictions,
      recentPayments,
      recentSyncs,
    ] = await Promise.all([
      this.prisma.task.findMany({
        where: { userId: id, deletedAt: null },
        take: 10,
        orderBy: { createdAt: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
          template: {
            include: {
              occurrences: {
                take: 1,
                orderBy: { scheduledDate: 'desc' },
              },
            },
          },
          _count: {
            select: { completionRecords: true, paymentTransactions: true },
          },
        },
      }),
      this.prisma.completionRecord.findMany({
        where: { userId: id },
        take: 10,
        orderBy: { completedAt: 'desc' },
        include: { task: { select: { title: true, taskType: true } } },
      }),
      this.prisma.restrictionEvent.findMany({
        where: { userId: id },
        take: 10,
        orderBy: { occurredAt: 'desc' },
      }),
      this.prisma.paymentTransaction.findMany({
        where: { userId: id },
        take: 10,
        orderBy: { createdAt: 'desc' },
        select: {
          id: true,
          amount: true,
          status: true,
          mpesaReceiptNumber: true,
          createdAt: true,
          confirmedAt: true,
          consumedAt: true,
          resultDescription: true,
        },
      }),
      this.prisma.syncBatchLog.findMany({
        where: { userId: id },
        take: 10,
        orderBy: { receivedAt: 'desc' },
      }),
    ]);

    const { _count, ...userDetails } = user;
    const taskCount = _count.tasks;
    return {
      user: {
        ...userDetails,
        tasks: recentTasks.map(toAdminTaskDto),
        tasksCount: taskCount,
        scheduleTemplatesCount: _count.scheduleTemplates,
        scheduleOccurrencesCount: _count.scheduleOccurrences,
        completionsCount: _count.completionRecords,
        overridesCount: _count.overrideRecords,
        restrictionsCount: _count.restrictionEvents,
        paymentsCount: _count.paymentTransactions,
        syncBatchesCount: _count.syncBatchLogs,
        restrictionEvents: recentRestrictions,
        paymentTransactions: recentPayments,
        recentTasks: recentTasks.map(toAdminTaskDto),
        recentCompletions,
        recentRestrictions,
        recentPayments,
        recentSyncs,
      },
    };
  }

  async updateUserStatus(
    id: string,
    newStatus: AccountStatus,
    admin: AdminPrincipal,
    reason?: string,
  ) {
    if (id === admin.adminId) {
      throw new ForbiddenException(
        'Administrators cannot alter their own account status.',
      );
    }

    const targetUser = await this.prisma.user.findUnique({ where: { id } });
    if (!targetUser) {
      throw new NotFoundException('User not found.');
    }

    if (
      newStatus !== AccountStatus.ACTIVE &&
      newStatus !== AccountStatus.SUSPENDED
    ) {
      throw new BadRequestException('Invalid account status.');
    }

    const updated = await this.prisma.user.update({
      where: { id },
      data: { status: newStatus },
      select: {
        id: true,
        email: true,
        displayName: true,
        role: true,
        status: true,
      },
    });

    await this.auditService.record({
      actorAdminId: admin.adminId,
      actorEmail: admin.email,
      action: 'ADMIN_USER_STATUS_CHANGE',
      targetType: 'USER',
      targetId: id,
      outcome: 'SUCCESS',
      metadata: {
        previousStatus: targetUser.status,
        newStatus,
        reason: reason || 'Admin updated account status',
      },
    });

    return updated;
  }
}
