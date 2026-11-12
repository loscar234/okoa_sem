import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminDashboardService } from './admin-dashboard.service.js';

@Controller('admin/dashboard')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminDashboardController {
  constructor(private readonly dashboardService: AdminDashboardService) {}

  @Get('overview')
  async getOverview() {
    return this.dashboardService.getOverview();
  }

  @Get('trends')
  async getTrends(@Query('days') days?: string) {
    const parsedDays = days ? Number(days) : 14;
    return this.dashboardService.getTrends(parsedDays);
  }

  @Get('activity')
  async getActivity(@Query('limit') limit?: string) {
    const parsedLimit = limit ? Number(limit) : 20;
    return this.dashboardService.getRecentActivity(parsedLimit);
  }
}
