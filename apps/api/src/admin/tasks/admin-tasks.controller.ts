import { Controller, Get, Param, Query, UseGuards } from '@nestjs/common';
import { OccurrenceStatus, TaskType } from '@prisma/client';
import { IsBoolean, IsEnum, IsOptional, IsString } from 'class-validator';
import { Transform } from 'class-transformer';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminPaginationQueryDto } from '../common/admin-pagination.dto.js';
import { AdminTasksService } from './admin-tasks.service.js';

class TasksFilterQueryDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsEnum(OccurrenceStatus)
  status?: OccurrenceStatus;

  @IsOptional()
  @IsEnum(TaskType)
  taskType?: TaskType;

  @IsOptional()
  @IsString()
  userId?: string;

  @IsOptional()
  @Transform(({ value }) => value === 'true' || value === true)
  @IsBoolean()
  isArchived?: boolean;
}

class OccurrencesFilterQueryDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsString()
  scheduledDate?: string;

  @IsOptional()
  @IsEnum(OccurrenceStatus)
  status?: OccurrenceStatus;

  @IsOptional()
  @IsString()
  userId?: string;
}

@Controller('admin/tasks')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminTasksController {
  constructor(private readonly tasksService: AdminTasksService) {}

  @Get()
  async listTasks(@Query() query: TasksFilterQueryDto) {
    return this.tasksService.listTasks(query);
  }

  @Get('occurrences')
  async listOccurrences(@Query() query: OccurrencesFilterQueryDto) {
    return this.tasksService.listOccurrences(query);
  }

  @Get(':id')
  async getTaskById(@Param('id') id: string) {
    return this.tasksService.getTaskById(id);
  }
}
