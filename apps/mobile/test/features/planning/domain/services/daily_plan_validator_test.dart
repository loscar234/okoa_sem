import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/planning/domain/services/daily_plan_validator.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';

void main() {
  group('DailyPlanValidator', () {
    final targetDate = DateTime(2026, 10, 20);

    ScheduleOccurrenceEntity createOccurrence({
      required String id,
      required DateTime start,
      required DateTime end,
      String status = 'pending',
    }) {
      return ScheduleOccurrenceEntity(
        id: id,
        templateId: 'tpl_$id',
        scheduledDate: targetDate,
        actualStartTime: start,
        actualEndTime: end,
        status: status,
      );
    }

    test('Rule 1: fails when occurrences list is empty', () {
      final result = DailyPlanValidator.validatePlan(
        occurrences: [],
        targetDate: targetDate,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        equals('Plan must contain at least one scheduled task.'),
      );
    });

    test('Rule 2: fails when plan contains a cancelled occurrence', () {
      final occurrences = [
        createOccurrence(
          id: 'occ_1',
          start: DateTime(2026, 10, 20, 9, 0),
          end: DateTime(2026, 10, 20, 10, 0),
          status: 'cancelled',
        ),
      ];

      final result = DailyPlanValidator.validatePlan(
        occurrences: occurrences,
        targetDate: targetDate,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        equals('Plan cannot contain cancelled tasks.'),
      );
    });

    test('Rule 3: fails when start or end timestamp is null', () {
      final occurrences = [
        ScheduleOccurrenceEntity(
          id: 'occ_1',
          templateId: 'tpl_1',
          scheduledDate: targetDate,
          actualStartTime: DateTime(2026, 10, 20, 9, 0),
          actualEndTime: null,
          status: 'pending',
        ),
      ];

      final result = DailyPlanValidator.validatePlan(
        occurrences: occurrences,
        targetDate: targetDate,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        equals('Every scheduled task must have valid start and end times.'),
      );
    });

    test('Rule 3: fails when end time is not strictly after start time', () {
      final occurrences = [
        createOccurrence(
          id: 'occ_1',
          start: DateTime(2026, 10, 20, 10, 0),
          end: DateTime(2026, 10, 20, 10, 0),
        ),
      ];

      final result = DailyPlanValidator.validatePlan(
        occurrences: occurrences,
        targetDate: targetDate,
      );

      expect(result.isValid, isFalse);
      expect(result.errorMessage, equals('End time must be after start time.'));
    });

    test('Rule 4: fails when task starts on a different calendar day', () {
      final occurrences = [
        createOccurrence(
          id: 'occ_1',
          start: DateTime(2026, 10, 21, 9, 0),
          end: DateTime(2026, 10, 21, 10, 0),
        ),
      ];

      final result = DailyPlanValidator.validatePlan(
        occurrences: occurrences,
        targetDate: targetDate,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        equals('All tasks must be scheduled on the target calendar day.'),
      );
    });

    test('Rule 4: fails when task crosses midnight into the next day', () {
      final occurrences = [
        createOccurrence(
          id: 'occ_1',
          start: DateTime(2026, 10, 20, 23, 30),
          end: DateTime(2026, 10, 21, 0, 30),
        ),
      ];

      final result = DailyPlanValidator.validatePlan(
        occurrences: occurrences,
        targetDate: targetDate,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        equals('Tasks must end on the same calendar day they start.'),
      );
    });

    test('Rule 5: fails when two tasks overlap in time', () {
      final occurrences = [
        createOccurrence(
          id: 'occ_1',
          start: DateTime(2026, 10, 20, 9, 0),
          end: DateTime(2026, 10, 20, 11, 0),
        ),
        createOccurrence(
          id: 'occ_2',
          start: DateTime(2026, 10, 20, 10, 30),
          end: DateTime(2026, 10, 20, 12, 0),
        ),
      ];

      final result = DailyPlanValidator.validatePlan(
        occurrences: occurrences,
        targetDate: targetDate,
      );

      expect(result.isValid, isFalse);
      expect(result.errorMessage, equals('Schedules cannot overlap.'));
    });

    test(
      'succeeds for perfectly adjacent (back-to-back) non-overlapping tasks',
      () {
        final occurrences = [
          createOccurrence(
            id: 'occ_1',
            start: DateTime(2026, 10, 20, 9, 0),
            end: DateTime(2026, 10, 20, 10, 30),
          ),
          createOccurrence(
            id: 'occ_2',
            start: DateTime(2026, 10, 20, 10, 30),
            end: DateTime(2026, 10, 20, 12, 0),
          ),
        ];

        final result = DailyPlanValidator.validatePlan(
          occurrences: occurrences,
          targetDate: targetDate,
        );

        expect(result.isValid, isTrue);
        expect(result.errorMessage, isNull);
      },
    );

    test(
      'succeeds for multiple valid distinct tasks across the target day',
      () {
        final occurrences = [
          createOccurrence(
            id: 'occ_1',
            start: DateTime(2026, 10, 20, 8, 0),
            end: DateTime(2026, 10, 20, 10, 0),
          ),
          createOccurrence(
            id: 'occ_2',
            start: DateTime(2026, 10, 20, 11, 0),
            end: DateTime(2026, 10, 20, 13, 0),
          ),
          createOccurrence(
            id: 'occ_3',
            start: DateTime(2026, 10, 20, 14, 0),
            end: DateTime(2026, 10, 20, 16, 0),
          ),
        ];

        final result = DailyPlanValidator.validatePlan(
          occurrences: occurrences,
          targetDate: targetDate,
        );

        expect(result.isValid, isTrue);
        expect(result.errorMessage, isNull);
      },
    );
  });
}
