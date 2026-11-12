import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { Type } from 'class-transformer';
import { IsDate, IsOptional, IsString } from 'class-validator';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminPaginationQueryDto } from '../common/admin-pagination.dto.js';
import { AdminAuditService } from './admin-audit.service.js';

class AuditLogsFilterDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsString()
  actorEmail?: string;

  @IsOptional()
  @IsString()
  action?: string;

  @IsOptional()
  @IsString()
  outcome?: string;

  @IsOptional()
  @Type(() => Date)
  @IsDate()
  dateFrom?: Date;

  @IsOptional()
  @Type(() => Date)
  @IsDate()
  dateTo?: Date;
}

@Controller('admin/audit-logs')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminAuditController {
  constructor(private readonly auditService: AdminAuditService) {}

  @Get()
  async listLogs(@Query() query: AuditLogsFilterDto) {
    return this.auditService.listAuditLogs(query);
  }
}
