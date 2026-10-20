import { Type } from 'class-transformer';
import {
  IsArray,
  IsDate,
  IsOptional,
  ValidateNested,
} from 'class-validator';
import { MutationDto } from './mutation.dto.js';

export class SyncRequestDto {
  @IsOptional()
  @Type(() => Date)
  @IsDate({ message: 'lastSyncTimestamp must be a valid ISO date string' })
  lastSyncTimestamp?: Date;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => MutationDto)
  mutations: MutationDto[] = [];
}
