import { Type } from 'class-transformer';
import {
  IsArray,
  IsDate,
  IsInt,
  IsOptional,
  IsString,
  Min,
  ValidateNested,
} from 'class-validator';
import { MutationDto } from './mutation.dto.js';

export class SyncRequestDto {
  @IsOptional()
  @IsString()
  batchId?: string;

  @IsOptional()
  @Type(() => Date)
  @IsDate({ message: 'lastSyncTimestamp must be a valid ISO date string' })
  lastSyncTimestamp?: Date;

  @IsOptional()
  @IsInt()
  @Min(0)
  pendingQueueCount?: number;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => MutationDto)
  mutations: MutationDto[] = [];
}
