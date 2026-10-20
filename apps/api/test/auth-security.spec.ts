import { INestApplication, ValidationPipe } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Authentication & Security Integration Tests', () => {
  let app: INestApplication<App>;
  let jwtService: JwtService;
  let mockPrisma: any;

  // In-memory test store
  let usersStore: Map<string, any>;
  let refreshTokensStore: Map<string, any>;

  beforeEach(async () => {
    usersStore = new Map();
    refreshTokensStore = new Map();

    mockPrisma = {
      $connect: vi.fn(),
      $disconnect: vi.fn(),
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
      },
      refreshToken: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const token = {
            id: `rt-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
            ...data,
            revokedAt: null,
            createdAt: new Date(),
          };
          refreshTokensStore.set(token.tokenHash, token);
          return token;
        }),
        findUnique: vi.fn().mockImplementation(async ({ where }: any) => {
          const token = refreshTokensStore.get(where.tokenHash);
          if (token) {
            const user = usersStore.get(token.userId);
            return { ...token, user };
          }
          return null;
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

  describe('a) Unauthenticated Requests to Protected Endpoints', () => {
    it('returns 401 Unauthorized when accessing /auth/me without Bearer token', async () => {
      const res = await request(app.getHttpServer()).get('/auth/me');
      expect(res.status).toBe(401);
      expect(res.body.message).toMatch(/unauthorized|credentials/i);
    });

    it('returns 401 Unauthorized when calling /auth/logout without Bearer token', async () => {
      const res = await request(app.getHttpServer()).post('/auth/logout');
      expect(res.status).toBe(401);
    });
  });

  describe('b) Secure Password Hashing & Registration Validation', () => {
    it('registers user, hashes password with bcrypt (cost factor >= 12), and excludes hash from response', async () => {
      const res = await request(app.getHttpServer())
        .post('/auth/register')
        .send({
          email: 'student.new@university.edu',
          password: 'SecurePassword123!',
          displayName: 'New Student',
        });

      expect(res.status).toBe(201);
      expect(res.body.accessToken).toBeDefined();
      expect(res.body.refreshToken).toBeDefined();
      expect(res.body.user.email).toBe('student.new@university.edu');
      expect(res.body.user.passwordHash).toBeUndefined();

      // Check stored password in database
      const storedUser = usersStore.get('student.new@university.edu');
      expect(storedUser).toBeDefined();
      expect(storedUser.passwordHash).toMatch(/^\$2[ab]\$12\$/);
      expect(storedUser.passwordHash).not.toBe('SecurePassword123!');
    });

    it('rejects weak password with 400 Bad Request', async () => {
      const res = await request(app.getHttpServer())
        .post('/auth/register')
        .send({
          email: 'weak@university.edu',
          password: 'short',
          displayName: 'Weak Password User',
        });

      expect(res.status).toBe(400);
      expect(res.body.message).toEqual(
        expect.arrayContaining([
          expect.stringContaining(
            'password must be at least 8 characters long',
          ),
        ]),
      );
    });

    it('rejects invalid email address with 400 Bad Request', async () => {
      const res = await request(app.getHttpServer())
        .post('/auth/register')
        .send({
          email: 'not-an-email',
          password: 'ValidPassword123!',
          displayName: 'Invalid Email User',
        });

      expect(res.status).toBe(400);
      expect(res.body.message).toEqual(
        expect.arrayContaining([
          expect.stringContaining('email must be a valid email address'),
        ]),
      );
    });
  });

  describe('c) Token Verification, Expiry, and Tamper Resistance', () => {
    let validToken: string;
    let userId: string;

    beforeEach(async () => {
      const res = await request(app.getHttpServer())
        .post('/auth/register')
        .send({
          email: 'token.test@university.edu',
          password: 'Password123!',
          displayName: 'Token Test',
        });
      validToken = res.body.accessToken;
      userId = res.body.user.id;
    });

    it('grants access to protected /auth/me when valid Bearer token is provided', async () => {
      const res = await request(app.getHttpServer())
        .get('/auth/me')
        .set('Authorization', `Bearer ${validToken}`);

      expect(res.status).toBe(200);
      expect(res.body.id).toBe(userId);
      expect(res.body.email).toBe('token.test@university.edu');
      expect(res.body.displayName).toBe('Token Test');
    });

    it('rejects tampered token signature with 401 Unauthorized', async () => {
      const tamperedToken = `${validToken.slice(0, -6)}tamper`;

      const res = await request(app.getHttpServer())
        .get('/auth/me')
        .set('Authorization', `Bearer ${tamperedToken}`);

      expect(res.status).toBe(401);
    });

    it('rejects expired token with 401 Unauthorized', async () => {
      // Create token expired in the past
      const expiredToken = await jwtService.signAsync(
        { sub: userId, email: 'token.test@university.edu' },
        { expiresIn: '-1s' },
      );

      const res = await request(app.getHttpServer())
        .get('/auth/me')
        .set('Authorization', `Bearer ${expiredToken}`);

      expect(res.status).toBe(401);
    });
  });

  describe('d) Tenant Isolation & IDOR Defense', () => {
    it('strictly derives authenticated user identity from verified JWT (@CurrentUser) preventing tenant impersonation', async () => {
      // Register User A
      const resA = await request(app.getHttpServer())
        .post('/auth/register')
        .send({
          email: 'usera@university.edu',
          password: 'Password123!',
          displayName: 'User A',
        });
      const tokenA = resA.body.accessToken;
      const userAId = resA.body.user.id;

      // Register User B
      const resB = await request(app.getHttpServer())
        .post('/auth/register')
        .send({
          email: 'userb@university.edu',
          password: 'Password123!',
          displayName: 'User B',
        });
      const tokenB = resB.body.accessToken;
      const userBId = resB.body.user.id;

      expect(userAId).not.toBe(userBId);

      // User A requests profile: receives User A's data
      const meA = await request(app.getHttpServer())
        .get('/auth/me')
        .set('Authorization', `Bearer ${tokenA}`);

      expect(meA.status).toBe(200);
      expect(meA.body.id).toBe(userAId);
      expect(meA.body.email).toBe('usera@university.edu');

      // User B requests profile: receives User B's data
      const meB = await request(app.getHttpServer())
        .get('/auth/me')
        .set('Authorization', `Bearer ${tokenB}`);

      expect(meB.status).toBe(200);
      expect(meB.body.id).toBe(userBId);
      expect(meB.body.email).toBe('userb@university.edu');

      // User A cannot impersonate User B by passing spoofed parameters
      const spoofAttempt = await request(app.getHttpServer())
        .get('/auth/me?userId=' + userBId)
        .set('Authorization', `Bearer ${tokenA}`);

      // The identity returned is STILL strictly User A
      expect(spoofAttempt.status).toBe(200);
      expect(spoofAttempt.body.id).toBe(userAId);
      expect(spoofAttempt.body.id).not.toBe(userBId);
    });
  });

  describe('e) Rate Limiter Defense on Authentication Endpoints', () => {
    it('throttles excessive login requests exceeding rate limits with 429 Too Many Requests', async () => {
      // Endpoint is configured with @Throttle({ default: { limit: 5, ttl: 60000 } })
      const makeRequest = () =>
        request(app.getHttpServer()).post('/auth/login').send({
          email: 'nonexistent@university.edu',
          password: 'WrongPassword123!',
        });

      // Send 5 allowed requests
      for (let i = 0; i < 5; i++) {
        const res = await makeRequest();
        // Since user doesn't exist, it returns 401 Unauthorized (not 429)
        expect(res.status).toBe(401);
      }

      // The 6th request must trigger the rate limiter
      const throttledRes = await makeRequest();
      expect(throttledRes.status).toBe(429);
      expect(throttledRes.body.message).toMatch(/throttled|too many requests/i);
    });
  });
});
