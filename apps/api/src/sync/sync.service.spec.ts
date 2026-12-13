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

function scheduleMutation(
  payload: Record<string, unknown>,
  overrides: Record<string, unknown> = {},
) {
  return {
    localId: 'tpl-1',
    entityType: SyncEntityType.SCHEDULE_TEMPLATE,
    action: SyncAction.UPSERT,
    baseVersion: 0,
    payload,
    ...overrides,
  } as any;
}

function createScheduleDb(existing: any = null) {
  return {
    scheduleTemplate: {
      findFirst: vi.fn().mockResolvedValue(existing),
      create: vi.fn().mockResolvedValue({ id: 'tpl-1' }),
      update: vi.fn().mockResolvedValue({ id: 'tpl-1' }),
    },
  } as any;
}

describe('SyncService schedule template timezone integrity (Batch 2B semantics)', () => {
  it('persists the IANA timezone from the payload when creating a template', async () => {
    const db = createScheduleDb(null);
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        scheduleMutation({
          name: 'Evening Study',
          startTime: '18:00',
          endTime: '20:00',
          daysOfWeek: [1, 2, 3],
          timezone: 'Africa/Nairobi',
        }),
        db,
      ),
    ).resolves.toBeUndefined();

    expect(db.scheduleTemplate.create).toHaveBeenCalledTimes(1);
    const created = db.scheduleTemplate.create.mock.calls[0][0];
    expect(created.data.timezone).toBe('Africa/Nairobi');
  });

  it('persists null timezone when the creation payload has no timezone (legacy device)', async () => {
    const db = createScheduleDb(null);
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        scheduleMutation({
          name: 'Legacy Schedule',
          startTime: '09:00',
          endTime: '10:00',
          daysOfWeek: [1],
        }),
        db,
      ),
    ).resolves.toBeUndefined();

    const created = db.scheduleTemplate.create.mock.calls[0][0];
    expect(created.data.timezone).toBeNull();
  });

  it('rejects an invalid IANA timezone at creation instead of storing garbage', async () => {
    const db = createScheduleDb(null);
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        scheduleMutation({
          name: 'Bad Tz',
          startTime: '09:00',
          endTime: '10:00',
          daysOfWeek: [1],
          timezone: 'Not/AZone',
        }),
        db,
      ),
    ).rejects.toThrow('Invalid schedule timezone.');
    expect(db.scheduleTemplate.create).not.toHaveBeenCalled();
  });

  it('preserves the existing timezone when a client edit omits timezone', async () => {
    const db = createScheduleDb({
      id: 'tpl-1',
      userId: 'user-1',
      name: 'Morning Run',
      startTime: '06:00',
      endTime: '07:00',
      daysOfWeek: [1],
      recurrenceType: 'daily',
      isActive: true,
      timezone: 'Africa/Nairobi',
      version: 3,
    });
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        scheduleMutation({ name: 'Morning Run Renamed', version: 3 }),
        db,
      ),
    ).resolves.toBeUndefined();

    expect(db.scheduleTemplate.update).toHaveBeenCalledTimes(1);
    const updated = db.scheduleTemplate.update.mock.calls[0][0];
    // Edit must not touch timezone: Batch 2B keeps creation timezone.
    expect(updated.data.timezone).toBeUndefined();
    expect(updated.data.name).toBe('Morning Run Renamed');
    expect(updated.data.version).toBe(4);
  });

  it('does not replace timezone with a different device timezone supplied during an edit', async () => {
    const db = createScheduleDb({
      id: 'tpl-1',
      userId: 'user-1',
      name: 'Morning Run',
      startTime: '06:00',
      endTime: '07:00',
      daysOfWeek: [1],
      recurrenceType: 'daily',
      isActive: true,
      timezone: 'Africa/Nairobi',
      version: 2,
    });
    const service = new SyncService(db);

    // Client travelling sends its current device timezone in the edit payload.
    await expect(
      (service as any).applySingleMutation(
        'user-1',
        scheduleMutation({
          name: 'Morning Run',
          startTime: '06:00',
          endTime: '07:00',
          daysOfWeek: [1],
          timezone: 'America/New_York',
        }),
        db,
      ),
    ).resolves.toBeUndefined();

    const updated = db.scheduleTemplate.update.mock.calls[0][0];
    // Original creation timezone must remain untouched despite the edit payload.
    expect(updated.data.timezone).toBeUndefined();
  });

  it('accepts a timezonePolicy alias from older clients at creation', async () => {
    const db = createScheduleDb(null);
    const service = new SyncService(db);

    await expect(
      (service as any).applySingleMutation(
        'user-1',
        scheduleMutation({
          name: 'Alias Schedule',
          startTime: '08:00',
          endTime: '09:00',
          daysOfWeek: [1],
          timezonePolicy: 'Europe/Berlin',
        }),
        db,
      ),
    ).resolves.toBeUndefined();

    const created = db.scheduleTemplate.create.mock.calls[0][0];
    expect(created.data.timezone).toBe('Europe/Berlin');
  });
});
