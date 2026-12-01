import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/utilities/task_duration_validator.dart';

void main() {
  group('TaskDurationValidator task boundaries', () {
    test('rejects durations below 30 minutes', () {
      for (final duration in [1, 15, 29]) {
        expect(TaskDurationValidator.validateTaskDuration(duration), isNotNull);
      }
    });

    test('accepts exactly 30 minutes and longer durations', () {
      for (final duration in [30, 31, 60]) {
        expect(TaskDurationValidator.validateTaskDuration(duration), isNull);
      }
    });

    test('rejects missing duration', () {
      expect(TaskDurationValidator.validateTaskDuration(null), isNotNull);
    });
  });

  group('TaskDurationValidator schedule boundaries', () {
    test('calculates and validates actual elapsed schedule minutes', () {
      expect(
        TaskDurationValidator.calculateScheduleDuration('08:00', '08:15'),
        15,
      );
      expect(
        TaskDurationValidator.calculateScheduleDuration('08:00', '08:30'),
        30,
      );
      expect(
        TaskDurationValidator.calculateScheduleDuration('08:00', '09:00'),
        60,
      );
      expect(
        TaskDurationValidator.calculateScheduleDuration('23:50', '00:20'),
        30,
      );
    });

    test(
      'rejects below-minimum and equal ranges while accepting overnight ranges',
      () {
        expect(
          TaskDurationValidator.validateScheduleDuration('08:00', '08:29'),
          isNotNull,
        );
        expect(
          TaskDurationValidator.validateScheduleDuration('08:00', '08:30'),
          isNull,
        );
        expect(
          TaskDurationValidator.validateScheduleDuration('08:30', '08:30'),
          isNotNull,
        );
        expect(
          TaskDurationValidator.validateScheduleDuration('23:50', '00:20'),
          isNull,
        );
      },
    );
  });
}
