import { HttpStatus, INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import {
  AccountStatus,
  PrismaClient,
  RestrictionEventType,
  RestrictionOutcome,
  UserRole,
} from '@prisma/client';
import * as bcrypt from 'bcrypt';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { AuthService } from '../src/auth/auth.service.js';
import { SyncAction, SyncEntityType } from '../src/sync/dto/mutation.dto.js';

describe('Sync Reliability & Telemetry E2E Tests', () => {
  let app: INestApplication;
  let prisma: PrismaClient;
  let authService: AuthService;

  const testUserEmail = `synctest-${Date.now()}@okoasem.test`;
  const rawPassword = 'SyncPassword@2026Safe!';
  let userId: string;
  let accessToken: string;

  beforeAll(async () => {
    prisma = new PrismaClient();
    await prisma.$connect();

    const passwordHash = await bcrypt.hash(rawPassword, 10);
    const user = await prisma.user.create({
      data: {
        email: testUserEmail,
        displayName: 'Sync Test User',
        passwordHash,
        role: UserRole.STUDENT,
        status: AccountStatus.ACTIVE,
      },
    });
    userId = user.id;

    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();

    authService = app.get(AuthService);
    const loginRes = await authService.login({
      email: testUserEmail,
      password: rawPassword,
    });
    accessToken = loginRes.accessToken;
  });

  afterAll(async () => {
    try {
      await prisma.syncBatchLog.deleteMany({ where: { userId } });
      await prisma.syncProcessedMutation.deleteMany({ where: { userId } });
      await prisma.restrictionEvent.deleteMany({ where: { userId } });
      await prisma.scheduleOccurrence.deleteMany({ where: { userId } });
      await prisma.scheduleTemplate.deleteMany({ where: { userId } });
      await prisma.task.deleteMany({ where: { userId } });
      await prisma.refreshToken.deleteMany({ where: { userId } });
      await prisma.user.delete({ where: { id: userId } });
      await prisma.$disconnect();
    } catch {
      // Ignore cleanup error
    }
    if (app) {
      await app.close();
    }
  });

  it('1. Persists task, schedule template, occurrence with actual timestamps, and restriction event', async () => {
    const taskId = `task-${Date.now()}`;
    const templateId = `tpl-${Date.now()}`;
    const occurrenceId = `occ-${Date.now()}`;
    const restrictionId = `rst-${Date.now()}`;
    const batchId = `batch-${Date.now()}`;

    const actualStart = new Date(Date.now() - 30 * 60 * 1000).toISOString();
    const actualEnd = new Date().toISOString();

    const payload = {
      batchId,
      pendingQueueCount: 3,
      mutations: [
        {
          localId: taskId,
          mutationId: `mut-task-${Date.now()}`,
          entityType: SyncEntityType.TASK,
          action: SyncAction.UPSERT,
          baseVersion: 0,
          payload: {
            title: 'Study Mathematics',
            taskType: 'TIME',
            targetDurationMinutes: 45,
          },
        },
        {
          localId: templateId,
          mutationId: `mut-tpl-${Date.now()}`,
          entityType: SyncEntityType.SCHEDULE_TEMPLATE,
          action: SyncAction.UPSERT,
          baseVersion: 0,
          payload: {
            name: 'Math Routine',
            startTime: '09:00',
            endTime: '09:45',
            daysOfWeek: [1, 2, 3, 4, 5],
          },
        },
        {
          localId: occurrenceId,
          mutationId: `mut-occ-${Date.now()}`,
          entityType: SyncEntityType.SCHEDULE_OCCURRENCE,
          action: SyncAction.UPSERT,
          baseVersion: 0,
          payload: {
            templateId,
            scheduledDate: '2026-11-12',
            status: 'COMPLETED',
            actualStartTime: actualStart,
            actualEndTime: actualEnd,
          },
        },
        {
          localId: restrictionId,
          mutationId: `mut-rst-${Date.now()}`,
          entityType: SyncEntityType.RESTRICTION_EVENT,
          action: SyncAction.UPSERT,
          baseVersion: 0,
          occurredAt: actualStart,
          payload: {
            taskId,
            occurrenceId,
            eventType: RestrictionEventType.TASK_BLOCK,
            outcome: RestrictionOutcome.ACTIVATED,
            reason: 'Task session active',
            restrictedCount: 3,
            localDayKey: '2026-11-12',
          },
        },
      ],
    };

    const res = await request(app.getHttpServer())
      .post('/sync')
      .set('Authorization', `Bearer ${accessToken}`)
      .send(payload);

    expect(res.status).toBe(HttpStatus.OK);
    expect(res.body.batchId).toBe(batchId);
    expect(res.body.applied).toContain(taskId);
    expect(res.body.applied).toContain(templateId);
    expect(res.body.applied).toContain(occurrenceId);
    expect(res.body.applied).toContain(restrictionId);
    expect(res.body.rejected).toHaveLength(0);

    // Verify occurrence has actualStartTime & actualEndTime stored
    const storedOcc = await prisma.scheduleOccurrence.findUnique({
      where: { id: occurrenceId },
    });
    expect(storedOcc).toBeDefined();
    expect(storedOcc?.actualStartTime).toBeDefined();
    expect(storedOcc?.actualEndTime).toBeDefined();

    // Verify restriction event stored accurately
    const storedRst = await prisma.restrictionEvent.findUnique({
      where: { id: restrictionId },
    });
    expect(storedRst).toBeDefined();
    expect(storedRst?.eventType).toBe(RestrictionEventType.TASK_BLOCK);
    expect(storedRst?.outcome).toBe(RestrictionOutcome.ACTIVATED);
    expect(storedRst?.restrictedCount).toBe(3);

    // Verify SyncBatchLog and User telemetry
    const batchLog = await prisma.syncBatchLog.findUnique({
      where: { batchId },
    });
    expect(batchLog).toBeDefined();
    expect(batchLog?.outcome).toBe('SUCCESS');
    expect(batchLog?.acceptedCount).toBe(4);

    const user = await prisma.user.findUnique({ where: { id: userId } });
    expect(user?.lastSyncStatus).toBe('SUCCESS');
    expect(user?.lastReportedPendingCount).toBe(3);
  });

  it('2. Enforces idempotency via mutationId: retrying the same batch produces duplicates without error', async () => {
    const taskId = `task-dedupe-${Date.now()}`;
    const mutationId = `mut-dedupe-${Date.now()}`;

    const syncBody = {
      batchId: `batch-dedupe-${Date.now()}`,
      mutations: [
        {
          localId: taskId,
          mutationId,
          entityType: SyncEntityType.TASK,
          action: SyncAction.UPSERT,
          baseVersion: 0,
          payload: { title: 'First Attempt', targetDurationMinutes: 30 },
        },
      ],
    };

    const firstRes = await request(app.getHttpServer())
      .post('/sync')
      .set('Authorization', `Bearer ${accessToken}`)
      .send(syncBody);

    expect(firstRes.status).toBe(HttpStatus.OK);
    expect(firstRes.body.applied).toContain(taskId);

    // Second call with same mutationId
    const retryRes = await request(app.getHttpServer())
      .post('/sync')
      .set('Authorization', `Bearer ${accessToken}`)
      .send(syncBody);

    expect(retryRes.status).toBe(HttpStatus.OK);
    expect(retryRes.body.duplicates).toContain(taskId);
    expect(retryRes.body.applied).not.toContain(taskId);
  });
});
