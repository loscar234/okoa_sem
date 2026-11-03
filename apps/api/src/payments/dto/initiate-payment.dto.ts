import { IsNotEmpty, IsString, IsUUID, Matches, MaxLength } from 'class-validator';

export class InitiatePaymentDto {
  @IsUUID()
  occurrenceId!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(32)
  @Matches(/^\+?2547\d{8}$/, {
    message: 'phoneNumber must be a Kenyan mobile number such as 254712345678',
  })
  phoneNumber!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(128)
  idempotencyKey!: string;
}