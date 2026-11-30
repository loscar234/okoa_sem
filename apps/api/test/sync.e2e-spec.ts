import { INestApplication, ValidationPipe } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Sync API Integration & E2E Tests (POST /sync)', () => {
  let app: INestApplication<App>;
  let jwtService: JwtService;

  // In-memory tenant stores
  let tasksStore: Map<string, any>;
  let scheduleTemplatesStore: Map<string, any>;
  let scheduleOccurrencesStore: Map<string, any>;
  let completionRecordsStore: Map<string, any>;
  let overrideRecordsStore: Map<string, any>;
  let auditLogsStore: Map<string, any>;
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
    tasksStore = new Map();
    scheduleTemplatesStore = new Map();
    scheduleOccurrencesStore = new Map();
    completionRecordsStore = new Map();
    overrideRecordsStore = new Map();
    auditLogsStore = new Map();
    usersStore = new Map();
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
      task: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const item = {
            id: data.id,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
            deletedAt: null,
          };
          tasksStore.set(item.id, item);
          return item;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const item of tasksStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            return item;
          }
          return null;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const item of tasksStore.values()) {
            if (where.userId && item.userId !== where.userId) continue;
            if (where.OR) {
              const matchesOr = where.OR.some((cond: any) => {
                if (cond.updatedAt?.gt)
                  return item.updatedAt > cond.updatedAt.gt;
                if (cond.deletedAt?.gt)
                  return item.deletedAt && item.deletedAt > cond.deletedAt.gt;
                return false;
              });
              if (!matchesOr) continue;
            } else if (where.deletedAt === null && item.deletedAt !== null) {
              continue;
            }
            results.push(item);
          }
          return results;
        }),
        update: vi.fn().mockImplementation(async ({ where, data }: any) => {
          const item = tasksStore.get(where.id);
          if (!item) throw new Error('Task not found');
          const version = data.version?.increment
            ? item.version + 1
            : (data.version ?? item.version);
          const updated = {
            ...item,
            ...data,
            version,
            updatedAt: new Date(),
          };
          tasksStore.set(where.id, updated);
          return updated;
        }),
        updateMany: vi.fn().mockImplementation(async ({ where, data }: any) => {
          let count = 0;
          for (const item of tasksStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            const version = data.version?.increment
              ? item.version + 1
              : (data.version ?? item.version);
            tasksStore.set(item.id, {
              ...item,
              ...data,
              version,
              updatedAt: new Date(),
            });
            count++;
          }
          return { count };
        }),
      },
      scheduleTemplate: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const item = {
            id: data.id,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
            deletedAt: null,
          };
          scheduleTemplatesStore.set(item.id, item);
          return item;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const item of scheduleTemplatesStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            return item;
          }
          return null;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const item of scheduleTemplatesStore.values()) {
            if (where.userId && item.userId !== where.userId) continue;
            if (where.OR) {
              const matchesOr = where.OR.some((cond: any) => {
                if (cond.updatedAt?.gt)
                  return item.updatedAt > cond.updatedAt.gt;
                if (cond.deletedAt?.gt)
                  return item.deletedAt && item.deletedAt > cond.deletedAt.gt;
                return false;
              });
              if (!matchesOr) continue;
            } else if (where.deletedAt === null && item.deletedAt !== null) {
              continue;
            }
            results.push(item);
          }
          return results;
        }),
        update: vi.fn().mockImplementation(async ({ where, data }: any) => {
          const item = scheduleTemplatesStore.get(where.id);
          if (!item) throw new Error('Schedule template not found');
          const version = data.version?.increment
            ? item.version + 1
            : (data.version ?? item.version);
          const updated = {
            ...item,
            ...data,
            version,
            updatedAt: new Date(),
          };
          scheduleTemplatesStore.set(where.id, updated);
          return updated;
        }),
        updateMany: vi.fn().mockImplementation(async ({ where, data }: any) => {
          let count = 0;
          for (const item of scheduleTemplatesStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            const version = data.version?.increment
              ? item.version + 1
              : (data.version ?? item.version);
            scheduleTemplatesStore.set(item.id, {
              ...item,
              ...data,
              version,
              updatedAt: new Date(),
            });
            count++;
          }
          return { count };
        }),
      },
      scheduleOccurrence: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const item = {
            id: data.id,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          scheduleOccurrencesStore.set(item.id, item);
          return item;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const item of scheduleOccurrencesStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            return item;
          }
          return null;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const item of scheduleOccurrencesStore.values()) {
            if (where.userId && item.userId !== where.userId) continue;
            if (where.updatedAt?.gt && item.updatedAt <= where.updatedAt.gt)
              continue;
            results.push(item);
          }
          return results;
        }),
        update: vi.fn().mockImplementation(async ({ where, data }: any) => {
          const item = scheduleOccurrencesStore.get(where.id);
          const version = data.version?.increment
            ? item.version + 1
            : (data.version ?? item.version);
          const updated = { ...item, ...data, version, updatedAt: new Date() };
          scheduleOccurrencesStore.set(where.id, updated);
          return updated;
        }),
        updateMany: vi.fn().mockImplementation(async ({ where, data }: any) => {
          let count = 0;
          for (const item of scheduleOccurrencesStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            const version = data.version?.increment
              ? item.version + 1
              : (data.version ?? item.version);
            scheduleOccurrencesStore.set(item.id, {
              ...item,
              ...data,
              version,
              updatedAt: new Date(),
            });
            count++;
          }
          return { count };
        }),
      },
      completionRecord: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const item = {
            id: data.id,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          completionRecordsStore.set(item.id, item);
          return item;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const item of completionRecordsStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            return item;
          }
          return null;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const item of completionRecordsStore.values()) {
            if (where.userId && item.userId !== where.userId) continue;
            if (where.updatedAt?.gt && item.updatedAt <= where.updatedAt.gt)
              continue;
            results.push(item);
          }
          return results;
        }),
      },
      overrideRecord: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const item = {
            id: data.id,
            ...data,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          overrideRecordsStore.set(item.id, item);
          return item;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const item of overrideRecordsStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            return item;
          }
          return null;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const item of overrideRecordsStore.values()) {
            if (where.userId && item.userId !== where.userId) continue;
            if (where.updatedAt?.gt && item.updatedAt <= where.updatedAt.gt)
              continue;
            results.push(item);
          }
          return results;
        }),
      },
      auditLog: {
        create: vi.fn().mockImplementation(async ({ data }: any) => {
          const item = {
            id: data.id,
            ...data,
            createdAt: new Date(),
          };
          auditLogsStore.set(item.id, item);
          return item;
        }),
        findFirst: vi.fn().mockImplementation(async ({ where }: any) => {
          for (const item of auditLogsStore.values()) {
            if (where.id && item.id !== where.id) continue;
            if (where.userId && item.userId !== where.userId) continue;
            return item;
          }
          return null;
        }),
        findMany: vi.fn().mockImplementation(async ({ where }: any) => {
          const results: any[] = [];
          for (const item of auditLogsStore.values()) {
            if (where.userId && item.userId !== where.userId) continue;
            if (where.createdAt?.gt && item.createdAt <= where.createdAt.gt)
              continue;
            results.push(item);
          }
          return results;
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
    it('returns 401 Unauthorized when POST /sync is called without Bearer token', async () => {
      await request(app.getHttpServer())
        .post('/sync')
        .send({
          mutations: [],
        })
        .expect(401);
    });

    it('rejects offline override mutations without creating an active override', async () => {
      const overrideMutation = {
        localId: 'override-should-not-be-authoritative',
        mutationId: 'mutation-override-1',
        entityType: 'OVERRIDE',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          occurrenceId: 'occ-1',
          expiresAt: new Date(Date.now() + 15 * 60 * 1000).toISOString(),
          localDayKey: new Date().toISOString().slice(0, 10),
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [overrideMutation] })
        .expect(200);

      expect(response.body.applied).not.toContain(overrideMutation.localId);
      expect(response.body.rejected[0].reason).toContain(
        'not accepted through synchronization',
      );
      expect(overrideRecordsStore.size).toBe(0);
    });
  });

  describe('a) Idempotency Verification', () => {
    it('retrying the exact same append-only mutations does not duplicate records', async () => {
      const completionMutation = {
        localId: '11111111-1111-4111-8111-111111111111',
        entityType: 'COMPLETION',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          occurrenceId: 'occ-1',
          taskId: 'task-1',
          completedAt: new Date().toISOString(),
          proofDetails: { steps: 5000 },
        },
      };

      const auditMutation = {
        localId: '22222222-2222-4222-8222-222222222222',
        entityType: 'AUDIT',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          eventCategory: 'override_requested',
          outcome: 'accepted',
          metadata: { durationMinutes: 30 },
        },
      };

      // First sync request
      const firstRes = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          mutations: [completionMutation, auditMutation],
        })
        .expect(200);

      expect(firstRes.body.applied).toContain(completionMutation.localId);
      expect(firstRes.body.applied).toContain(auditMutation.localId);
      expect(firstRes.body.conflicts).toHaveLength(0);
      expect(completionRecordsStore.size).toBe(1);
      expect(auditLogsStore.size).toBe(1);

      // Second sync request (network retry with identical payloads)
      const retryRes = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          mutations: [completionMutation, auditMutation],
        })
        .expect(200);

      // Should still be accepted idempotently without duplicate insertions
      expect(retryRes.body.applied).toContain(completionMutation.localId);
      expect(retryRes.body.applied).toContain(auditMutation.localId);
      expect(retryRes.body.conflicts).toHaveLength(0);
      expect(completionRecordsStore.size).toBe(1);
      expect(auditLogsStore.size).toBe(1);
    });
  });

  describe('b) Conflict Resolution', () => {
    it('detects outdated baseVersion, rejects mutation, returns conflict, and preserves server state', async () => {
      // Seed a task at version 3 in server database
      const existingTask = {
        id: '33333333-3333-4333-8333-333333333333',
        userId: userA.id,
        title: 'Original Server Task',
        taskType: 'TIME',
        version: 3,
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
      };
      tasksStore.set(existingTask.id, existingTask);

      // Client attempts to overwrite based on stale version 1
      const staleMutation = {
        localId: existingTask.id,
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 1, // Stale! Server is at version 3
        payload: {
          title: 'Stale Client Overwrite Attempt',
        },
      };

      const syncRes = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          mutations: [staleMutation],
        })
        .expect(200);

      expect(syncRes.body.applied).not.toContain(existingTask.id);
      expect(syncRes.body.conflicts).toHaveLength(1);

      const conflict = syncRes.body.conflicts[0];
      expect(conflict.localId).toBe(existingTask.id);
      expect(conflict.entityType).toBe('TASK');
      expect(conflict.baseVersion).toBe(1);
      expect(conflict.serverVersion).toBe(3);
      expect(conflict.serverState.title).toBe('Original Server Task');

      // Database state was NOT modified
      const currentTask = tasksStore.get(existingTask.id);
      expect(currentTask.title).toBe('Original Server Task');
      expect(currentTask.version).toBe(3);
    });
  });

  describe('c) Delta Downloads', () => {
    it('returns only records modified after lastSyncTimestamp cursor', async () => {
      const pastTime = new Date(Date.now() - 3600000); // 1 hour ago
      const recentTime = new Date(); // now

      // Task 1: created in the past
      const oldTask = {
        id: '44444444-4444-4444-8444-444444444444',
        userId: userA.id,
        title: 'Old Task',
        taskType: 'TIME',
        version: 1,
        createdAt: pastTime,
        updatedAt: pastTime,
        deletedAt: null,
      };

      // Task 2: updated recently
      const newTask = {
        id: '55555555-5555-4555-8555-555555555555',
        userId: userA.id,
        title: 'New Recent Task',
        taskType: 'MOVEMENT',
        version: 1,
        createdAt: recentTime,
        updatedAt: recentTime,
        deletedAt: null,
      };

      tasksStore.set(oldTask.id, oldTask);
      tasksStore.set(newTask.id, newTask);

      // Sync with cursor set to 30 minutes ago
      const cursor = new Date(Date.now() - 1800000).toISOString();

      const syncRes = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          lastSyncTimestamp: cursor,
          mutations: [],
        })
        .expect(200);

      expect(syncRes.body.deltas.tasks).toHaveLength(1);
      expect(syncRes.body.deltas.tasks[0].id).toBe(newTask.id);
      expect(syncRes.body.serverTimestamp).toBeDefined();
    });
  });

  describe('d) Tenant Isolation', () => {
    it('ensures User A mutations and downloads are strictly isolated from User B', async () => {
      // User B has a private task
      const userBTask = {
        id: '66666666-6666-4666-8666-666666666666',
        userId: userB.id,
        title: 'User B Confidential Task',
        taskType: 'APPLICATION',
        version: 1,
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
      };
      tasksStore.set(userBTask.id, userBTask);

      // User A syncs without mutations -> deltas must NOT include User B task
      const userASync = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          mutations: [],
        })
        .expect(200);

      expect(userASync.body.deltas.tasks).toHaveLength(0);

      // User A attempts to mutate User B's task localId
      await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({
          mutations: [
            {
              localId: userBTask.id,
              entityType: 'TASK',
              action: 'DELETE',
              baseVersion: 1,
              payload: {},
            },
          ],
        })
        .expect(200);

      // User B's task remains untouched and not deleted
      const checkTaskB = tasksStore.get(userBTask.id);
      expect(checkTaskB.userId).toBe(userB.id);
      expect(checkTaskB.deletedAt).toBeNull();

      // User B syncs with tokenUserB and receives User B task
      const userBSync = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserB}`)
        .send({
          mutations: [],
        })
        .expect(200);

      expect(userBSync.body.deltas.tasks).toHaveLength(1);
      expect(userBSync.body.deltas.tasks[0].id).toBe(userBTask.id);
    });
  });

  describe('e) Minimum Duration Validation in Sync', () => {
    it('rejects new TIME task mutation with duration below 30 minutes', async () => {
      const invalidTaskMutation = {
        localId: 'sync-task-1',
        mutationId: 'mut-sync-1',
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          title: 'Invalid Sync Task',
          taskType: 'TIME',
          targetDurationMinutes: 20,
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [invalidTaskMutation] })
        .expect(200);

      expect(response.body.applied).not.toContain(invalidTaskMutation.localId);
      expect(response.body.rejected).toHaveLength(1);
      expect(response.body.rejected[0].reason).toContain('30 minutes');
      expect(tasksStore.has(invalidTaskMutation.localId)).toBe(false);
    });

    it('rejects new APPLICATION task mutation with duration below 30 minutes', async () => {
      const invalidTaskMutation = {
        localId: 'sync-task-2',
        mutationId: 'mut-sync-2',
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          title: 'Invalid App Sync Task',
          taskType: 'APPLICATION',
          targetDurationMinutes: 15,
          allowedPackages: ['com.test.app'],
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [invalidTaskMutation] })
        .expect(200);

      expect(response.body.applied).not.toContain(invalidTaskMutation.localId);
      expect(response.body.rejected).toHaveLength(1);
      expect(response.body.rejected[0].reason).toContain('30 minutes');
    });

    it('accepts new TIME task mutation with exactly 30 minutes', async () => {
      const validTaskMutation = {
        localId: 'sync-task-3',
        mutationId: 'mut-sync-3',
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          title: 'Valid Sync Task',
          taskType: 'TIME',
          targetDurationMinutes: 30,
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [validTaskMutation] })
        .expect(200);

      expect(response.body.applied).toContain(validTaskMutation.localId);
      expect(tasksStore.has(validTaskMutation.localId)).toBe(true);
      expect(tasksStore.get(validTaskMutation.localId).targetDurationMinutes).toBe(30);
    });

    it('accepts new MOVEMENT task mutation without duration (exempt)', async () => {
      const validTaskMutation = {
        localId: 'sync-task-4',
        mutationId: 'mut-sync-4',
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          title: 'Movement Sync Task',
          taskType: 'MOVEMENT',
          targetStepCount: 2000,
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [validTaskMutation] })
        .expect(200);

      expect(response.body.applied).toContain(validTaskMutation.localId);
      expect(tasksStore.has(validTaskMutation.localId)).toBe(true);
      expect(tasksStore.get(validTaskMutation.localId).taskType).toBe('MOVEMENT');
    });

    it('rejects existing TIME task update mutation to duration below 30 minutes', async () => {
      // Seed existing valid task
      const existingTask = {
        id: 'sync-task-existing',
        userId: userA.id,
        title: 'Existing Task',
        taskType: 'TIME',
        targetDurationMinutes: 60,
        version: 2,
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
      };
      tasksStore.set(existingTask.id, existingTask);

      const updateMutation = {
        localId: existingTask.id,
        mutationId: 'mut-sync-update',
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 2,
        payload: {
          targetDurationMinutes: 20, // Invalid!
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [updateMutation] })
        .expect(200);

      expect(response.body.applied).not.toContain(updateMutation.localId);
      expect(response.body.rejected).toHaveLength(1);
      expect(response.body.rejected[0].reason).toContain('30 minutes');

      // Original task should be unchanged
      const currentTask = tasksStore.get(existingTask.id);
      expect(currentTask.targetDurationMinutes).toBe(60);
    });

    it('accepts existing TIME task update mutation to exactly 30 minutes', async () => {
      // Seed existing valid task
      const existingTask = {
        id: 'sync-task-existing-2',
        userId: userA.id,
        title: 'Existing Task 2',
        taskType: 'TIME',
        targetDurationMinutes: 60,
        version: 2,
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
      };
      tasksStore.set(existingTask.id, existingTask);

      const updateMutation = {
        localId: existingTask.id,
        mutationId: 'mut-sync-update-2',
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 2,
        payload: {
          targetDurationMinutes: 30, // Valid!
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [updateMutation] })
        .expect(200);

      expect(response.body.applied).toContain(updateMutation.localId);
      const currentTask = tasksStore.get(existingTask.id);
      expect(currentTask.targetDurationMinutes).toBe(30);
    });

    it('rejects new schedule template mutation with duration below 30 minutes', async () => {
      const invalidScheduleMutation = {
        localId: 'sync-sched-1',
        mutationId: 'mut-sync-sched-1',
        entityType: 'SCHEDULE_TEMPLATE',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          name: 'Short Sync Schedule',
          startTime: '09:00',
          endTime: '09:20',
          daysOfWeek: [1],
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [invalidScheduleMutation] })
        .expect(200);

      expect(response.body.applied).not.toContain(invalidScheduleMutation.localId);
      expect(response.body.rejected).toHaveLength(1);
      expect(response.body.rejected[0].reason).toContain('30 minutes');
    });

    it('accepts new schedule template mutation with exactly 30 minutes', async () => {
      const validScheduleMutation = {
        localId: 'sync-sched-2',
        mutationId: 'mut-sync-sched-2',
        entityType: 'SCHEDULE_TEMPLATE',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          name: 'Valid Sync Schedule',
          startTime: '09:00',
          endTime: '09:30',
          daysOfWeek: [1],
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [validScheduleMutation] })
        .expect(200);

      expect(response.body.applied).toContain(validScheduleMutation.localId);
      expect(scheduleTemplatesStore.has(validScheduleMutation.localId)).toBe(true);
    });

    it('rejects existing schedule template update mutation to duration below 30 minutes', async () => {
      // Seed existing valid schedule
      const existingSchedule = {
        id: 'sync-sched-existing',
        userId: userA.id,
        name: 'Existing Schedule',
        startTime: '09:00',
        endTime: '10:00',
        daysOfWeek: [1],
        version: 2,
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
      };
      scheduleTemplatesStore.set(existingSchedule.id, existingSchedule);

      const updateMutation = {
        localId: existingSchedule.id,
        mutationId: 'mut-sync-sched-update',
        entityType: 'SCHEDULE_TEMPLATE',
        action: 'UPSERT',
        baseVersion: 2,
        payload: {
          endTime: '09:20', // Invalid!
        },
      };

      const response = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [updateMutation] })
        .expect(200);

      expect(response.body.applied).not.toContain(updateMutation.localId);
      expect(response.body.rejected).toHaveLength(1);
      expect(response.body.rejected[0].reason).toContain('30 minutes');

      // Original schedule should be unchanged
      const currentSchedule = scheduleTemplatesStore.get(existingSchedule.id);
      expect(currentSchedule.endTime).toBe('10:00');
    });

    it('permanently rejects invalid mutations without retry', async () => {
      const invalidTaskMutation = {
        localId: 'sync-permanent-reject',
        mutationId: 'mut-permanent-1',
        entityType: 'TASK',
        action: 'UPSERT',
        baseVersion: 0,
        payload: {
          title: 'Permanent Reject Task',
          taskType: 'TIME',
          targetDurationMinutes: 10,
        },
      };

      // First sync attempt
      const firstRes = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [invalidTaskMutation] })
        .expect(200);

      expect(firstRes.body.rejected).toHaveLength(1);
      expect(firstRes.body.rejected[0].localId).toBe(invalidTaskMutation.localId);

      // Second sync attempt with same mutation should still be rejected (permanent)
      const secondRes = await request(app.getHttpServer())
        .post('/sync')
        .set('Authorization', `Bearer ${tokenUserA}`)
        .send({ mutations: [invalidTaskMutation] })
        .expect(200);

      expect(secondRes.body.rejected).toHaveLength(1);
      expect(secondRes.body.rejected[0].localId).toBe(invalidTaskMutation.localId);
    });
  });
});
