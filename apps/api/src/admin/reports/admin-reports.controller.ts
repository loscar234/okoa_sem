import {
  BadRequestException,
  Controller,
  Get,
  Query,
  Res,
  UseGuards,
} from '@nestjs/common';
import type { Response } from 'express';
import {
  CurrentAdmin,
  type AdminPrincipal,
} from '../auth/decorators/current-admin.decorator.js';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import {
  AdminReportsService,
  type ReportType,
} from './admin-reports.service.js';

const VALID_TYPES = new Set<ReportType>([
  'all',
  'users',
  'tasks',
  'completions',
  'restrictions',
  'payments',
  'overrides',
  'sync',
]);

@Controller('admin/reports')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminReportsController {
  constructor(private readonly reportsService: AdminReportsService) {}

  @Get('export')
  async exportReport(
    @Query('type') type: string,
    @Query('status') status: string | undefined,
    @Query('dateFrom') dateFrom: string | undefined,
    @Query('dateTo') dateTo: string | undefined,
    @CurrentAdmin() admin: AdminPrincipal,
    @Res() res: Response,
  ) {
    if (!type || !VALID_TYPES.has(type.toLowerCase() as ReportType)) {
      throw new BadRequestException(
        `Invalid report type. Supported types: ${Array.from(VALID_TYPES).join(', ')}`,
      );
    }

    const parsedDateFrom = dateFrom ? new Date(dateFrom) : undefined;
    const parsedDateTo = dateTo ? new Date(dateTo) : undefined;
    if (
      (parsedDateFrom && Number.isNaN(parsedDateFrom.getTime())) ||
      (parsedDateTo && Number.isNaN(parsedDateTo.getTime()))
    ) {
      throw new BadRequestException('dateFrom and dateTo must be valid dates.');
    }
    if (parsedDateFrom && parsedDateTo && parsedDateFrom > parsedDateTo) {
      throw new BadRequestException('dateFrom must not be after dateTo.');
    }

    const { buffer, filename } = await this.reportsService.generateReport(
      type.toLowerCase() as ReportType,
      {
        status,
        dateFrom: parsedDateFrom,
        dateTo: parsedDateTo,
      },
      admin,
    );

    res.setHeader(
      'Content-Type',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
    res.setHeader('Content-Length', buffer.length);
    res.end(buffer);
  }
}
