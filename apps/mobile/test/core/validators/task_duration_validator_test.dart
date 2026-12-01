import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/validators/task_duration_validator.dart';

void main() {
  group('TaskDurationValidator', () {
    group('isValidDurationMinutes', () {
      test('returns false for null', () {
        expect(TaskDurationValidator.isValidDurationMinutes(null), isFalse);
      });

      test('returns false for 0', () {
        expect(TaskDurationValidator.isValidDurationMinutes(0), isFalse);
      });

      test('returns false for negative values', () {
        expect(TaskDurationValidator.isValidDurationMinutes(-5), isFalse);
      });

      test('returns false for 1 minute', () {
        expect(TaskDurationValidator.isValidDurationMinutes(1), isFalse);
      });

      test('returns false for 15 minutes', () {
        expect(TaskDurationValidator.isValidDurationMinutes(15), isFalse);
      });

      test('returns false for 29 minutes', () {
        expect(TaskDurationValidator.isValidDurationMinutes(29), isFalse);
      });

      test('returns true for exactly 30 minutes', () {
        expect(TaskDurationValidator.isValidDurationMinutes(30), isTrue);
      });

      test('returns true for 31 minutes', () {
        expect(TaskDurationValidator.isValidDurationMinutes(31), isTrue);
      });

      test('returns true for 45 minutes', () {
        expect(TaskDurationValidator.isValidDurationMinutes(45), isTrue);
      });

      test('returns true for 60 minutes', () {
        expect(TaskDurationValidator.isValidDurationMinutes(60), isTrue);
      });

      test('returns true for 120 minutes', () {
        expect(TaskDurationValidator.isValidDurationMinutes(120), isTrue);
      });
    });

    group('parseDurationMinutes', () {
      test('returns null for null input', () {
        expect(TaskDurationValidator.parseDurationMinutes(null), isNull);
      });

      test('returns null for empty string', () {
        expect(TaskDurationValidator.parseDurationMinutes(''), isNull);
      });

      test('returns null for whitespace', () {
        expect(TaskDurationValidator.parseDurationMinutes('   '), isNull);
      });

      test('returns null for non-numeric', () {
        expect(TaskDurationValidator.parseDurationMinutes('abc'), isNull);
      });

      test('returns null for zero', () {
        expect(TaskDurationValidator.parseDurationMinutes('0'), isNull);
      });

      test('returns null for negative', () {
        expect(TaskDurationValidator.parseDurationMinutes('-5'), isNull);
      });

      test('parses valid positive integer', () {
        expect(TaskDurationValidator.parseDurationMinutes('30'), equals(30));
      });

      test('parses with whitespace', () {
        expect(
          TaskDurationValidator.parseDurationMinutes('  45  '),
          equals(45),
        );
      });
    });

    group('isScheduleValid', () {
      test('returns false for invalid format', () {
        expect(
          TaskDurationValidator.isScheduleValid('invalid', '10:00'),
          isFalse,
        );
        expect(
          TaskDurationValidator.isScheduleValid('09:00', 'invalid'),
          isFalse,
        );
      });

      test('returns false when end is before start', () {
        expect(
          TaskDurationValidator.isScheduleValid('10:00', '09:00'),
          isFalse,
        );
      });

      test('returns false when end equals start', () {
        expect(
          TaskDurationValidator.isScheduleValid('09:00', '09:00'),
          isFalse,
        );
      });

      test('returns false for 1 minute duration', () {
        expect(
          TaskDurationValidator.isScheduleValid('09:00', '09:01'),
          isFalse,
        );
      });

      test('returns false for 15 minutes', () {
        expect(
          TaskDurationValidator.isScheduleValid('09:00', '09:15'),
          isFalse,
        );
      });

      test('returns false for 29 minutes', () {
        expect(
          TaskDurationValidator.isScheduleValid('09:00', '09:29'),
          isFalse,
        );
      });

      test('returns true for exactly 30 minutes', () {
        expect(TaskDurationValidator.isScheduleValid('09:00', '09:30'), isTrue);
      });

      test('returns true for 31 minutes', () {
        expect(TaskDurationValidator.isScheduleValid('09:00', '09:31'), isTrue);
      });

      test('returns true for 45 minutes', () {
        expect(TaskDurationValidator.isScheduleValid('09:00', '09:45'), isTrue);
      });

      test('returns true for 60 minutes', () {
        expect(TaskDurationValidator.isScheduleValid('09:00', '10:00'), isTrue);
      });

      test('returns true for 120 minutes', () {
        expect(TaskDurationValidator.isScheduleValid('09:00', '11:00'), isTrue);
      });

      test(
        'returns true for midnight-crossing 30 minutes (23:50 to 00:20)',
        () {
          expect(
            TaskDurationValidator.isScheduleValid('23:50', '00:20'),
            isTrue,
          );
        },
      );

      test(
        'returns false for midnight-crossing 29 minutes (23:50 to 00:19)',
        () {
          expect(
            TaskDurationValidator.isScheduleValid('23:50', '00:19'),
            isFalse,
          );
        },
      );

      test(
        'returns true for midnight-crossing 60 minutes (22:00 to 23:00)',
        () {
          expect(
            TaskDurationValidator.isScheduleValid('22:00', '23:00'),
            isTrue,
          );
        },
      );

      test(
        'returns true for midnight-crossing 90 minutes (23:00 to 00:30)',
        () {
          expect(
            TaskDurationValidator.isScheduleValid('23:00', '00:30'),
            isTrue,
          );
        },
      );
    });

    group('isScheduleValidFromTimeOfDay', () {
      test('returns false when end is before start', () {
        const start = TimeOfDay(hour: 10, minute: 0);
        const end = TimeOfDay(hour: 9, minute: 0);
        expect(
          TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
          isFalse,
        );
      });

      test('returns false when end equals start', () {
        const start = TimeOfDay(hour: 9, minute: 0);
        const end = TimeOfDay(hour: 9, minute: 0);
        expect(
          TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
          isFalse,
        );
      });

      test('returns false for 29 minutes', () {
        const start = TimeOfDay(hour: 9, minute: 0);
        const end = TimeOfDay(hour: 9, minute: 29);
        expect(
          TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
          isFalse,
        );
      });

      test('returns true for exactly 30 minutes', () {
        const start = TimeOfDay(hour: 9, minute: 0);
        const end = TimeOfDay(hour: 9, minute: 30);
        expect(
          TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
          isTrue,
        );
      });

      test('returns true for 60 minutes', () {
        const start = TimeOfDay(hour: 9, minute: 0);
        const end = TimeOfDay(hour: 10, minute: 0);
        expect(
          TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
          isTrue,
        );
      });

      test(
        'returns true for midnight-crossing 30 minutes (23:50 to 00:20)',
        () {
          const start = TimeOfDay(hour: 23, minute: 50);
          const end = TimeOfDay(hour: 0, minute: 20);
          expect(
            TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
            isTrue,
          );
        },
      );

      test(
        'returns false for midnight-crossing 29 minutes (23:50 to 00:19)',
        () {
          const start = TimeOfDay(hour: 23, minute: 50);
          const end = TimeOfDay(hour: 0, minute: 19);
          expect(
            TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
            isFalse,
          );
        },
      );

      test(
        'returns true for midnight-crossing 60 minutes (22:00 to 23:00)',
        () {
          const start = TimeOfDay(hour: 22, minute: 0);
          const end = TimeOfDay(hour: 23, minute: 0);
          expect(
            TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
            isTrue,
          );
        },
      );

      test(
        'returns true for midnight-crossing 90 minutes (23:00 to 00:30)',
        () {
          const start = TimeOfDay(hour: 23, minute: 0);
          const end = TimeOfDay(hour: 0, minute: 30);
          expect(
            TaskDurationValidator.isScheduleValidFromTimeOfDay(start, end),
            isTrue,
          );
        },
      );
    });

    group('constants', () {
      test('minDurationMinutes is 30', () {
        expect(TaskDurationValidator.minDurationMinutes, equals(30));
      });

      test('errorMessage is set', () {
        expect(TaskDurationValidator.errorMessage, isNotEmpty);
        expect(TaskDurationValidator.errorMessage, contains('30'));
      });

      test('infoMessage is set', () {
        expect(TaskDurationValidator.infoMessage, isNotEmpty);
        expect(TaskDurationValidator.infoMessage, contains('30'));
      });
    });
  });
}
