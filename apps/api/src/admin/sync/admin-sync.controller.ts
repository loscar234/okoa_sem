import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { SyncBatchOutcome } from '@prisma/client';
import { IsEnum, IsOptional, IsString } from 'class-validator';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminPaginationQueryDto } from '../common/admin-pagination.dto.js';
import { AdminSyncService } from './admin-sync.service.js';

class SyncBatchesFilterDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsEnum(SyncBatchOutcome)
  outcome?: SyncBatchOutcome;

  @IsOptional()
  @IsString()
  userId?: string;
}

@Controller('admin/sync')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminSyncController {
  constructor(private readonly syncService: AdminSyncService) {}

  @Get('batches')
  async listBatches(@Query() query: SyncBatchesFilterDto) {
    return this.syncService.listBatches(query);
  }

  @Get('summary')
  async getSummary() {
    return this.syncService.getSummary();
  }
}
