import {
  registerDecorator,
  ValidationOptions,
  ValidatorConstraint,
  ValidatorConstraintInterface,
  ValidationArguments,
} from 'class-validator';
import { validateScheduleDuration, MIN_TASK_DURATION_MINUTES } from './task-duration.validator.js';

@ValidatorConstraint({ async: false })
export class MinScheduleDurationConstraint implements ValidatorConstraintInterface {
  validate(value: unknown, args: ValidationArguments): boolean {
    const obj = args.object as Record<string, unknown>;
    const startTime = obj['startTime'] as string;
    const endTime = obj['endTime'] as string;

    if (!startTime || !endTime) {
      return true; // Let other validators handle missing fields
    }

    const result = validateScheduleDuration(startTime, endTime);
    return result.valid;
  }

  defaultMessage(args: ValidationArguments): string {
    const obj = args.object as Record<string, unknown>;
    const startTime = obj['startTime'] as string;
    const endTime = obj['endTime'] as string;

    if (!startTime || !endTime) {
      return '';
    }

    const result = validateScheduleDuration(startTime, endTime);
    return result.message || `Schedule duration must be at least ${MIN_TASK_DURATION_MINUTES} minutes`;
  }
}

export function MinScheduleDuration(validationOptions?: ValidationOptions) {
  return function (object: object, propertyName: string) {
    registerDecorator({
      target: object.constructor,
      propertyName,
      options: validationOptions,
      constraints: [],
      validator: MinScheduleDurationConstraint,
    });
  };
}