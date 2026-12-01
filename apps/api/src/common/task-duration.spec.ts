import { describe, expect, it } from 'vitest';

import {
  MIN_TASK_DURATION_MINUTES,
  validateScheduleDuration,
  validateTaskDuration,
} from './task-duration.js';

describe('task duration validation', () => {
  it.each([1, 15, 29])('rejects %s-minute task durations', (duration) => {
    expect(() => validateTaskDuration(duration)).toThrow(
      `Task duration must be at least ${MIN_TASK_DURATION_MINUTES} minutes`,
    );
  });

  it.each([30, 31, 60])('accepts %s-minute task durations', (duration) => {
    expect(() => validateTaskDuration(duration)).not.toThrow();
  });

  it('rejects an omitted duration for ordinary tasks', () => {
    expect(() => validateTaskDuration(undefined, 'TIME')).toThrow(
      'Task duration is required',
    );
    expect(() => validateTaskDuration(null, 'APPLICATION')).toThrow(
      'Task duration is required',
    );
  });

  it('preserves the movement-only exemption', () => {
    expect(() => validateTaskDuration(undefined, 'MOVEMENT')).not.toThrow();
    expect(() => validateTaskDuration(undefined, 'MOVEMENT', true)).toThrow(
      'Task duration is required',
    );
  });
});

describe('schedule duration validation', () => {
  it('rejects a 29-minute range', () => {
    expect(() => validateScheduleDuration('08:00', '08:29')).toThrow(
      'Schedule duration must be at least 30 minutes',
    );
  });

  it('accepts exactly 30 minutes', () => {
    expect(() => validateScheduleDuration('08:00', '08:30')).not.toThrow();
    expect(() => validateScheduleDuration('23:50', '00:20')).not.toThrow();
  });

  it('rejects equal schedule times', () => {
    expect(() => validateScheduleDuration('08:30', '08:30')).toThrow(
      'startTime and endTime must not be identical',
    );
  });
});
