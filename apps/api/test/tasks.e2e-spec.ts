import { INestApplication, ValidationPipe } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Tasks API Integration & E2E Tests (POST /tasks, GET /tasks, PATCH /tasks/:id, DELETE /tasks/:id)', () => {
  let app: INestApplication<App>;
  let jwtService: JwtService;

  // In-memory tenant store for task testing
  let tasksStore: Map<string, any>;
  let usersStore: Map<string, any>;
  let dailySchedulesStore: Map<string, any>;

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
    tasksStore = new Map();
    usersStore = new Map();
    dailySchedulesStore = new Map();
    usersStore.set(userA.id, userA);
    usersStore.set(userB.id, userB);

    const mockPrisma: any = {
      $connect: vi.fn(),
      $disconnect: vi.fn(),
      $transaction: vi.fn().mockImplementation(async (callback: any) => {
        return callback(mockPrisma);
      }),
      user: {
        findUnique: vi.fn().mockImplementation(async ({ where }: any) => {
          if (where.id) return usersStore.get(where.id) || null;
          return null;
        }),
      },
      dailySchedule: {
        findUnique: vi.fn().mockImplementation(async ({ where }: any) => {
          const key = `${where.userId_dateKey?.userId}_${where.userId_dateKey?.dateKey}`;
          return dailySchedulesStore.get(key) || null;
        }),
        count: vi.fn().mockImplementation(async ({ where }: any) => {
          let count = 0;
          for (const ds of dailySchedulesStore.values()) {
            if (where.userId && ds.userId === where.userId) count++;
          }
          return count;
        }),
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const id = `ds-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`;
          const created = {
            id,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          const key = `${data.userId}_${data.dateKey}`;
          dailySchedulesStore.set(key, created);
          return created;
        }),
      },
      task: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const newTask = {
            id: `task-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
            deletedAt: null,
          };
          tasksStore.set(newTask.id, newTask);
          return newTask;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const task of tasksStore.values()) {
            if (where.userId && task.userId !== where.userId) continue;
            if (where.deletedAt === null && task.deletedAt !== null) continue;
            results.push(task);
          }
          return results;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const task of tasksStore.values()) {
            if (where.id && task.id !== where.id) continue;
            if (where.userId && task.userId !== where.userId) continue;
            if (where.deletedAt === null && task.deletedAt !== null) continue;
            return task;
          }
          return null;
        }),
        update: vi.fn().mockImplementation(async ({ where, data }: any) => {
          const task = tasksStore.get(where.id);
          if (!task) throw new Error('Task not found');
          const updated = {
            ...task,
            ...data,
            updatedAt: new Date(),
          };
          tasksStore.set(where.id, updated);
          return updated;
        }),
      },
      scheduleTemplate: {
        findMany: vi.fn().mockResolvedValue([]),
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
    it('b) returns 401 Unauthorized for unauthenticated requests on all task endpoints', async () => {
      await request(app.getHttpServer()).get('/tasks').expect(401);

      await request(app.getHttpServer())
        .post('/tasks')
        .send({
          title: 'Math Homework',
          taskType: 'TIME',
          targetDurationMinutes: 45,
        })
        .expect(401);

      await request(app.getHttpServer())
        .patch('/tasks/some-id')
        .send({ title: 'Updated', version: 1 })
        .expect(401);

      await request(app.getHttpServer()).delete('/tasks/some-id').expect(401);
    });
  });

  describe('Authenticated CRUD & Validation', () => {
    it('a) executes full normal CRUD cycle for authenticated user', async () => {
      // 1. CREATE Task
      const createRes = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Study Physics',
          description: 'Mechanics chapter 4',
          taskType: 'TIME',
          targetDurationMinutes: 60,
          allowedPackages: ['org.khanacademy.android'],
        })
        .expect(201);

      const created = createRes.body;
      expect(created.id).toBeDefined();
      expect(created.title).toBe('Study Physics');
      expect(created.userId).toBe(userA.id);
      expect(created.version).toBe(1);
      expect(created.isArchived).toBe(false);

      // 2. READ All Tasks
      const listRes = await request(app.getHttpServer())
        .get('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      expect(Array.isArray(listRes.body)).toBe(true);
      expect(listRes.body.length).toBe(1);
      expect(listRes.body[0].id).toBe(created.id);

      // 3. READ One Task
      const getRes = await request(app.getHttpServer())
        .get(`/tasks/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      expect(getRes.body.id).toBe(created.id);
      expect(getRes.body.targetDurationMinutes).toBe(60);

      // 4. UPDATE Task with valid version
      const updateRes = await request(app.getHttpServer())
        .patch(`/tasks/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Study Advanced Physics',
          targetDurationMinutes: 90,
          version: 1,
        })
        .expect(200);

      expect(updateRes.body.title).toBe('Study Advanced Physics');
      expect(updateRes.body.targetDurationMinutes).toBe(90);
      expect(updateRes.body.version).toBe(2);

      // 5. DELETE Task (Soft Delete)
      await request(app.getHttpServer())
        .delete(`/tasks/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      // Subsequent retrieval returns 404
      await request(app.getHttpServer())
        .get(`/tasks/${created.id}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(404);

      const emptyList = await request(app.getHttpServer())
        .get('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .expect(200);

      expect(emptyList.body.length).toBe(0);
    });

    it('e) validates input and rejects malformed payloads with 400 Bad Request', async () => {
      // Empty title
      await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: '',
          taskType: 'TIME',
        })
        .expect(400);

      // Invalid taskType enum
      await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Invalid Enum Test',
          taskType: 'UNSUPPORTED_TYPE',
        })
        .expect(400);

      // Non-whitelisted field
      await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Attack payload',
          taskType: 'APPLICATION',
          hackerField: 'malicious',
        })
        .expect(400);
    });
  });

  describe('Tenant Isolation & IDOR Prevention', () => {
    it('c) prevents IDOR: User B cannot view, update, or delete User A task', async () => {
      // User A creates a task
      const createRes = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'User A Private Task',
          taskType: 'MOVEMENT',
          targetStepCount: 5000,
        })
        .expect(201);

      const taskId = createRes.body.id;

      // User B attempts to read User A's task -> 404 Not Found
      await request(app.getHttpServer())
        .get(`/tasks/${taskId}`)
        .set('Authorization', `Bearer ${tokenUserB}`)
        .expect(404);

      // User B attempts to update User A's task -> 404 Not Found
      await request(app.getHttpServer())
        .patch(`/tasks/${taskId}`)
        .set('Authorization', `Bearer ${tokenUserB}`)
        .send({
          title: 'Hijacked title',
          version: 1,
        })
        .expect(404);

      // User B attempts to delete User A's task -> 404 Not Found
      await request(app.getHttpServer())
        .delete(`/tasks/${taskId}`)
        .set('Authorization', `Bearer ${tokenUserB}`)
        .expect(404);

      // User B listing does NOT include User A's task
      const userBList = await request(app.getHttpServer())
        .get('/tasks')
        .set('Authorization', `Bearer ${tokenUserB}`)
        .expect(200);

      expect(userBList.body.length).toBe(0);
    });
  });

  describe('Optimistic Concurrency Control (OCC)', () => {
    it('d) rejects updates with outdated version returning 409 Conflict', async () => {
      // User A creates a task (version 1)
      const createRes = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Concurrency Test Task',
          taskType: 'TIME',
          targetDurationMinutes: 60,
        })
        .expect(201);

      const taskId = createRes.body.id;

      // Client 1 updates task successfully with version 1 -> advances to version 2
      await request(app.getHttpServer())
        .patch(`/tasks/${taskId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Client 1 Update',
          version: 1,
        })
        .expect(200);

      // Client 2 attempts to update with stale version 1 -> 409 Conflict
      const conflictRes = await request(app.getHttpServer())
        .patch(`/tasks/${taskId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Client 2 Overwrite Attempt',
          version: 1,
        })
        .expect(409);

      expect(conflictRes.body.message).toContain('Optimistic lock failure');
    });
  });

  describe('Minimum Task Duration Validation (30 minutes)', () => {
    it('e) rejects TIME task creation with duration below 30 minutes', async () => {
      for (const duration of [1, 15, 29]) {
        const res = await request(app.getHttpServer())
          .post('/tasks')
          .set('Authorization', `Bearer ${tokenUserA}`)
          .send({
            title: `Short Task ${duration}m`,
            taskType: 'TIME',
            targetDurationMinutes: duration,
          })
          .expect(400);

        expect(res.body.message.join(' ')).toContain('30 minutes');
      }
    });

    it('f) rejects APPLICATION task creation with duration below 30 minutes', async () => {
      const res = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Short App Task',
          taskType: 'APPLICATION',
          targetDurationMinutes: 20,
          allowedPackages: ['com.test.app'],
        })
        .expect(400);

      expect(res.body.message.join(' ')).toContain('30 minutes');
    });

    it('g) accepts TIME task creation with exactly 30 minutes', async () => {
      const res = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Valid Task 30m',
          taskType: 'TIME',
          targetDurationMinutes: 30,
        })
        .expect(201);

      expect(res.body.targetDurationMinutes).toBe(30);
    });

    it('h) accepts APPLICATION task creation with exactly 30 minutes', async () => {
      const res = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Valid App Task 30m',
          taskType: 'APPLICATION',
          targetDurationMinutes: 30,
          allowedPackages: ['com.test.app'],
        })
        .expect(201);

      expect(res.body.targetDurationMinutes).toBe(30);
    });

    it('i) accepts MOVEMENT task creation without duration (exempt)', async () => {
      const res = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Movement Task',
          taskType: 'MOVEMENT',
          targetStepCount: 2000,
        })
        .expect(201);

      expect(res.body.taskType).toBe('MOVEMENT');
      expect(res.body.targetStepCount).toBe(2000);
    });

    it('j) rejects updating TIME task to duration below 30 minutes', async () => {
      // Create a valid task first
      const createRes = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Valid Task',
          taskType: 'TIME',
          targetDurationMinutes: 60,
        })
        .expect(201);

      const taskId = createRes.body.id;
      const version = createRes.body.version;

      // Try to update to invalid duration
      const res = await request(app.getHttpServer())
        .patch(`/tasks/${taskId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          targetDurationMinutes: 20,
          version,
        })
        .expect(400);

      expect(res.body.message.join(' ')).toContain('30 minutes');
    });

    it('k) accepts updating TIME task to exactly 30 minutes', async () => {
      // Create a valid task first
      const createRes = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Valid Task',
          taskType: 'TIME',
          targetDurationMinutes: 60,
        })
        .expect(201);

      const taskId = createRes.body.id;
      const version = createRes.body.version;

      // Update to exactly 30 minutes
      const res = await request(app.getHttpServer())
        .patch(`/tasks/${taskId}`)
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          targetDurationMinutes: 30,
          version,
        })
        .expect(200);

      expect(res.body.targetDurationMinutes).toBe(30);
    });

    it('l) rejects explicit null targetDurationMinutes for TIME task', async () => {
      const res = await request(app.getHttpServer())
        .post('/tasks')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          title: 'Null Duration Task',
          taskType: 'TIME',
          targetDurationMinutes: null,
        })
        .expect(400);
    });
  });
});
