import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { PrismaModule } from '../prisma/prisma.module.js';
import { AdminAuditModule } from './audit/admin-audit.module.js';
import { AdminAuthModule } from './auth/admin-auth.module.js';
import { AdminDashboardController } from './dashboard/admin-dashboard.controller.js';
import { AdminDashboardService } from './dashboard/admin-dashboard.service.js';
import { AdminPaymentsController } from './payments/admin-payments.controller.js';
import { AdminPaymentsService } from './payments/admin-payments.service.js';
import { AdminReportsController } from './reports/admin-reports.controller.js';
import { AdminReportsService } from './reports/admin-reports.service.js';
import { AdminRestrictionsController } from './restrictions/admin-restrictions.controller.js';
import { AdminRestrictionsService } from './restrictions/admin-restrictions.service.js';
import { AdminSyncController } from './sync/admin-sync.controller.js';
import { AdminSyncService } from './sync/admin-sync.service.js';
import { AdminTasksController } from './tasks/admin-tasks.controller.js';
import { AdminTasksService } from './tasks/admin-tasks.service.js';
import { AdminUsersController } from './users/admin-users.controller.js';
import { AdminUsersService } from './users/admin-users.service.js';

@Module({
  imports: [
    PrismaModule,
    AdminAuditModule,
    AdminAuthModule,
    JwtModule.register({}),
  ],
  controllers: [
    AdminDashboardController,
    AdminUsersController,
    AdminTasksController,
    AdminRestrictionsController,
    AdminPaymentsController,
    AdminSyncController,
    AdminReportsController,
  ],
  providers: [
    AdminDashboardService,
    AdminUsersService,
    AdminTasksService,
    AdminRestrictionsService,
    AdminPaymentsService,
    AdminSyncService,
    AdminReportsService,
  ],
  exports: [
    AdminDashboardService,
    AdminUsersService,
    AdminTasksService,
    AdminRestrictionsService,
    AdminPaymentsService,
    AdminSyncService,
    AdminReportsService,
  ],
})
export class AdminModule {}
