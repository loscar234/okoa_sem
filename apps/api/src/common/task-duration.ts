export const MIN_TASK_DURATION_MINUTES = 30;

export function parseTimeToMinutes(value: string): number | null {
  const match = /^(\d{2}):(\d{2})$/.exec(value.trim());
  if (!match) return null;
  const hour = Number(match[1]);
  const minute = Number(match[2]);
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return hour * 60 + minute;
}

export function calculateScheduleDuration(
  startTime: string,
  endTime: string,
): number | null {
  const start = parseTimeToMinutes(startTime);
  const end = parseTimeToMinutes(endTime);
  if (start === null || end === null) return null;
  if (end === start) return 0;
  return end > start ? end - start : 24 * 60 - start + end;
}

export function validateTaskDuration(
  durationMinutes: number | null | undefined,
  taskType?: string,
  enforceWithTime = false,
): void {
  if (taskType === 'MOVEMENT' && !enforceWithTime) return;
  if (durationMinutes === null || durationMinutes === undefined) {
    throw new Error(
      `Task duration is required and must be at least ${MIN_TASK_DURATION_MINUTES} minutes.`,
    );
  }
  if (durationMinutes < MIN_TASK_DURATION_MINUTES) {
    throw new Error(
      `Task duration must be at least ${MIN_TASK_DURATION_MINUTES} minutes.`,
    );
  }
}

export function validateScheduleDuration(
  startTime: string,
  endTime: string,
): void {
  const duration = calculateScheduleDuration(startTime, endTime);
  if (duration === null) {
    throw new Error('Schedule times must use HH:mm format.');
  }
  if (duration <= 0) {
    throw new Error('startTime and endTime must not be identical');
  }
  if (duration < MIN_TASK_DURATION_MINUTES) {
    throw new Error(
      `Schedule duration must be at least ${MIN_TASK_DURATION_MINUTES} minutes.`,
    );
  }
}
