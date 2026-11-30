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
  Validate,
} from 'class-validator';
import { TaskDurationMinutesConstraint } from '../../common/validators/task-duration.validator.js';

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

  @IsInt()
  @Min(1)
  @Validate(TaskDurationMinutesConstraint)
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
