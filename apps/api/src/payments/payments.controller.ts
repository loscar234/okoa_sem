import { Body, Controller, Get, HttpCode, HttpStatus, Param, Post, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { CurrentUser, type CurrentUserPayload } from '../auth/decorators/current-user.decorator.js';
import { Public } from '../auth/decorators/public.decorator.js';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard.js';
import { DarajaCallbackDto } from './dto/daraja-callback.dto.js';
import { ConsumeEntitlementDto } from './dto/consume-entitlement.dto.js';
import { InitiatePaymentDto } from './dto/initiate-payment.dto.js';
import { PaymentsService } from './payments.service.js';

@Controller('payments')
export class PaymentsController {
  constructor(private readonly payments: PaymentsService) {}

  @UseGuards(JwtAuthGuard)
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @Post('initiate')
  @HttpCode(HttpStatus.ACCEPTED)
  initiate(@CurrentUser() user: CurrentUserPayload, @Body() dto: InitiatePaymentDto) {
    return this.payments.initiate(user.userId, dto);
  }

  @UseGuards(JwtAuthGuard)
  @Get('occurrences/:occurrenceId/active')
  active(@CurrentUser() user: CurrentUserPayload, @Param('occurrenceId') occurrenceId: string) {
    return this.payments.activeForOccurrence(user.userId, occurrenceId);
  }

  @UseGuards(JwtAuthGuard)
  @Get(':transactionId')
  get(@CurrentUser() user: CurrentUserPayload, @Param('transactionId') transactionId: string) {
    return this.payments.getForUser(user.userId, transactionId);
  }

  @UseGuards(JwtAuthGuard)
  @Post(':transactionId/refresh')
  refresh(@CurrentUser() user: CurrentUserPayload, @Param('transactionId') transactionId: string) {
    return this.payments.refresh(user.userId, transactionId);
  }

  @UseGuards(JwtAuthGuard)
  @Post(':transactionId/consume')
  @HttpCode(HttpStatus.OK)
  consume(
    @CurrentUser() user: CurrentUserPayload,
    @Param('transactionId') transactionId: string,
    @Body() dto: ConsumeEntitlementDto,
  ) {
    return this.payments.consume(user.userId, transactionId, dto);
  }

  @Public()
  @Post('daraja/callback')
  @HttpCode(HttpStatus.OK)
  callback(@Body() dto: DarajaCallbackDto) {
    return this.payments.handleCallback(dto as unknown as Record<string, unknown>);
  }

  @Public()
  @Post('callback')
  @HttpCode(HttpStatus.OK)
  callbackAlias(@Body() dto: DarajaCallbackDto) {
    return this.payments.handleCallback(dto as unknown as Record<string, unknown>);
  }
}

@Controller('daraja')
export class DarajaWebhookController {
  constructor(private readonly payments: PaymentsService) {}

  @Public()
  @Post('callback')
  @HttpCode(HttpStatus.OK)
  callback(@Body() dto: DarajaCallbackDto) {
    return this.payments.handleCallback(dto as unknown as Record<string, unknown>);
  }
}
