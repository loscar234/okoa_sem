import { TaskType } from '@prisma/client';
import {
  IsArray,
  IsBoolean,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Min,
} from 'class-validator';
import { MIN_TASK_DURATION_MINUTES } from '../../common/task-duration.js';

export class UpdateTaskDto {
  @IsString()
  @IsNotEmpty()
  @IsOptional()
  templateId?: string;

  @IsString()
  @IsNotEmpty()
  @IsOptional()
  title?: string;

  @IsString()
  @IsOptional()
  description?: string;

  @IsEnum(TaskType, {
    message: 'taskType must be one of: TIME, APPLICATION, MOVEMENT',
  })
  @IsOptional()
  taskType?: TaskType;

  @IsBoolean()
  @IsOptional()
  enforceWithTime?: boolean;

  @IsInt()
  @Min(MIN_TASK_DURATION_MINUTES, {
    message: `targetDurationMinutes must be at least ${MIN_TASK_DURATION_MINUTES} minutes`,
  })
  @IsOptional()
  targetDurationMinutes?: number;

  @IsInt()
  @Min(1)
  @IsOptional()
  targetStepCount?: number;

  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  allowedPackages?: string[];

  @IsBoolean()
  @IsOptional()
  isArchived?: boolean;

  @IsInt()
  @Min(1)
  version!: number;
}
