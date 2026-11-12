import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { PrismaModule } from '../../prisma/prisma.module.js';
import { AdminAuditModule } from '../audit/admin-audit.module.js';
import { AdminAuthController } from './admin-auth.controller.js';
import { AdminAuthService } from './admin-auth.service.js';
import { AdminCsrfGuard } from './guards/admin-csrf.guard.js';
import { AdminJwtGuard } from './guards/admin-jwt.guard.js';

@Module({
  imports: [
    PrismaModule,
    AdminAuditModule,
    JwtModule.register({}),
  ],
  controllers: [AdminAuthController],
  providers: [AdminAuthService, AdminJwtGuard, AdminCsrfGuard],
  exports: [AdminAuthService, AdminJwtGuard, AdminCsrfGuard],
})
export class AdminAuthModule {}
