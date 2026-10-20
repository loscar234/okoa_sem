import {
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsObject,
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
}

export enum SyncAction {
  UPSERT = 'UPSERT',
  DELETE = 'DELETE',
}

export class MutationDto {
  @IsString()
  @IsNotEmpty()
  localId!: string;

  @IsEnum(SyncEntityType, {
    message:
      'entityType must be one of: TASK, SCHEDULE_TEMPLATE, SCHEDULE_OCCURRENCE, COMPLETION, OVERRIDE, AUDIT',
  })
  entityType!: SyncEntityType;

  @IsEnum(SyncAction, {
    message: 'action must be UPSERT or DELETE',
  })
  action!: SyncAction;

  @IsInt()
  @Min(0)
  baseVersion!: number;

  @IsObject()
  payload!: Record<string, any>;
}
