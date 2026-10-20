import { INestApplication, ValidationPipe } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Account Lifecycle & Session Revocation E2E Tests', () => {
  let app: INestApplication<App>;
  let jwtService: JwtService;
  let mockPrisma: any;

  let usersStore: Map<string, any>;
  let refreshTokensStore: Map<string, any>;
  let tasksStore: Map<string, any>;

  beforeEach(async () => {
    usersStore = new Map();
    refreshTokensStore = new Map();
    tasksStore = new Map();

    mockPrisma = {
      $connect: vi.fn(),
      $disconnect: vi.fn(),
      $transaction: vi.fn().mockImplementation(async (cb: any) => {
        return cb(mockPrisma);
      }),
      user: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const user = {
            id: `usr-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          usersStore.set(user.id, user);
          usersStore.set(user.email, user);
          return user;
        }),
        findUnique: vi.fn().mockImplementation(async ({ where }: any) => {
          if (where.id) return usersStore.get(where.id) || null;
          if (where.email) return usersStore.get(where.email) || null;
          return null;
        }),
        delete: vi.fn().mockImplementation(async ({ where }: any) => {
          const user = usersStore.get(where.id);
          if (user) {
            usersStore.delete(user.id);
            usersStore.delete(user.email);
          }
          return user;
        }),
      },
      refreshToken: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const token = {
            id: `rt-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
            ...data,
            revokedAt: null,
            createdAt: new Date(),
          };
          refreshTokensStore.set(token.id, token);
          refreshTokensStore.set(token.tokenHash, token);
          return token;
        }),
        findUnique: vi.fn().mockImplementation(async ({ where }: any) => {
          const token =
            refreshTokensStore.get(where.tokenHash) ||
            refreshTokensStore.get(where.id);
          if (token) {
            const user = usersStore.get(token.userId);
            return { ...token, user };
          }
          return null;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const token of refreshTokensStore.values()) {
            if (token.id === where.id && token.userId === where.userId) {
              return token;
            }
          }
          return null;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const list: any[] = [];
          for (const token of refreshTokensStore.values()) {
            if (token.userId === where.userId && token.revokedAt === null) {
              list.push(token);
            }
          }
          return list;
        }),
        update: vi.fn().mockImplementation(async ({ where, data }: any) => {
          for (const token of refreshTokensStore.values()) {
            if (token.id === where.id) {
              Object.assign(token, data);
              return token;
            }
          }
          return null;
        }),
        updateMany: vi.fn().mockImplementation(async ({ where, data }: any) => {
          let count = 0;
          for (const token of refreshTokensStore.values()) {
            if (token.userId === where.userId && token.revokedAt === null) {
              Object.assign(token, data);
              count++;
            }
          }
          return { count };
        }),
        deleteMany: vi.fn().mockImplementation(async ({ where }: any) => {
          let count = 0;
          for (const [key, token] of refreshTokensStore.entries()) {
            if (token.userId === where.userId) {
              refreshTokensStore.delete(key);
              count++;
            }
          }
          return { count };
        }),
      },
      task: {
        deleteMany: vi.fn().mockImplementation(async ({ where }: any) => {
          let count = 0;
          for (const [key, task] of tasksStore.entries()) {
            if (task.userId === where.userId) {
              tasksStore.delete(key);
              count++;
            }
          }
          return { count };
        }),
      },
      scheduleTemplate: {
        deleteMany: vi.fn().mockResolvedValue({ count: 0 }),
      },
      scheduleOccurrence: {
        deleteMany: vi.fn().mockResolvedValue({ count: 0 }),
      },
      completionRecord: {
        deleteMany: vi.fn().mockResolvedValue({ count: 0 }),
      },
      overrideRecord: {
        deleteMany: vi.fn().mockResolvedValue({ count: 0 }),
      },
      auditLog: {
        deleteMany: vi.fn().mockResolvedValue({ count: 0 }),
      },
    };

    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(PrismaService)
      .useValue(mockPrisma)
      .compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();

    jwtService = moduleFixture.get<JwtService>(JwtService);
  });

  afterEach(async () => {
    await app.close();
  });

  it('1. GET /auth/sessions lists active sessions for the authenticated user', async () => {
    const registerRes = await request(app.getHttpServer())
      .post('/auth/register')
      .send({
        email: 'device.owner@university.edu',
        password: 'Password123!',
        displayName: 'Device Owner',
      })
      .expect(201);

    const token = registerRes.body.accessToken;

    const sessionsRes = await request(app.getHttpServer())
      .get('/auth/sessions')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);

    expect(Array.isArray(sessionsRes.body)).toBe(true);
    expect(sessionsRes.body.length).toBeGreaterThanOrEqual(1);
    expect(sessionsRes.body[0]).toHaveProperty('id');
    expect(sessionsRes.body[0]).toHaveProperty('createdAt');
    expect(sessionsRes.body[0]).toHaveProperty('expiresAt');
  });

  it('2. DELETE /auth/sessions/:id revokes a specific device session', async () => {
    const registerRes = await request(app.getHttpServer())
      .post('/auth/register')
      .send({
        email: 'device.revoke@university.edu',
        password: 'Password123!',
        displayName: 'Device Revoke',
      })
      .expect(201);

    const token = registerRes.body.accessToken;
    const rawRefreshToken = registerRes.body.refreshToken;

    const sessionsRes = await request(app.getHttpServer())
      .get('/auth/sessions')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);

    const sessionId = sessionsRes.body[0].id;

    // Revoke the session
    const revokeRes = await request(app.getHttpServer())
      .delete(`/auth/sessions/${sessionId}`)
      .set('Authorization', `Bearer ${token}`)
      .expect(200);

    expect(revokeRes.body.success).toBe(true);

    // Refreshing with the revoked session token must now be rejected
    await request(app.getHttpServer())
      .post('/auth/refresh')
      .send({ refreshToken: rawRefreshToken })
      .expect(401);
  });

  it('3. DELETE /auth/sessions/:id prevents IDOR (cannot revoke another user session)', async () => {
    // User A
    const resA = await request(app.getHttpServer())
      .post('/auth/register')
      .send({
        email: 'user.a@university.edu',
        password: 'Password123!',
        displayName: 'User A',
      })
      .expect(201);

    // User B
    const resB = await request(app.getHttpServer())
      .post('/auth/register')
      .send({
        email: 'user.b@university.edu',
        password: 'Password123!',
        displayName: 'User B',
      })
      .expect(201);

    const sessionsA = await request(app.getHttpServer())
      .get('/auth/sessions')
      .set('Authorization', `Bearer ${resA.body.accessToken}`)
      .expect(200);

    const sessionAId = sessionsA.body[0].id;

    // User B attempts to revoke User A's session
    await request(app.getHttpServer())
      .delete(`/auth/sessions/${sessionAId}`)
      .set('Authorization', `Bearer ${resB.body.accessToken}`)
      .expect(404);
  });

  it('4. DELETE /users/me deletes the account, cascades cloud data, and invalidates tokens', async () => {
    const registerRes = await request(app.getHttpServer())
      .post('/auth/register')
      .send({
        email: 'delete.me@university.edu',
        password: 'Password123!',
        displayName: 'Delete Target',
      })
      .expect(201);

    const token = registerRes.body.accessToken;
    const userId = registerRes.body.user.id;

    // Delete the account
    const deleteRes = await request(app.getHttpServer())
      .delete('/users/me')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);

    expect(deleteRes.body.success).toBe(true);
    expect(deleteRes.body.message).toContain('permanently deleted');

    // Verify user no longer exists in store
    expect(usersStore.get(userId)).toBeUndefined();

    // Verify subsequent requests with the old JWT are immediately rejected
    await request(app.getHttpServer())
      .get('/auth/me')
      .set('Authorization', `Bearer ${token}`)
      .expect(401);

    // Verify login is no longer possible
    await request(app.getHttpServer())
      .post('/auth/login')
      .send({
        email: 'delete.me@university.edu',
        password: 'Password123!',
      })
      .expect(401);
  });
});
