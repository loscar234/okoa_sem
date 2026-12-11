import { describe, expect, it, vi } from 'vitest';
import { TaskType } from '@prisma/client';

import { PrismaService } from '../prisma/prisma.service.js';
import { TasksService } from './tasks.service.js';

function createPrisma(task: any = null) {
  return {
    task: {
      create: vi.fn().mockResolvedValue({ id: 'new-task' }),
      findFirst: vi.fn().mockResolvedValue(task),
      update: vi.fn().mockResolvedValue({ id: 'task-1' }),
    },
    scheduleTemplate: {
      findFirst: vi.fn().mockResolvedValue({ id: 'template-1' }),
    },
  } as unknown as PrismaService;
}

const createDto = (overrides: Record<string, unknown> = {}) => ({
  title: 'Task',
  taskType: TaskType.TIME,
  ...overrides,
});

describe('TasksService duration enforcement', () => {
  it.each([undefined, null, 1, 15, 29])(
    'rejects invalid TIME task duration %s on create',
    async (duration) => {
      const prisma = createPrisma();
      const service = new TasksService(prisma);

      await expect(
        service.create(
          'user-1',
          createDto({ targetDurationMinutes: duration }) as any,
        ),
      ).rejects.toThrow('Task duration');
      expect(prisma.task.create).not.toHaveBeenCalled();
    },
  );

  it.each([30, 31, 60])(
    'accepts valid TIME duration %s on create',
    async (duration) => {
      const prisma = createPrisma();
      const service = new TasksService(prisma);

      await expect(
        service.create(
          'user-1',
          createDto({ targetDurationMinutes: duration }) as any,
        ),
      ).resolves.toEqual({ id: 'new-task' });
    },
  );

  it('preserves movement-only creation without duration', async () => {
    const prisma = createPrisma();
    const service = new TasksService(prisma);

    await expect(
      service.create(
        'user-1',
        createDto({ taskType: TaskType.MOVEMENT }) as any,
      ),
    ).resolves.toEqual({ id: 'new-task' });
  });

  it('rejects movement creation when transient time enforcement is enabled without duration', async () => {
    const prisma = createPrisma();
    const service = new TasksService(prisma);

    await expect(
      service.create(
        'user-1',
        createDto({
          taskType: TaskType.MOVEMENT,
          enforceWithTime: true,
        }) as any,
      ),
    ).rejects.toThrow('Task duration');
  });

  it('persists movement time enforcement when creating a task', async () => {
    const prisma = createPrisma();
    const service = new TasksService(prisma);

    await service.create(
      'user-1',
      createDto({
        taskType: TaskType.MOVEMENT,
        enforceWithTime: true,
        targetDurationMinutes: 30,
      }) as any,
    );

    expect(prisma.task.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ enforceWithTime: true }),
      }),
    );
  });

  it('validates effective values for a title-only update', async () => {
    const prisma = createPrisma({
      id: 'task-1',
      userId: 'user-1',
      taskType: TaskType.TIME,
      targetDurationMinutes: 30,
      version: 1,
      deletedAt: null,
    });
    const service = new TasksService(prisma);

    await expect(
      service.update('user-1', 'task-1', {
        title: 'Renamed',
        version: 1,
      } as any),
    ).resolves.toEqual({ id: 'task-1' });
    expect(prisma.task.update).toHaveBeenCalled();
  });

  it('uses persisted movement time enforcement when validating a partial update', async () => {
    const prisma = createPrisma({
      id: 'task-1',
      userId: 'user-1',
      taskType: TaskType.MOVEMENT,
      enforceWithTime: true,
      targetDurationMinutes: 20,
      version: 1,
      deletedAt: null,
    });
    const service = new TasksService(prisma);

    await expect(
      service.update('user-1', 'task-1', {
        title: 'Renamed',
        version: 1,
      } as any),
    ).rejects.toThrow('Task duration');
    expect(prisma.task.update).not.toHaveBeenCalled();
  });

  it('rejects changing movement-only to TIME without a duration', async () => {
    const prisma = createPrisma({
      id: 'task-1',
      userId: 'user-1',
      taskType: TaskType.MOVEMENT,
      targetDurationMinutes: null,
      version: 1,
      deletedAt: null,
    });
    const service = new TasksService(prisma);

    await expect(
      service.update('user-1', 'task-1', {
        taskType: TaskType.TIME,
        version: 1,
      } as any),
    ).rejects.toThrow('Task duration');
    expect(prisma.task.update).not.toHaveBeenCalled();
  });

  it('rejects removal of a required duration and accepts a valid update', async () => {
    const prisma = createPrisma({
      id: 'task-1',
      userId: 'user-1',
      taskType: TaskType.TIME,
      targetDurationMinutes: 30,
      version: 1,
      deletedAt: null,
    });
    const service = new TasksService(prisma);

    await expect(
      service.update('user-1', 'task-1', {
        targetDurationMinutes: 29,
        version: 1,
      } as any),
    ).rejects.toThrow('Task duration');
    await expect(
      service.update('user-1', 'task-1', {
        targetDurationMinutes: 60,
        version: 1,
      } as any),
    ).resolves.toEqual({ id: 'task-1' });
  });
});
