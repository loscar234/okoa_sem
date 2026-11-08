import { IsObject, IsOptional } from 'class-validator';

export class DarajaCallbackDto {
  @IsOptional()
  @IsObject()
  Body?: Record<string, unknown>;

  @IsOptional()
  @IsObject()
  body?: Record<string, unknown>;
}
