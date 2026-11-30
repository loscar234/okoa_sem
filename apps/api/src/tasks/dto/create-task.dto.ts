import { TaskType } from '@prisma/client';
import {
  IsArray,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Min,
  Validate,
} from 'class-validator';
import { TaskDurationMinutesConstraint } from '../../common/validators/task-duration.validator.js';

export class CreateTaskDto {
  @IsString()
  @IsNotEmpty()
  @IsOptional()
  templateId?: string;

  @IsString()
  @IsNotEmpty()
  title!: string;

  @IsString()
  @IsOptional()
  description?: string;

  @IsEnum(TaskType, {
    message: 'taskType must be one of: TIME, APPLICATION, MOVEMENT',
  })
  taskType!: TaskType;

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
}
