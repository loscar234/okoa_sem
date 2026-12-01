import { INestApplication, ValidationPipe } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Schedules API Integration & E2E Tests (POST, GET, PATCH, DELETE /schedules/templates)', () => {
  let app: INestApplication<App>;
  let jwtService: JwtService;

  // In-memory tenant stores
  let schedulesStore: Map<string, any>;
  let tasksStore: Map<string, any>;
  let usersStore: Map<string, any>;

  const userA = {
    id: 'user-a-uuid',
    email: 'user.a@example.com',
    displayName: 'User A',
  };

  const userB = {
    id: 'user-b-uuid',
    email: 'user.b@example.com',
    displayName: 'User B',
  };

  let tokenUserA: string;
  let tokenUserB: string;

  beforeEach(async () => {
    schedulesStore = new Map();
    tasksStore = new Map();
    usersStore = new Map();
    usersStore.set(userA.id, userA);
    usersStore.set(userB.id, userB);

    const mockPrisma = {
      $connect: vi.fn(),
      $disconnect: vi.fn(),
      user: {
        findUnique: vi.fn().mockImplementation(async ({ where }: any) => {
          if (where.id) return usersStore.get(where.id) || null;
          return null;
        }),
      },
      task: {
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const task of tasksStore.values()) {
            if (where.id && task.id !== where.id) continue;
            if (where.userId && task.userId !== where.userId) continue;
            if (where.deletedAt === null && task.deletedAt !== null) continue;
            return task;
          }
          return null;
        }),
      },
      scheduleTemplate: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const newTemplate = {
            id: `sched-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
            ...data,
            task: data.taskId ? tasksStore.get(data.taskId) || null : null,
            createdAt: new Date(),
            updatedAt: new Date(),
            deletedAt: null,
          };
          schedulesStore.set(newTemplate.id, newTemplate);
          return newTemplate;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const item of schedulesStore.values()) {
            if (where.userId && item.userId !== where.userId) continue;
            if (where.deletedAt === null && item.deletedAt !== null) continue;
            results.push(item);
          }
          return results;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const item of schedulesStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            if (where.deletedAt === null && item.deletedAt !== null) continue;
            return item;
          }
          return null;
        }),
        update: vi.fn().mockImplementation(async ({ where, data }: any) => {
          const item = schedulesStore.get(where.id);
          if (!item) throw new Error('Schedule template not found');
          const updated = {
            ...item,
            ...data,
            task: data.taskId ? tasksStore.get(data.taskId) || null : item.task,
            updatedAt: new Date(),
          };
          schedulesStore.set(where.id, updated);
          return updated;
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
    tokenUserA = jwtService.sign({
      sub: userA.id,
      email: userA.email,
      displayName: userA.displayName,
    });
    tokenUserB = jwtService.sign({
      sub: userB.id,
      email: userB.email,
      displayName: userB.displayName,
    });
  });

  afterEach(async () => {
    await app.close();
  });

  describe('Authentication Enforcement', () => {
    it('b) returns 401 Unauthorized for unauthenticated requests on all schedule endpoints', async () => {
      await request(app.getHttpServer())
        .get('/schedules/templates')
        .expect(401);

      await request(app.getHttpServer())
        .post('/schedules/templates')
        .send({
          name: 'Weekday Study Block',
          startTime: '08:00',
          endTime: '12:00',
          daysOfWeek: [1, 2, 3, 4, 5],
        })
        .expect(401);

      await request(app.getHttpServer())
        .patch('/schedules/templates/some-id')
        .send({ name: 'Updated', version: 1 })
        .expect(401);

      await request(app.getHttpServer())
        .delete('/schedules/templates/some-id')
        .expect(401);
    });
  });

  describe('Authenticated CRUD & Validation', () => {
    it('a) executes full normal CRUD cycle for authenticated user', async () => {
      // 1. CREATE Schedule Template
      const createRes = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'School Hours Block',
          startTime: '08:30',
          endTime: '15:30',
          daysOfWeek: [1, 2, 3, 4, 5],
          recurrenceType: 'weekly',
          isActive: true,
        })
        .expect(201);

      const created = createRes.body;
      expect(created.id).toBeDefined();
      expect(created.name).toBe('School Hours Block');
      expect(created.startTime).toBe('08:30');
      expect(created.endTime).toBe('15:30');
      expect(created.daysOfWeek).toEqual([1, 2, 3, 4, 5]);
      expect(created.userId).toBe(userA.id);
      expect(created.version).toBe(1);
      expect(created.isActive).toBe(true);

      // 2. READ All Schedule Templates
      const listRes = await request(app.getHttpServer())
        .get('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      expect(Array.isArray(listRes.body)).toBe(true);
      expect(listRes.body.length).toBe(1);
      expect(listRes.body[0].id).toBe(created.id);

      // 3. READ One Schedule Template
      const getRes = await request(app.getHttpServer())
        .get(`/schedules/templates/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      expect(getRes.body.id).toBe(created.id);
      expect(getRes.body.startTime).toBe('08:30');

      // 4. UPDATE Schedule Template with valid version
      const updateRes = await request(app.getHttpServer())
        .patch(`/schedules/templates/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Extended School Hours',
          endTime: '16:00',
          version: 1,
        })
        .expect(200);

      expect(updateRes.body.name).toBe('Extended School Hours');
      expect(updateRes.body.endTime).toBe('16:00');
      expect(updateRes.body.version).toBe(2);

      // 5. DELETE Schedule Template (Soft delete)
      await request(app.getHttpServer())
        .delete(`/schedules/templates/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      // Subsequent retrieval returns 404
      await request(app.getHttpServer())
        .get(`/schedules/templates/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(404);

      const emptyList = await request(app.getHttpServer())
        .get('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      expect(emptyList.body.length).toBe(0);
    });

    it('e) validates input and rejects invalid time format, inverted time, or invalid daysOfWeek with 400 Bad Request', async () => {
      // Invalid time format (e.g. 25:00)
      await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Invalid Time Format',
          startTime: '25:00',
          endTime: '12:00',
          daysOfWeek: [1, 2, 3],
        })
        .expect(400);

      // Inverted time order (startTime >= endTime)
      await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Inverted Times',
          startTime: '17:00',
          endTime: '09:00',
          daysOfWeek: [1, 2, 3],
        })
        .expect(400);

      // Equal start and end time
      await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Zero Duration',
          startTime: '10:00',
          endTime: '10:00',
          daysOfWeek: [1, 2, 3],
        })
        .expect(400);

      // Invalid daysOfWeek (day out of 1-7 range)
      await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Invalid Day Number',
          startTime: '09:00',
          endTime: '17:00',
          daysOfWeek: [0, 8],
        })
        .expect(400);

      // Duplicate days in daysOfWeek
      await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Duplicate Days',
          startTime: '09:00',
          endTime: '17:00',
          daysOfWeek: [1, 1, 2],
        })
        .expect(400);

      // Empty daysOfWeek array
      await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Empty Days Array',
          startTime: '09:00',
          endTime: '17:00',
          daysOfWeek: [],
        })
        .expect(400);
    });
  });

  describe('Tenant Isolation & IDOR Prevention', () => {
    it('c) prevents IDOR: User B cannot access User A schedule, nor link User A task to User B schedule', async () => {
      // User A creates a schedule template
      const createRes = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'User A Routine',
          startTime: '07:00',
          endTime: '08:00',
          daysOfWeek: [1, 2],
        })
        .expect(201);

      const templateId = createRes.body.id;

      // User B attempts to read User A's template -> 404
      await request(app.getHttpServer())
        .get(`/schedules/templates/${templateId}`)
        .set('Authorization', `Bearer ${tokenUserB}`)
        .expect(404);

      // User B attempts to update User A's template -> 404
      await request(app.getHttpServer())
        .patch(`/schedules/templates/${templateId}`)
        .set('Authorization', `Bearer ${tokenUserB}`)
        .send({
          name: 'Tampered Name',
          version: 1,
        })
        .expect(404);

      // User B attempts to delete User A's template -> 404
      await request(app.getHttpServer())
        .delete(`/schedules/templates/${templateId}`)
        .set('Authorization', `Bearer ${tokenUserB}`)
        .expect(404);

      // User A creates a private task in tasksStore
      const privateTaskA = {
        id: 'a1b2c3d4-e5f6-4a1b-8c2d-3e4f5a6b7c8d',
        userId: userA.id,
        title: 'User A Secret Task',
        deletedAt: null,
      };
      tasksStore.set(privateTaskA.id, privateTaskA);

      // User B attempts to attach User A's private task to a new schedule template -> 404 Not Found
      await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserB}`)
        .send({
          name: 'User B Attempting To Link Task A',
          taskId: privateTaskA.id,
          startTime: '10:00',
          endTime: '11:00',
          daysOfWeek: [1],
        })
        .expect(404);
    });
  });

  describe('Optimistic Concurrency Control (OCC)', () => {
    it('d) rejects updates with outdated version returning 409 Conflict', async () => {
      // Create template with initial version 1
      const createRes = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Concurrency Template',
          startTime: '09:00',
          endTime: '11:00',
          daysOfWeek: [2, 4],
        })
        .expect(201);

      const templateId = createRes.body.id;

      // First client updates to version 2
      await request(app.getHttpServer())
        .patch(`/schedules/templates/${templateId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Client 1 Edit',
          version: 1,
        })
        .expect(200);

      // Second client attempts to overwrite using old version 1 -> 409 Conflict
      const conflictRes = await request(app.getHttpServer())
        .patch(`/schedules/templates/${templateId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Client 2 Stale Overwrite',
          version: 1,
        })
        .expect(409);

      expect(conflictRes.body.message).toContain('Optimistic lock failure');
    });
  });

  describe('Minimum Schedule Duration Validation (30 minutes)', () => {
    it('e) rejects schedule creation with duration below 30 minutes', async () => {
      const res = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Short Schedule',
          startTime: '09:00',
          endTime: '09:20',
          daysOfWeek: [1],
        })
        .expect(400);

      expect(res.body.message.join(' ')).toContain('30 minutes');
    });

    it('f) rejects schedule creation with 29 minutes duration', async () => {
      const res = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: '29 min Schedule',
          startTime: '09:00',
          endTime: '09:29',
          daysOfWeek: [1],
        })
        .expect(400);

      expect(res.body.message.join(' ')).toContain('30 minutes');
    });

    it('g) accepts schedule creation with exactly 30 minutes', async () => {
      const res = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: '30 min Schedule',
          startTime: '09:00',
          endTime: '09:30',
          daysOfWeek: [1],
        })
        .expect(201);

      expect(res.body.startTime).toBe('09:00');
      expect(res.body.endTime).toBe('09:30');
    });

    it('h) accepts schedule creation with 60 minutes duration', async () => {
      const res = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: '60 min Schedule',
          startTime: '09:00',
          endTime: '10:00',
          daysOfWeek: [1],
        })
        .expect(201);

      expect(res.body.startTime).toBe('09:00');
      expect(res.body.endTime).toBe('10:00');
    });

    it('i) rejects schedule update to duration below 30 minutes', async () => {
      // Create valid schedule first
      const createRes = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Valid Schedule',
          startTime: '09:00',
          endTime: '10:00',
          daysOfWeek: [1],
        })
        .expect(201);

      const templateId = createRes.body.id;
      const version = createRes.body.version;

      // Update to invalid duration
      const res = await request(app.getHttpServer())
        .patch(`/schedules/templates/${templateId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          endTime: '09:20',
          version,
        })
        .expect(400);

      expect(res.body.message).toContain('30 minutes');
    });

    it('j) accepts schedule update to exactly 30 minutes', async () => {
      // Create valid schedule first
      const createRes = await request(app.getHttpServer())
        .post('/schedules/templates')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          name: 'Valid Schedule',
          startTime: '09:00',
          endTime: '10:00',
          daysOfWeek: [1],
        })
        .expect(201);

      const templateId = createRes.body.id;
      const version = createRes.body.version;

      // Update to exactly 30 minutes
      const res = await request(app.getHttpServer())
        .patch(`/schedules/templates/${templateId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          endTime: '09:30',
          version,
        })
        .expect(200);

      expect(res.body.endTime).toBe('09:30');
    });
  });
});
