import { Type } from 'class-transformer';
import {
  IsDate,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsObject,
  IsOptional,
  IsString,
  Min,
} from 'class-validator';

export enum SyncEntityType {
  TASK = 'TASK',
  SCHEDULE_TEMPLATE = 'SCHEDULE_TEMPLATE',
  SCHEDULE_OCCURRENCE = 'SCHEDULE_OCCURRENCE',
  COMPLETION = 'COMPLETION',
  OVERRIDE = 'OVERRIDE',
  AUDIT = 'AUDIT',
  RESTRICTION_EVENT = 'RESTRICTION_EVENT',
}

export enum SyncAction {
  UPSERT = 'UPSERT',
  DELETE = 'DELETE',
}

export class MutationDto {
  @IsString()
  @IsNotEmpty()
  localId!: string;

  @IsOptional()
  @IsString()
  mutationId?: string;

  @IsEnum(SyncEntityType, {
    message:
      'entityType must be one of: TASK, SCHEDULE_TEMPLATE, SCHEDULE_OCCURRENCE, COMPLETION, OVERRIDE, AUDIT, RESTRICTION_EVENT',
  })
  entityType!: SyncEntityType;

  @IsEnum(SyncAction, {
    message: 'action must be UPSERT or DELETE',
  })
  action!: SyncAction;

  @IsInt()
  @Min(0)
  baseVersion!: number;

  @IsOptional()
  @Type(() => Date)
  @IsDate()
  occurredAt?: Date;

  @IsObject()
  payload!: Record<string, any>;
}
