import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import {
  OverrideRecordStatus,
  RestrictionEventType,
  RestrictionOutcome,
} from '@prisma/client';
import { IsEnum, IsOptional, IsString } from 'class-validator';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminPaginationQueryDto } from '../common/admin-pagination.dto.js';
import { AdminRestrictionsService } from './admin-restrictions.service.js';

class RestrictionsFilterDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsEnum(RestrictionEventType)
  eventType?: RestrictionEventType;

  @IsOptional()
  @IsEnum(RestrictionOutcome)
  outcome?: RestrictionOutcome;

  @IsOptional()
  @IsString()
  userId?: string;

  @IsOptional()
  @IsString()
  localDayKey?: string;
}

class OverridesFilterDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsEnum(OverrideRecordStatus)
  status?: OverrideRecordStatus;

  @IsOptional()
  @IsString()
  userId?: string;

  @IsOptional()
  @IsString()
  localDayKey?: string;
}

@Controller('admin/restrictions')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminRestrictionsController {
  constructor(private readonly restrictionsService: AdminRestrictionsService) {}

  @Get()
  async listRestrictions(@Query() query: RestrictionsFilterDto) {
    return this.restrictionsService.listRestrictionEvents(query);
  }

  @Get('overrides')
  async listOverrides(@Query() query: OverridesFilterDto) {
    return this.restrictionsService.listOverrides(query);
  }
}
