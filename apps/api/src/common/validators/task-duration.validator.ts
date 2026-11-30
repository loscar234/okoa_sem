import { ValidatorConstraint, ValidatorConstraintInterface, ValidationArguments } from 'class-validator';

/**
 * Minimum required duration in minutes for time-based tasks.
 * This is a system-wide business rule enforced across mobile, backend, and sync.
 */
export const MIN_TASK_DURATION_MINUTES = 30;

/**
 * Error message for duration validation failures.
 */
export const TASK_DURATION_ERROR_MESSAGE =
  'Task duration must be at least 30 minutes';

/**
 * Validator constraint for minimum task duration.
 * Validates that a numeric value is at least MIN_TASK_DURATION_MINUTES.
 */
@ValidatorConstraint({ name: 'taskDurationMinutes', async: false })
export class TaskDurationMinutesConstraint implements ValidatorConstraintInterface {
  validate(value: unknown, _args: ValidationArguments): boolean {
    if (typeof value !== 'number' || !Number.isInteger(value)) {
      return false;
    }
    return value >= MIN_TASK_DURATION_MINUTES;
  }

  defaultMessage(_args: ValidationArguments): string {
    return TASK_DURATION_ERROR_MESSAGE;
  }
}

/**
 * Validates a task's effective duration requirement based on task type and enforceWithTime.
 * This is the business logic used by the service layer for effective-state validation.
 */
export function validateTaskDuration(
  taskType: string,
  targetDurationMinutes: number | null | undefined,
  enforceWithTime: boolean = false,
): { valid: boolean; message?: string } {
  // Movement-only tasks without time enforcement are exempt
  if (taskType === 'MOVEMENT' && !enforceWithTime) {
    return { valid: true };
  }

  // All other time-based tasks require a valid duration >= 30 minutes
  if (
    targetDurationMinutes === undefined ||
    targetDurationMinutes === null ||
    targetDurationMinutes < MIN_TASK_DURATION_MINUTES
  ) {
    return { valid: false, message: TASK_DURATION_ERROR_MESSAGE };
  }

  return { valid: true };
}

/**
 * Validates a schedule template's duration from startTime and endTime (HH:mm format).
 * Handles midnight-crossing schedules (e.g., 23:50 to 00:20 = 30 minutes).
 */
export function validateScheduleDuration(
  startTime: string,
  endTime: string,
): { valid: boolean; message?: string } {
  try {
    const startParts = startTime.split(':');
    const endParts = endTime.split(':');

    if (startParts.length !== 2 || endParts.length !== 2) {
      return { valid: false, message: 'Invalid time format' };
    }

    const startHour = parseInt(startParts[0], 10);
    const startMinute = parseInt(startParts[1], 10);
    const endHour = parseInt(endParts[0], 10);
    const endMinute = parseInt(endParts[1], 10);

    if (
      isNaN(startHour) ||
      isNaN(startMinute) ||
      isNaN(endHour) ||
      isNaN(endMinute)
    ) {
      return { valid: false, message: 'Invalid time format' };
    }

    const startTotal = startHour * 60 + startMinute;
    const endTotal = endHour * 60 + endMinute;

    // Handle midnight crossing: if end time is before or equal to start time,
    // the schedule crosses midnight
    let durationMinutes: number;
    if (endTotal <= startTotal) {
      // Crosses midnight: (24*60 - startTotal) + endTotal
      durationMinutes = (24 * 60 - startTotal) + endTotal;
    } else {
      // Same day
      durationMinutes = endTotal - startTotal;
    }

    if (durationMinutes < MIN_TASK_DURATION_MINUTES) {
      return { valid: false, message: TASK_DURATION_ERROR_MESSAGE };
    }

    return { valid: true };
  } catch {
    return { valid: false, message: 'Invalid time format' };
  }
}