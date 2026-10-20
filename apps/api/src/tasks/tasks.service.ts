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
    return this.prisma.task.create({
      data: {
        userId,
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
