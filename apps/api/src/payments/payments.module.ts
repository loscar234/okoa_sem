import { Module } from '@nestjs/common';
import { PaymentsController } from './payments.controller.js';
import { DarajaClient } from './daraja.client.js';
import { PaymentsService } from './payments.service.js';

@Module({
  controllers: [PaymentsController],
  providers: [PaymentsService, DarajaClient],
  exports: [PaymentsService],
})
export class PaymentsModule {}
