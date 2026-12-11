import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  ForbiddenException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateTaskDto } from './dto/create-task.dto.js';
import { UpdateTaskDto } from './dto/update-task.dto.js';
import { validateTaskDuration } from '../common/task-duration.js';

@Injectable()
export class TasksService {
  constructor(private readonly prisma: PrismaService) {}

  private validateDuration(
    durationMinutes: number | null | undefined,
    taskType: string,
    enforceWithTime = false,
  ): void {
    try {
      validateTaskDuration(durationMinutes, taskType, enforceWithTime);
    } catch (error) {
      throw new BadRequestException((error as Error).message);
    }
  }

  async create(userId: string, dto: CreateTaskDto) {
    this.validateDuration(
      dto.targetDurationMinutes,
      dto.taskType,
      dto.enforceWithTime,
    );
    // 1. Verify that referenced ScheduleTemplate belongs to user
    if (dto.templateId) {
      const template = await this.prisma.scheduleTemplate.findFirst({
        where: { id: dto.templateId, userId, deletedAt: null },
      });
      if (!template) {
        throw new NotFoundException(
          `Referenced schedule template with ID ${dto.templateId} not found or access denied`,
        );
      }
    }

    // 2. Create the Task as a direct child of the ScheduleTemplate
    return this.prisma.task.create({
      data: {
        userId,
        templateId: dto.templateId,
        title: dto.title.trim(),
        description: dto.description?.trim(),
        taskType: dto.taskType,
        enforceWithTime: dto.enforceWithTime ?? false,
        targetDurationMinutes: dto.targetDurationMinutes,
        targetStepCount: dto.targetStepCount,
        allowedPackages: dto.allowedPackages ?? [],
        version: 1,
        isArchived: false,
      },
    });
  }

  async findAll(userId: string) {
    return this.prisma.task.findMany({
      where: {
        userId,
        deletedAt: null,
      },
      orderBy: {
        createdAt: 'desc',
      },
    });
  }

  async findOne(userId: string, id: string) {
    const task = await this.prisma.task.findFirst({
      where: {
        id,
        userId,
        deletedAt: null,
      },
    });

    if (!task) {
      throw new NotFoundException(`Task with ID ${id} not found`);
    }

    return task;
  }

  async update(userId: string, id: string, dto: UpdateTaskDto) {
    // 1. Verify existence & tenant ownership
    const existing = await this.prisma.task.findFirst({
      where: {
        id,
        userId,
        deletedAt: null,
      },
    });

    if (!existing) {
      throw new NotFoundException(`Task with ID ${id} not found`);
    }

    this.validateDuration(
      dto.targetDurationMinutes ?? existing.targetDurationMinutes,
      dto.taskType ?? existing.taskType,
      dto.enforceWithTime ?? existing.enforceWithTime,
    );

    // --- 30 MINUTE LOCK CHECK ---
    const startTime =
      (existing as any).startTime || (existing as any).template?.startTime;
    if (startTime) {
      const now = new Date();
      const parts = startTime.split(':');
      if (parts.length === 2) {
        const scheduledTime = new Date(
          now.getFullYear(),
          now.getMonth(),
          now.getDate(),
          parseInt(parts[0], 10),
          parseInt(parts[1], 10),
        );
        const diffMinutes = (scheduledTime.getTime() - now.getTime()) / 60000;
        if (diffMinutes <= 30) {
          throw new ForbiddenException(
            'Task is locked. It starts in less than 30 minutes or has already started.',
          );
        }
      }
    }
    // 2. Optimistic Concurrency Control (OCC)
    if (existing.version !== dto.version) {
      throw new ConflictException(
        `Optimistic lock failure: Task version mismatch (expected ${dto.version}, found ${existing.version}). Please reload and retry.`,
      );
    }

    // 3. Validate new templateId if changed
    if (dto.templateId !== undefined) {
      const template = await this.prisma.scheduleTemplate.findFirst({
        where: {
          id: dto.templateId,
          userId,
          deletedAt: null,
        },
      });

      if (!template) {
        throw new NotFoundException(
          `Referenced schedule template with ID ${dto.templateId} not found or access denied`,
        );
      }
    }

    // 4. Atomically update and increment version
    return this.prisma.task.update({
      where: { id },
      data: {
        templateId: dto.templateId,
        title: dto.title !== undefined ? dto.title.trim() : undefined,
        description:
          dto.description !== undefined ? dto.description?.trim() : undefined,
        taskType: dto.taskType,
        enforceWithTime: dto.enforceWithTime,
        targetDurationMinutes: dto.targetDurationMinutes,
        targetStepCount: dto.targetStepCount,
        allowedPackages: dto.allowedPackages,
        isArchived: dto.isArchived,
        version: existing.version + 1,
      },
    });
  }

  async remove(userId: string, id: string) {
    const existing = await this.prisma.task.findFirst({
      where: {
        id,
        userId,
        deletedAt: null,
      },
    });

    if (!existing) {
      throw new NotFoundException(`Task with ID ${id} not found`);
    }

    // --- 30 MINUTE LOCK CHECK ---
    const startTime =
      (existing as any).startTime || (existing as any).template?.startTime;
    if (startTime) {
      const now = new Date();
      const parts = startTime.split(':');
      if (parts.length === 2) {
        const scheduledTime = new Date(
          now.getFullYear(),
          now.getMonth(),
          now.getDate(),
          parseInt(parts[0], 10),
          parseInt(parts[1], 10),
        );
        const diffMinutes = (scheduledTime.getTime() - now.getTime()) / 60000;
        if (diffMinutes <= 30) {
          throw new ForbiddenException(
            'Task is locked. It starts in less than 30 minutes or has already started.',
          );
        }
      }
    }
    // Soft delete
    return this.prisma.task.update({
      where: { id },
      data: {
        deletedAt: new Date(),
        version: existing.version + 1,
      },
    });
  }
}
