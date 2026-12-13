import { Module, Logger } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { PassportModule } from '@nestjs/passport';
import { UsersModule } from '../users/users.module.js';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { JwtAuthGuard } from './guards/jwt-auth.guard.js';
import { JwtStrategy } from './strategies/jwt.strategy.js';

const JWT_MIN_LENGTH = 32;

function validateJwtSecret(): string {
  const secret = process.env.JWT_SECRET?.trim();
  const isProduction = process.env.NODE_ENV === 'production';

  if (isProduction) {
    if (!secret || secret.length < JWT_MIN_LENGTH) {
      throw new Error(
        'JWT_SECRET must be set and at least 32 characters in production environment.',
      );
    }
    if (secret === 'fallback_development_secret_only') {
      throw new Error(
        'JWT_SECRET cannot use development default in production.',
      );
    }
  }

  const fallbackSecret = 'dev_only_jwt_secret_' + Math.random().toString(36).slice(2, 15);
  console.warn(
    `[JWT_CONFIG] JWT_SECRET not set or too short, using development fallback (length: ${fallbackSecret.length}). This WILL fail in production.`,
  );

  return secret || fallbackSecret;
}

const jwtSecret = validateJwtSecret();

@Module({
  imports: [
    UsersModule,
    PassportModule.register({ defaultStrategy: 'jwt' }),
    JwtModule.register({
      secret: jwtSecret,
      signOptions: { expiresIn: '15m' },
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, JwtStrategy, JwtAuthGuard],
  exports: [AuthService, JwtAuthGuard, JwtModule],
})
export class AuthModule {}
