import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminDashboardService } from './admin-dashboard.service.js';
import { AdminSyncService } from '../sync/admin-sync.service.js';

@Controller('admin/dashboard')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminDashboardController {
  constructor(
    private readonly dashboardService: AdminDashboardService,
    private readonly syncService: AdminSyncService,
  ) {}

  @Get('stats')
  async getStats() {
    const [overview, trends, recentActivity, syncSummary] = await Promise.all([
      this.dashboardService.getOverview(),
      this.dashboardService.getTrends(14),
      this.dashboardService.getRecentActivity(20),
      this.syncService.getSummary(),
    ]);

    return {
      users: overview.users,
      tasks: {
        total: overview.tasks.total,
        completedToday: overview.tasks.completedToday,
      },
      restrictions: {
        total: overview.restrictions.totalEvents,
        today: overview.restrictions.activeToday,
      },
      payments: {
        totalAmountKes: overview.payments.totalRevenueKes,
        count: overview.payments.paidAvailableCount,
        overridesTodayCount: overview.restrictions.overridesToday,
      },
      sync: {
        activeSyncedDevices: syncSummary.pendingUsers.length,
        totalProcessedMutations: syncSummary.processedMutations,
        totalBatchLogs: syncSummary.totalPast24h,
        recentFailures: syncSummary.recentFailures.length,
      },
      recentActivity,
      trends: {
        taskCreations14Days: trends.map((item) => ({
          date: item.date,
          count: item.tasksCreated,
        })),
        restrictions14Days: trends.map((item) => ({
          date: item.date,
          count: item.restrictions,
        })),
      },
    };
  }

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
