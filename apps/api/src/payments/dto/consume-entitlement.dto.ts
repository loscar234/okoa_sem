import { IsEnum, IsISO8601, IsNotEmpty, IsOptional } from 'class-validator';

export enum PaidOverrideTypeDto {
  FULL = 'FULL',
  PARTIAL = 'PARTIAL',
}

export class ConsumeEntitlementDto {
  @IsEnum(PaidOverrideTypeDto)
  overrideType!: PaidOverrideTypeDto;

  @IsOptional()
  @IsISO8601()
  newStartTime?: string;
}

export class PaymentStatusParamDto {
  @IsNotEmpty()
  transactionId!: string;
}