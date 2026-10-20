import {
  IsEmail,
  IsNotEmpty,
  IsString,
  Matches,
  MaxLength,
  MinLength,
} from 'class-validator';

export class RegisterDto {
  @IsEmail({}, { message: 'email must be a valid email address' })
  @IsNotEmpty({ message: 'email is required' })
  @MaxLength(255)
  email!: string;

  @IsString()
  @IsNotEmpty({ message: 'password is required' })
  @MinLength(8, { message: 'password must be at least 8 characters long' })
  @MaxLength(64, { message: 'password cannot exceed 64 characters' })
  @Matches(/^(?=.*[A-Za-z])(?=.*\d)/, {
    message: 'password must contain at least one letter and one number',
  })
  password!: string;

  @IsString()
  @IsNotEmpty({ message: 'displayName is required' })
  @MinLength(2, { message: 'displayName must be at least 2 characters long' })
  @MaxLength(100, { message: 'displayName cannot exceed 100 characters' })
  displayName!: string;
}
