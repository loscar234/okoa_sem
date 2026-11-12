import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AccountStatus, UserRole } from '@prisma/client';
import { IsEnum, IsOptional, IsString } from 'class-validator';
import {
  CurrentAdmin,
  type AdminPrincipal,
} from '../auth/decorators/current-admin.decorator.js';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminPaginationQueryDto } from '../common/admin-pagination.dto.js';
import { AdminUsersService } from './admin-users.service.js';

class UsersFilterQueryDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsEnum(UserRole)
  role?: UserRole;

  @IsOptional()
  @IsEnum(AccountStatus)
  status?: AccountStatus;
}

class UpdateStatusBodyDto {
  @IsEnum(AccountStatus)
  status!: AccountStatus;

  @IsOptional()
  @IsString()
  reason?: string;
}

@Controller('admin/users')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminUsersController {
  constructor(private readonly usersService: AdminUsersService) {}

  @Get()
  async listUsers(@Query() query: UsersFilterQueryDto) {
    return this.usersService.listUsers(query);
  }

  @Get(':id')
  async getUserById(@Param('id') id: string) {
    return this.usersService.getUserById(id);
  }

  @Patch(':id/status')
  async updateUserStatus(
    @Param('id') id: string,
    @Body() body: UpdateStatusBodyDto,
    @CurrentAdmin() admin: AdminPrincipal,
  ) {
    return this.usersService.updateUserStatus(
      id,
      body.status,
      admin,
      body.reason,
    );
  }
}
