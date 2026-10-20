import {
  registerDecorator,
  ValidationArguments,
  ValidationOptions,
} from 'class-validator';

export function IsAfterTime(
  property: string,
  validationOptions?: ValidationOptions,
) {
  return function (object: object, propertyName: string) {
    registerDecorator({
      name: 'isAfterTime',
      target: object.constructor,
      propertyName: propertyName,
      constraints: [property],
      options: validationOptions,
      validator: {
        validate(value: unknown, args: ValidationArguments) {
          const [relatedPropertyName] = args.constraints;
          const relatedValue = (args.object as Record<string, unknown>)[
            relatedPropertyName
          ];
          if (typeof value !== 'string' || typeof relatedValue !== 'string') {
            return true; // Let string format validators handle type validation
          }

          const timeRegex = /^([0-1][0-9]|2[0-3]):[0-5][0-9]$/;
          if (!timeRegex.test(value) || !timeRegex.test(relatedValue)) {
            return true; // Let regex format validator report format errors
          }

          const [startHour, startMin] = relatedValue.split(':').map(Number);
          const [endHour, endMin] = value.split(':').map(Number);

          const startMinutes = startHour * 60 + startMin;
          const endMinutes = endHour * 60 + endMin;

          return endMinutes > startMinutes;
        },
        defaultMessage(args: ValidationArguments) {
          return `${args.property} must be logically after ${args.constraints[0]}`;
        },
      },
    });
  };
}
