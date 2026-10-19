import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/errors/exceptions.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/planning/domain/services/deadline_evaluator.dart';

void main() {
  group('DeadlineEvaluator', () {
    const config = PlanningDeadlineConfig(
      time: TimeOfDay(hour: 21, minute: 0),
      timezonePolicy: 'Africa/Nairobi',
    );

    test('calculateDeadline sets cutoff on the day prior to targetDate at configured time', () {
      final targetDate = DateTime(2026, 10, 21); // Wednesday
      final deadline = DeadlineEvaluator.calculateDeadline(
        deadlineConfig: config,
        targetDate: targetDate,
      );

      expect(deadline.year, equals(2026));
      expect(deadline.month, equals(10));
      expect(deadline.day, equals(20)); // Tuesday
      expect(deadline.hour, equals(21));
      expect(deadline.minute, equals(0));
    });

    test('calculateDeadline handles month boundaries correctly', () {
      final targetDate = DateTime(2026, 11, 1); // Nov 1
      final deadline = DeadlineEvaluator.calculateDeadline(
        deadlineConfig: config,
        targetDate: targetDate,
      );

      expect(deadline.year, equals(2026));
      expect(deadline.month, equals(10));
      expect(deadline.day, equals(31)); // Oct 31
      expect(deadline.hour, equals(21));
      expect(deadline.minute, equals(0));
    });

    test('calculateDeadline handles year boundaries correctly', () {
      final targetDate = DateTime(2027, 1, 1); // Jan 1
      final deadline = DeadlineEvaluator.calculateDeadline(
        deadlineConfig: config,
        targetDate: targetDate,
      );

      expect(deadline.year, equals(2026));
      expect(deadline.month, equals(12));
      expect(deadline.day, equals(31)); // Dec 31
      expect(deadline.hour, equals(21));
      expect(deadline.minute, equals(0));
    });

    test('isDeadlinePassed returns false when currentLocalTime is before deadline and timezone matches', () {
      final targetDate = DateTime(2026, 10, 21); // Deadline: 2026-10-20 21:00
      final currentTime = DateTime(2026, 10, 20, 20, 59);

      final isPassed = DeadlineEvaluator.isDeadlinePassed(
        deadlineConfig: config,
        targetDate: targetDate,
        currentLocalTime: currentTime,
        currentTimeZone: 'Africa/Nairobi',
      );

      expect(isPassed, isFalse);
    });

    test('isDeadlinePassed returns false when currentLocalTime equals deadline exactly', () {
      final targetDate = DateTime(2026, 10, 21); // Deadline: 2026-10-20 21:00
      final currentTime = DateTime(2026, 10, 20, 21, 0);

      final isPassed = DeadlineEvaluator.isDeadlinePassed(
        deadlineConfig: config,
        targetDate: targetDate,
        currentLocalTime: currentTime,
        currentTimeZone: 'Africa/Nairobi',
      );

      expect(isPassed, isFalse);
    });

    test(
      'isDeadlinePassed returns true when currentLocalTime is after deadline',
      () {
        final targetDate = DateTime(2026, 10, 21); // Deadline: 2026-10-20 21:00
        final currentTime = DateTime(2026, 10, 20, 21, 1);

        final isPassed = DeadlineEvaluator.isDeadlinePassed(
          deadlineConfig: config,
          targetDate: targetDate,
          currentLocalTime: currentTime,
          currentTimeZone: 'Africa/Nairobi',
        );

        expect(isPassed, isTrue);
      },
    );

    test('isDeadlinePassed returns true when currentLocalTime is on the targetDate itself', () {
      final targetDate = DateTime(2026, 10, 21); // Deadline: 2026-10-20 21:00
      final currentTime = DateTime(2026, 10, 21, 8, 0);

      final isPassed = DeadlineEvaluator.isDeadlinePassed(
        deadlineConfig: config,
        targetDate: targetDate,
        currentLocalTime: currentTime,
        currentTimeZone: 'Africa/Nairobi',
      );

      expect(isPassed, isTrue);
    });

    test('isDeadlinePassed throws TimezoneAnomalyException when currentTimeZone does not match config', () {
      final targetDate = DateTime(2026, 10, 21);
      final currentTime = DateTime(2026, 10, 20, 20, 0);

      expect(
        () => DeadlineEvaluator.isDeadlinePassed(
          deadlineConfig: config,
          targetDate: targetDate,
          currentLocalTime: currentTime,
          currentTimeZone: 'America/New_York', // Mismatched timezone
        ),
        throwsA(
          isA<TimezoneAnomalyException>().having(
            (e) => e.message,
            'message',
            contains('Timezone anomaly detected'),
          ),
        ),
      );
    });
  });
}
