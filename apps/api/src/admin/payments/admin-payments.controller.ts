import { Controller, Get, Param, Query, UseGuards } from '@nestjs/common';
import { PaymentTransactionStatus } from '@prisma/client';
import { IsEnum, IsOptional, IsString } from 'class-validator';
import { AdminCsrfGuard } from '../auth/guards/admin-csrf.guard.js';
import { AdminJwtGuard } from '../auth/guards/admin-jwt.guard.js';
import { AdminPaginationQueryDto } from '../common/admin-pagination.dto.js';
import { AdminPaymentsService } from './admin-payments.service.js';

class PaymentsFilterDto extends AdminPaginationQueryDto {
  @IsOptional()
  @IsEnum(PaymentTransactionStatus)
  status?: PaymentTransactionStatus;

  @IsOptional()
  @IsString()
  userId?: string;
}

@Controller('admin/payments')
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminPaymentsController {
  constructor(private readonly paymentsService: AdminPaymentsService) {}

  @Get()
  async listPayments(@Query() query: PaymentsFilterDto) {
    return this.paymentsService.listPayments(query);
  }

  @Get('summary')
  async getSummary() {
    return this.paymentsService.getSummary();
  }

  @Get(':id')
  async getPaymentById(@Param('id') id: string) {
    return this.paymentsService.getPaymentById(id);
  }
}
