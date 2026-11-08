import { IsNotEmpty, IsOptional, IsString, IsUUID, Matches, MaxLength } from 'class-validator';

export class InitiatePaymentDto {
  @IsUUID()
  occurrenceId!: string;

  @IsOptional()
  @IsUUID()
  taskId?: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(32)
  @Matches(/^(\+?254|0)?[17]\d{8}$/, {
    message: 'phoneNumber must be a valid Kenyan mobile number such as 0712345678 or 254712345678',
  })
  phoneNumber!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(128)
  idempotencyKey!: string;
}
