import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import {
  CurrentUser,
  type CurrentUserPayload,
} from '../auth/decorators/current-user.decorator.js';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard.js';
import { CreateScheduleTemplateDto } from './dto/create-schedule-template.dto.js';
import { UpdateScheduleTemplateDto } from './dto/update-schedule-template.dto.js';
import { ScheduleTemplatesService } from './schedule-templates.service.js';

@UseGuards(JwtAuthGuard)
@Controller('schedules/templates')
export class ScheduleTemplatesController {
  constructor(
    private readonly scheduleTemplatesService: ScheduleTemplatesService,
  ) {}

  @Post()
  @HttpCode(HttpStatus.CREATED)
  async create(
    @CurrentUser() user: CurrentUserPayload,
    @Body() dto: CreateScheduleTemplateDto,
  ) {
    return this.scheduleTemplatesService.create(user.userId, dto);
  }

  @Get()
  async findAll(@CurrentUser() user: CurrentUserPayload) {
    return this.scheduleTemplatesService.findAll(user.userId);
  }

  @Get(':id')
  async findOne(
    @CurrentUser() user: CurrentUserPayload,
    @Param('id') id: string,
  ) {
    return this.scheduleTemplatesService.findOne(user.userId, id);
  }

  @Patch(':id')
  async update(
    @CurrentUser() user: CurrentUserPayload,
    @Param('id') id: string,
    @Body() dto: UpdateScheduleTemplateDto,
  ) {
    return this.scheduleTemplatesService.update(user.userId, id, dto);
  }

  @Delete(':id')
  @HttpCode(HttpStatus.OK)
  async remove(
    @CurrentUser() user: CurrentUserPayload,
    @Param('id') id: string,
  ) {
    return this.scheduleTemplatesService.remove(user.userId, id);
  }
}
