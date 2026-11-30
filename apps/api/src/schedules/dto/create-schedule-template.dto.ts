import {
  ArrayNotEmpty,
  ArrayUnique,
  IsArray,
  IsBoolean,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  Min,
} from 'class-validator';
import { IsAfterTime } from './is-after-time.decorator.js';
import { MinScheduleDuration } from '../../common/validators/min-schedule-duration.decorator.js';

export class CreateScheduleTemplateDto {
  @IsString()
  @IsOptional()
  taskId?: string;

  @IsString()
  @IsNotEmpty()
  name!: string;

  @IsString()
  @Matches(/^([0-1][0-9]|2[0-3]):[0-5][0-9]$/, {
    message: 'startTime must be in HH:mm 24-hour format (e.g. 08:30)',
  })
  startTime!: string;

  @IsString()
  @Matches(/^([0-1][0-9]|2[0-3]):[0-5][0-9]$/, {
    message: 'endTime must be in HH:mm 24-hour format (e.g. 17:00)',
  })
  @IsAfterTime('startTime', {
    message: 'endTime must be logically after startTime',
  })
  @MinScheduleDuration()
  endTime!: string;

  @IsArray()
  @ArrayNotEmpty({ message: 'daysOfWeek must contain at least one day (1-7)' })
  @IsInt({ each: true, message: 'Each day of week must be an integer' })
  @Min(1, { each: true, message: 'Day of week must be at least 1 (Monday)' })
  @Max(7, { each: true, message: 'Day of week must be at most 7 (Sunday)' })
  @ArrayUnique({ message: 'daysOfWeek cannot contain duplicate days' })
  daysOfWeek!: number[];

  @IsString()
  @IsOptional()
  recurrenceType?: string;

  @IsBoolean()
  @IsOptional()
  isActive?: boolean;
}
