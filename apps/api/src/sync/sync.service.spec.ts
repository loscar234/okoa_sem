import { describe, expect, it, vi } from 'vitest';
import 'reflect-metadata';
import { SyncAction, SyncEntityType } from './dto/mutation.dto.js';
import { SyncService } from './sync.service.js';

function mutation(payload: Record<string, unknown>) {
  return {
    localId: 'task-1',
    entityType: SyncEntityType.TASK,
    action: SyncAction.UPSERT,
    baseVersion: 0,
    payload,
  } as any;
}

function createDb(existing: any = null) {
  return {
    task: {
      findFirst: vi.fn().mockResolvedValue(existing),
      create: vi.fn().mockResolvedValue({ id: 'task-1' }),
      update: vi.fn().mockResolvedValue({ id: 'task-1' }),
    },
  } as any;
}

describe('SyncService task duration enforcement', () => {
  it('rejects a new TIME mutation without duration before persistence', async () => {
    const db = createDb();
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        mutation({ taskType: 'TIME', title: 'Missing duration' }),
        db,
      ),
    ).rejects.toThrow('Task duration');
    expect(db.task.create).not.toHaveBeenCalled();
  });

  it('rejects a new APPLICATION mutation with 29 minutes', async () => {
    const db = createDb();
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        mutation({ taskType: 'APPLICATION', targetDurationMinutes: 29 }),
        db,
      ),
    ).rejects.toThrow('Task duration');
  });

  it('accepts a new ordinary task at exactly 30 minutes', async () => {
    const db = createDb();
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        mutation({ taskType: 'TIME', targetDurationMinutes: 30 }),
        db,
      ),
    ).resolves.toBeUndefined();
    expect(db.task.create).toHaveBeenCalled();
  });

  it('preserves movement-only mutation exemption', async () => {
    const db = createDb();
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        mutation({ taskType: 'MOVEMENT' }),
        db,
      ),
    ).resolves.toBeUndefined();
  });

  it('validates effective values for an existing task update', async () => {
    const db = createDb({
      id: 'task-1',
      userId: 'user-1',
      taskType: 'MOVEMENT',
      targetDurationMinutes: null,
    });
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        mutation({ taskType: 'TIME' }),
        db,
      ),
    ).rejects.toThrow('Task duration');
    expect(db.task.update).not.toHaveBeenCalled();
  });

  it('accepts an existing valid task update without changing duration', async () => {
    const db = createDb({
      id: 'task-1',
      userId: 'user-1',
      taskType: 'TIME',
      targetDurationMinutes: 30,
    });
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        mutation({ title: 'Updated title' }),
        db,
      ),
    ).resolves.toBeUndefined();
    expect(db.task.update).toHaveBeenCalled();
  });
});
