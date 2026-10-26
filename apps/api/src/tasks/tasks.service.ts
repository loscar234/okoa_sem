import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateTaskDto } from './dto/create-task.dto.js';
import { UpdateTaskDto } from './dto/update-task.dto.js';

@Injectable()
export class TasksService {
  constructor(private readonly prisma: PrismaService) {}

  async create(userId: string, dto: CreateTaskDto) {
    // We use a database transaction to guarantee the parent schedule 
    // and the child task are created and linked atomically.
    return this.prisma.$transaction(async (tx) => {
      // 1. Get today's date key (YYYY-MM-DD) based on Kenya timezone (UTC+3)
      const dateKey = new Intl.DateTimeFormat('en-CA', { 
        timeZone: 'Africa/Nairobi' 
      }).format(new Date());

      // 2. Check if a parent DailySchedule already exists for today
      let dailySchedule = await tx.dailySchedule.findUnique({
        where: {
          userId_dateKey: {
            userId,
            dateKey,
          },
        },
      });

      // 3. Auto-generate the parent schedule systematically if it doesn't exist
      if (!dailySchedule) {
        const totalSchedules = await tx.dailySchedule.count({
          where: { userId },
        });
        
        const scheduleNum = totalSchedules + 1;
        // Format: [Number] [Date] 07:00
        const title = `${scheduleNum} ${dateKey} 07:00`;

        dailySchedule = await tx.dailySchedule.create({
          data: {
            userId,
            scheduleNum,
            title,
            dateKey,
          },
        });
      }

      // 4. Create the Task as a direct child of the DailySchedule
      return tx.task.create({
        data: {
          userId,
          dailyScheduleId: dailySchedule.id, // <-- Enforces Parent/Child link
          title: dto.title.trim(),
          description: dto.description?.trim(),
          taskType: dto.taskType,
          targetDurationMinutes: dto.targetDurationMinutes,
          targetStepCount: dto.targetStepCount,
          allowedPackages: dto.allowedPackages ?? [],
          version: 1,
          isArchived: false,
        },
      });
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

    // 2. Optimistic Concurrency Control (OCC)
    if (existing.version !== dto.version) {
      throw new ConflictException(
        `Optimistic lock failure: Task version mismatch (expected ${dto.version}, found ${existing.version}). Please reload and retry.`,
      );
    }

    // 3. Atomically update and increment version
    return this.prisma.task.update({
      where: { id },
      data: {
        title: dto.title !== undefined ? dto.title.trim() : undefined,
        description:
          dto.description !== undefined ? dto.description?.trim() : undefined,
        taskType: dto.taskType,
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