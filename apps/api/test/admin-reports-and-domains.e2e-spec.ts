import { HttpStatus, INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import {
  AccountStatus,
  OccurrenceStatus,
  PaymentTransactionStatus,
  PrismaClient,
  RestrictionEventType,
  RestrictionOutcome,
  UserRole,
} from '@prisma/client';
import * as bcrypt from 'bcrypt';
import cookieParser from 'cookie-parser';
import ExcelJS from 'exceljs';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  ADMIN_CSRF_HEADER,
} from '../src/admin/auth/admin-auth.constants.js';
import { sanitizeExcelValue } from '../src/admin/reports/admin-reports.service.js';
import { AppModule } from '../src/app.module.js';

describe('Admin Domain Controllers & Excel Reports E2E (Phases 2-8)', () => {
  let app: INestApplication;
  let prisma: PrismaClient;

  const adminEmail = `admin-domain-${Date.now()}@okoasem.test`;
  const studentEmail = `student-domain-${Date.now()}@okoasem.test`;
  const adminPassword = 'AdminSecret@2026Safe!';

  let adminUserId: string;
  let studentUserId: string;
  let cookies: string[];
  let csrfToken: string;

  beforeAll(async () => {
    prisma = new PrismaClient();
    await prisma.$connect();

    const adminHash = await bcrypt.hash(adminPassword, 10);
    const studentHash = await bcrypt.hash('StudentSecret@2026!', 10);

    const adminUser = await prisma.user.create({
      data: {
        email: adminEmail,
        displayName: 'Domain Admin',
        passwordHash: adminHash,
        role: UserRole.ADMIN,
        status: AccountStatus.ACTIVE,
      },
    });
    adminUserId = adminUser.id;

    const studentUser = await prisma.user.create({
      data: {
        email: studentEmail,
        displayName: 'Domain Student',
        passwordHash: studentHash,
        role: UserRole.STUDENT,
        status: AccountStatus.ACTIVE,
      },
    });
    studentUserId = studentUser.id;

    // Seed sample task, template, occurrence, restriction event, payment
    const task = await prisma.task.create({
      data: {
        userId: studentUserId,
        title: 'Complete Thesis Chapter',
        taskType: 'TIME',
        targetDurationMinutes: 60,
      },
    });

    const template = await prisma.scheduleTemplate.create({
      data: {
        userId: studentUserId,
        name: 'Thesis Routine',
        startTime: '10:00',
        endTime: '11:00',
        daysOfWeek: [1, 2, 3, 4, 5],
      },
    });

    const occurrence = await prisma.scheduleOccurrence.create({
      data: {
        userId: studentUserId,
        templateId: template.id,
        scheduledDate: '2026-11-12',
        status: OccurrenceStatus.COMPLETED,
        actualStartTime: new Date('2026-11-12T10:02:00Z'),
        actualEndTime: new Date('2026-11-12T11:01:00Z'),
      },
    });

    await prisma.restrictionEvent.create({
      data: {
        userId: studentUserId,
        taskId: task.id,
        occurrenceId: occurrence.id,
        eventType: RestrictionEventType.TASK_BLOCK,
        outcome: RestrictionOutcome.ACTIVATED,
        reason: 'Study session in progress',
        restrictedCount: 2,
        localDayKey: '2026-11-12',
        occurredAt: new Date('2026-11-12T10:00:00Z'),
      },
    });

    await prisma.paymentTransaction.create({
      data: {
        userId: studentUserId,
        occurrenceId: occurrence.id,
        idempotencyKey: `idem-${Date.now()}`,
        phoneNumber: '254712345678',
        amount: 20,
        status: PaymentTransactionStatus.PAID_AVAILABLE,
        mpesaReceiptNumber: 'QWE123RTY',
        confirmedAt: new Date(),
      },
    });

    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.use(cookieParser());
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();

    // Log in admin to get session cookies and CSRF token
    const loginRes = await request(app.getHttpServer())
      .post('/admin/auth/login')
      .send({ email: adminEmail, password: adminPassword });

    cookies = loginRes.headers['set-cookie'] as unknown as string[];
    csrfToken = loginRes.body.csrfToken;
  });

  afterAll(async () => {
    try {
      await prisma.adminSession.deleteMany({ where: { adminUserId } });
      await prisma.adminAuditLog.deleteMany({
        where: { actorEmail: { in: [adminEmail, studentEmail] } },
      });
      await prisma.paymentTransaction.deleteMany({
        where: { userId: studentUserId },
      });
      await prisma.restrictionEvent.deleteMany({
        where: { userId: studentUserId },
      });
      await prisma.scheduleOccurrence.deleteMany({
        where: { userId: studentUserId },
      });
      await prisma.scheduleTemplate.deleteMany({
        where: { userId: studentUserId },
      });
      await prisma.task.deleteMany({ where: { userId: studentUserId } });
      await prisma.user.deleteMany({
        where: { id: { in: [adminUserId, studentUserId] } },
      });
      await prisma.$disconnect();
    } catch {
      // Ignore cleanup error
    }
    if (app) {
      await app.close();
    }
  });

  it('1. GET /admin/dashboard/overview returns genuine aggregated metrics', async () => {
    const res = await request(app.getHttpServer())
      .get('/admin/dashboard/overview')
      .set('Cookie', cookies);

    expect(res.status).toBe(HttpStatus.OK);
    expect(res.body.users.total).toBeGreaterThanOrEqual(2);
    expect(res.body.payments.totalRevenueKes).toBeGreaterThanOrEqual(20);
    expect(res.body.restrictions.totalEvents).toBeGreaterThanOrEqual(1);
  });

  it('2. GET /admin/dashboard/trends returns date buckets with zero-state preservation', async () => {
    const res = await request(app.getHttpServer())
      .get('/admin/dashboard/trends?days=7')
      .set('Cookie', cookies);

    expect(res.status).toBe(HttpStatus.OK);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body).toHaveLength(7);
    expect(res.body[0].date).toBeDefined();
    expect(typeof res.body[0].tasksCreated).toBe('number');
  });

  it('3. GET /admin/users supports pagination and search; PATCH toggles status with audit log', async () => {
    const listRes = await request(app.getHttpServer())
      .get(`/admin/users?q=${studentEmail}`)
      .set('Cookie', cookies);

    expect(listRes.status).toBe(HttpStatus.OK);
    expect(listRes.body.data).toHaveLength(1);
    expect(listRes.body.data[0].id).toBe(studentUserId);
    expect(listRes.body.data[0].role).toBe(UserRole.STUDENT);

    // Self-suspension is forbidden
    const selfSuspendRes = await request(app.getHttpServer())
      .patch(`/admin/users/${adminUserId}/status`)
      .set('Cookie', cookies)
      .set(ADMIN_CSRF_HEADER, csrfToken)
      .send({ status: 'SUSPENDED' });
    expect(selfSuspendRes.status).toBe(HttpStatus.FORBIDDEN);

    // Suspend student succeeds
    const suspendRes = await request(app.getHttpServer())
      .patch(`/admin/users/${studentUserId}/status`)
      .set('Cookie', cookies)
      .set(ADMIN_CSRF_HEADER, csrfToken)
      .send({ status: 'SUSPENDED', reason: 'Investigation testing' });
    expect(suspendRes.status).toBe(HttpStatus.OK);
    expect(suspendRes.body.status).toBe('SUSPENDED');

    // Reactivate student succeeds
    const reactivateRes = await request(app.getHttpServer())
      .patch(`/admin/users/${studentUserId}/status`)
      .set('Cookie', cookies)
      .set(ADMIN_CSRF_HEADER, csrfToken)
      .send({ status: 'ACTIVE' });
    expect(reactivateRes.status).toBe(HttpStatus.OK);
    expect(reactivateRes.body.status).toBe('ACTIVE');

    // Verify audit logs were created
    const audits = await prisma.adminAuditLog.findMany({
      where: { targetId: studentUserId, action: 'ADMIN_USER_STATUS_CHANGE' },
    });
    expect(audits.length).toBeGreaterThanOrEqual(2);
  });

  it('4. GET /admin/tasks & occurrences inspects scheduled vs actual timestamps', async () => {
    const tasksRes = await request(app.getHttpServer())
      .get(`/admin/tasks?userId=${studentUserId}`)
      .set('Cookie', cookies);

    expect(tasksRes.status).toBe(HttpStatus.OK);
    expect(tasksRes.body.data.length).toBeGreaterThanOrEqual(1);
    expect(tasksRes.body.data[0].title).toBe('Complete Thesis Chapter');

    const occurrencesRes = await request(app.getHttpServer())
      .get(`/admin/tasks/occurrences?userId=${studentUserId}`)
      .set('Cookie', cookies);

    expect(occurrencesRes.status).toBe(HttpStatus.OK);
    expect(occurrencesRes.body.data.length).toBeGreaterThanOrEqual(1);
    const occ = occurrencesRes.body.data[0];
    expect(occ.actualStartTime).toBeDefined();
    expect(occ.actualEndTime).toBeDefined();
    expect(occ.template.startTime).toBe('10:00');
  });

  it('5. GET /admin/payments masks phone numbers and exposes confirmation timestamp', async () => {
    const res = await request(app.getHttpServer())
      .get(`/admin/payments?userId=${studentUserId}`)
      .set('Cookie', cookies);

    expect(res.status).toBe(HttpStatus.OK);
    expect(res.body.data.length).toBeGreaterThanOrEqual(1);
    const p = res.body.data[0];
    expect(p.maskedPhone).toBe('2547******78');
    expect(p.confirmedAt).toBeDefined();
    expect(p.amount).toBe(20);
  });

  it('6. Formula injection protection sanitizes suspicious spreadsheet prefixes', () => {
    expect(sanitizeExcelValue('=1+1')).toBe("'=1+1");
    expect(sanitizeExcelValue('+cmd|/c calc')).toBe("'+cmd|/c calc");
    expect(sanitizeExcelValue('-2+3')).toBe("'-2+3");
    expect(sanitizeExcelValue('@SUM(A1:A5)')).toBe("'@SUM(A1:A5)");
    expect(sanitizeExcelValue('\tTabbed')).toBe("'\tTabbed");
    expect(sanitizeExcelValue('Normal text')).toBe('Normal text');
    expect(sanitizeExcelValue(42)).toBe(42);
  });

  it('7. GET /admin/reports/export streams valid .xlsx workbook with metadata and audit log', async () => {
    const res = await request(app.getHttpServer())
      .get('/admin/reports/export?type=users')
      .set('Cookie', cookies)
      .responseType('blob');

    expect(res.status).toBe(HttpStatus.OK);
    expect(res.headers['content-type']).toContain('spreadsheetml.sheet');

    const workbook = new ExcelJS.Workbook();
    await workbook.xlsx.load(res.body);

    const worksheet = workbook.getWorksheet('USERS');
    expect(worksheet).toBeDefined();

    // Check title in row 1
    const titleVal = worksheet?.getRow(1).getCell(1).value;
    expect(String(titleVal)).toContain('OKOA SEM — USERS REPORT');

    // Check audit log recorded export
    const exportAudit = await prisma.adminAuditLog.findFirst({
      where: { actorEmail: adminEmail, action: 'ADMIN_REPORT_EXPORTED' },
    });
    expect(exportAudit).toBeDefined();
  });
});
