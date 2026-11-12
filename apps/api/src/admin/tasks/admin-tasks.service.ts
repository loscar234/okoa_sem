import { Injectable, NotFoundException } from '@nestjs/common';
import { OccurrenceStatus, Prisma, TaskType } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import {
  AdminPaginationQueryDto,
  buildPaginatedResult,
  PaginatedResult,
} from '../common/admin-pagination.dto.js';

@Injectable()
export class AdminTasksService {
  constructor(private readonly prisma: PrismaService) {}

  async listTasks(
    query: AdminPaginationQueryDto & {
      taskType?: TaskType;
      userId?: string;
      isArchived?: boolean;
    },
  ): Promise<PaginatedResult<any>> {
    const where: Prisma.TaskWhereInput = { deletedAt: null };

    if (query.taskType) {
      where.taskType = query.taskType;
    }
    if (query.userId) {
      where.userId = query.userId;
    }
    if (query.isArchived !== undefined) {
      where.isArchived = query.isArchived;
    }
    if (query.q && query.q.trim()) {
      where.title = { contains: query.q.trim(), mode: 'insensitive' };
    }

    const [total, tasks] = await Promise.all([
      this.prisma.task.count({ where }),
      this.prisma.task.findMany({
        where,
        skip: query.skip,
        take: query.limit,
        orderBy: { createdAt: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
          template: { select: { id: true, name: true, startTime: true, endTime: true } },
          _count: { select: { completionRecords: true, paymentTransactions: true } },
        },
      }),
    ]);

    return buildPaginatedResult(tasks, total, query.page, query.limit);
  }

  async getTaskById(id: string) {
    const task = await this.prisma.task.findUnique({
      where: { id },
      include: {
        user: { select: { id: true, email: true, displayName: true } },
        template: {
          include: {
            occurrences: {
              take: 15,
              orderBy: { scheduledDate: 'desc' },
            },
          },
        },
        completionRecords: {
          take: 15,
          orderBy: { completedAt: 'desc' },
        },
        overrideRecords: {
          take: 15,
          orderBy: { createdAt: 'desc' },
        },
      },
    });

    if (!task) {
      throw new NotFoundException('Task not found.');
    }

    return task;
  }

  async listOccurrences(
    query: AdminPaginationQueryDto & {
      scheduledDate?: string;
      status?: OccurrenceStatus;
      userId?: string;
    },
  ) {
    const where: Prisma.ScheduleOccurrenceWhereInput = {};

    if (query.scheduledDate) {
      where.scheduledDate = query.scheduledDate;
    }
    if (query.status) {
      where.status = query.status;
    }
    if (query.userId) {
      where.userId = query.userId;
    }

    const [total, occurrences] = await Promise.all([
      this.prisma.scheduleOccurrence.count({ where }),
      this.prisma.scheduleOccurrence.findMany({
        where,
        skip: query.skip,
        take: query.limit,
        orderBy: { scheduledDate: 'desc' },
        include: {
          user: { select: { id: true, email: true, displayName: true } },
          template: { select: { id: true, name: true, startTime: true, endTime: true } },
          completionRecords: { take: 1, orderBy: { completedAt: 'desc' } },
          overrideRecords: { take: 1, orderBy: { createdAt: 'desc' } },
        },
      }),
    ]);

    return buildPaginatedResult(occurrences, total, query.page, query.limit);
  }
}
