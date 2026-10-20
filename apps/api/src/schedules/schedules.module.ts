import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { ScheduleTemplatesController } from './schedule-templates.controller.js';
import { ScheduleTemplatesService } from './schedule-templates.service.js';

@Module({
  imports: [AuthModule],
  controllers: [ScheduleTemplatesController],
  providers: [ScheduleTemplatesService],
  exports: [ScheduleTemplatesService],
})
export class SchedulesModule {}
