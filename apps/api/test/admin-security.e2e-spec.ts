import { HttpStatus, INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { AccountStatus, PrismaClient, UserRole } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import cookieParser from 'cookie-parser';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { ADMIN_ACCESS_COOKIE, ADMIN_CSRF_COOKIE, ADMIN_CSRF_HEADER } from '../src/admin/auth/admin-auth.constants.js';
import { AppModule } from '../src/app.module.js';

describe('Admin Security & RBAC Integration Tests (Phase 1 & Phase 11)', () => {
  let app: INestApplication;
  let prisma: PrismaClient;

  const adminEmail = `admin-${Date.now()}@okoasem.test`;
  const studentEmail = `student-${Date.now()}@okoasem.test`;
  const strongAdminPassword = 'AdminSecret@2026Safe!';
  const studentPassword = 'StudentSecret@2026Safe!';

  let adminUserId: string;
  let studentUserId: string;

  beforeAll(async () => {
    prisma = new PrismaClient();
    await prisma.$connect();

    const adminHash = await bcrypt.hash(strongAdminPassword, 10);
    const studentHash = await bcrypt.hash(studentPassword, 10);

    const adminUser = await prisma.user.create({
      data: {
        email: adminEmail,
        displayName: 'Test Administrator',
        passwordHash: adminHash,
        role: UserRole.ADMIN,
        status: AccountStatus.ACTIVE,
      },
    });
    adminUserId = adminUser.id;

    const studentUser = await prisma.user.create({
      data: {
        email: studentEmail,
        displayName: 'Test Student',
        passwordHash: studentHash,
        role: UserRole.STUDENT,
        status: AccountStatus.ACTIVE,
      },
    });
    studentUserId = studentUser.id;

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
  });

  afterAll(async () => {
    try {
      await prisma.adminSession.deleteMany({ where: { adminUserId } });
      await prisma.adminAuditLog.deleteMany({
        where: { actorEmail: { in: [adminEmail, studentEmail] } },
      });
      await prisma.user.deleteMany({
        where: { id: { in: [adminUserId, studentUserId] } },
      });
      await prisma.$disconnect();
    } catch {
      // Ignore teardown errors
    }
    if (app) {
      await app.close();
    }
  });

  it('1. Rejects unauthenticated access to /admin/auth/me with 401 Unauthorized', async () => {
    const res = await request(app.getHttpServer()).get('/admin/auth/me');
    expect(res.status).toBe(HttpStatus.UNAUTHORIZED);
  });

  it('2. Rejects student login via /admin/auth/login with 401 Unauthorized', async () => {
    const res = await request(app.getHttpServer())
      .post('/admin/auth/login')
      .send({ email: studentEmail, password: studentPassword });

    expect(res.status).toBe(HttpStatus.UNAUTHORIZED);
    expect(res.body.accessToken).toBeUndefined();

    // Verify audit log recorded attempt
    const audit = await prisma.adminAuditLog.findFirst({
      where: { actorEmail: studentEmail, action: 'ADMIN_LOGIN_FAILED' },
    });
    expect(audit).toBeDefined();
    expect(audit?.outcome).toBe('DENIED');
  });

  it('3. Successfully logs in valid administrator and sets HttpOnly + CSRF cookies', async () => {
    const res = await request(app.getHttpServer())
      .post('/admin/auth/login')
      .send({ email: adminEmail, password: strongAdminPassword });

    expect(res.status).toBe(HttpStatus.OK);
    expect(res.body.admin).toBeDefined();
    expect(res.body.admin.role).toBe('ADMIN');
    expect(res.body.admin.email).toBe(adminEmail);
    expect(res.body.csrfToken).toBeDefined();
    expect(res.body.accessToken).toBeUndefined(); // Zero token in response body!

    const cookies = res.headers['set-cookie'];
    expect(cookies).toBeDefined();
    const cookieStr = Array.isArray(cookies) ? cookies.join(';') : String(cookies);
    expect(cookieStr).toContain(ADMIN_ACCESS_COOKIE);
    expect(cookieStr).toContain(ADMIN_CSRF_COOKIE);
    expect(cookieStr).toContain('HttpOnly');
  });

  it('4. Rejects state-mutating request without matching CSRF token header with 403 Forbidden', async () => {
    // Perform login first to obtain cookies
    const loginRes = await request(app.getHttpServer())
      .post('/admin/auth/login')
      .send({ email: adminEmail, password: strongAdminPassword });

    const cookies = loginRes.headers['set-cookie'];

    // Send POST /admin/auth/logout with cookies but without X-CSRF-Token header
    const logoutWithoutCsrf = await request(app.getHttpServer())
      .post('/admin/auth/logout')
      .set('Cookie', cookies);

    expect(logoutWithoutCsrf.status).toBe(HttpStatus.FORBIDDEN);
  });

  it('5. Allows authenticated requests with valid cookies and matching CSRF header', async () => {
    const loginRes = await request(app.getHttpServer())
      .post('/admin/auth/login')
      .send({ email: adminEmail, password: strongAdminPassword });

    const cookies = loginRes.headers['set-cookie'];
    const csrfToken = loginRes.body.csrfToken;

    // GET /admin/auth/me is a safe method (no CSRF header required, cookie required)
    const meRes = await request(app.getHttpServer())
      .get('/admin/auth/me')
      .set('Cookie', cookies);

    expect(meRes.status).toBe(HttpStatus.OK);
    expect(meRes.body.admin.email).toBe(adminEmail);
    expect(meRes.body.admin.role).toBe('ADMIN');

    // POST /admin/auth/logout with CSRF header succeeds
    const logoutRes = await request(app.getHttpServer())
      .post('/admin/auth/logout')
      .set('Cookie', cookies)
      .set(ADMIN_CSRF_HEADER, csrfToken);

    expect(logoutRes.status).toBe(HttpStatus.OK);
    expect(logoutRes.body.success).toBe(true);

    // After logout, session is revoked; repeating GET /admin/auth/me returns 401
    const postLogoutMe = await request(app.getHttpServer())
      .get('/admin/auth/me')
      .set('Cookie', cookies);

    expect(postLogoutMe.status).toBe(HttpStatus.UNAUTHORIZED);
  });

  it('6. Enforces failed login lockout after 5 consecutive failed attempts', async () => {
    const lockTestEmail = `lock-${Date.now()}@okoasem.test`;
    const lockHash = await bcrypt.hash('InitialSecret@2026!', 10);
    const lockUser = await prisma.user.create({
      data: {
        email: lockTestEmail,
        displayName: 'Lockout Target',
        passwordHash: lockHash,
        role: UserRole.ADMIN,
        status: AccountStatus.ACTIVE,
      },
    });

    try {
      for (let i = 0; i < 4; i += 1) {
        const failRes = await request(app.getHttpServer())
          .post('/admin/auth/login')
          .send({ email: lockTestEmail, password: 'WrongPassword123!' });
        expect(failRes.status).toBe(HttpStatus.UNAUTHORIZED);
      }

      // 5th failed attempt triggers lockout
      const fifthRes = await request(app.getHttpServer())
        .post('/admin/auth/login')
        .send({ email: lockTestEmail, password: 'WrongPassword123!' });
      expect(fifthRes.status).toBe(HttpStatus.TOO_MANY_REQUESTS);

      // Subsequent attempt even with correct password is locked out
      const lockedRes = await request(app.getHttpServer())
        .post('/admin/auth/login')
        .send({ email: lockTestEmail, password: 'InitialSecret@2026!' });
      expect(lockedRes.status).toBe(HttpStatus.TOO_MANY_REQUESTS);
    } finally {
      await prisma.adminAuditLog.deleteMany({ where: { actorEmail: lockTestEmail } });
      await prisma.user.delete({ where: { id: lockUser.id } });
    }
  });
});
