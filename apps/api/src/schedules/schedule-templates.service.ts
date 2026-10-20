import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateScheduleTemplateDto } from './dto/create-schedule-template.dto.js';
import { UpdateScheduleTemplateDto } from './dto/update-schedule-template.dto.js';

@Injectable()
export class ScheduleTemplatesService {
  constructor(private readonly prisma: PrismaService) {}

  private validateTimeSequence(startTime: string, endTime: string): void {
    const [startHour, startMin] = startTime.split(':').map(Number);
    const [endHour, endMin] = endTime.split(':').map(Number);
    const startMinutes = startHour * 60 + startMin;
    const endMinutes = endHour * 60 + endMin;

    if (endMinutes <= startMinutes) {
      throw new BadRequestException(
        'endTime must be logically after startTime',
      );
    }
  }

  async create(userId: string, dto: CreateScheduleTemplateDto) {
    // 1. If taskId is provided, verify it belongs to this tenant and is active
    if (dto.taskId) {
      const task = await this.prisma.task.findFirst({
        where: {
          id: dto.taskId,
          userId,
          deletedAt: null,
        },
      });

      if (!task) {
        throw new NotFoundException(
          `Referenced task with ID ${dto.taskId} not found or access denied`,
        );
      }
    }

    // 2. Double-check logical time order
    this.validateTimeSequence(dto.startTime, dto.endTime);

    // 3. Create schedule template with version = 1
    return this.prisma.scheduleTemplate.create({
      data: {
        userId,
        taskId: dto.taskId,
        name: dto.name.trim(),
        startTime: dto.startTime,
        endTime: dto.endTime,
        daysOfWeek: dto.daysOfWeek,
        recurrenceType: dto.recurrenceType ?? 'daily',
        isActive: dto.isActive ?? true,
        version: 1,
      },
      include: {
        task: true,
      },
    });
  }

  async findAll(userId: string) {
    return this.prisma.scheduleTemplate.findMany({
      where: {
        userId,
        deletedAt: null,
      },
      include: {
        task: true,
      },
      orderBy: {
        createdAt: 'desc',
      },
    });
  }

  async findOne(userId: string, id: string) {
    const template = await this.prisma.scheduleTemplate.findFirst({
      where: {
        id,
        userId,
        deletedAt: null,
      },
      include: {
        task: true,
      },
    });

    if (!template) {
      throw new NotFoundException(`Schedule template with ID ${id} not found`);
    }

    return template;
  }

  async update(userId: string, id: string, dto: UpdateScheduleTemplateDto) {
    // 1. Verify existence & tenant ownership
    const existing = await this.prisma.scheduleTemplate.findFirst({
      where: {
        id,
        userId,
        deletedAt: null,
      },
    });

    if (!existing) {
      throw new NotFoundException(`Schedule template with ID ${id} not found`);
    }

    // 2. Optimistic Concurrency Control (OCC)
    if (existing.version !== dto.version) {
      throw new ConflictException(
        `Optimistic lock failure: Schedule template version mismatch (expected ${dto.version}, found ${existing.version}). Please reload and retry.`,
      );
    }

    // 3. Validate new taskId if changed
    if (dto.taskId !== undefined && dto.taskId !== null) {
      const task = await this.prisma.task.findFirst({
        where: {
          id: dto.taskId,
          userId,
          deletedAt: null,
        },
      });

      if (!task) {
        throw new NotFoundException(
          `Referenced task with ID ${dto.taskId} not found or access denied`,
        );
      }
    }

    // 4. Validate combined start/end times if either is updated
    const effectiveStart = dto.startTime ?? existing.startTime;
    const effectiveEnd = dto.endTime ?? existing.endTime;
    this.validateTimeSequence(effectiveStart, effectiveEnd);

    // 5. Update and increment version
    return this.prisma.scheduleTemplate.update({
      where: { id },
      data: {
        name: dto.name !== undefined ? dto.name.trim() : undefined,
        taskId: dto.taskId !== undefined ? dto.taskId : undefined,
        startTime: dto.startTime,
        endTime: dto.endTime,
        daysOfWeek: dto.daysOfWeek,
        recurrenceType: dto.recurrenceType,
        isActive: dto.isActive,
        version: existing.version + 1,
      },
      include: {
        task: true,
      },
    });
  }

  async remove(userId: string, id: string) {
    const existing = await this.prisma.scheduleTemplate.findFirst({
      where: {
        id,
        userId,
        deletedAt: null,
      },
    });

    if (!existing) {
      throw new NotFoundException(`Schedule template with ID ${id} not found`);
    }

    // Soft delete
    return this.prisma.scheduleTemplate.update({
      where: { id },
      data: {
        deletedAt: new Date(),
        version: existing.version + 1,
      },
    });
  }
}
