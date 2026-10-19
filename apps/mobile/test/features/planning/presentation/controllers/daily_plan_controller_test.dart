import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/planning/domain/entities/planning_status.dart';
import 'package:mobile/features/planning/presentation/controllers/daily_plan_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

void main() {
  group('DailyPlanController', () {
    late MockScheduleRepository mockScheduleRepo;
    late MockPreferencesRepository mockPrefsRepo;
    late ProviderContainer container;

    // Use a targetDate in the past to test past deadline, and future for future deadline
    final pastTargetDate = DateTime(2026, 1, 15);
    final futureTargetDate = DateTime(2035, 1, 15);

    const deadlineConfig = PlanningDeadlineConfig(
      time: TimeOfDay(hour: 21, minute: 0),
      timezonePolicy: 'Africa/Nairobi',
    );

    ScheduleOccurrenceEntity createOccurrence({
      required String id,
      required DateTime targetDate,
      required DateTime start,
      required DateTime end,
    }) {
      return ScheduleOccurrenceEntity(
        id: id,
        templateId: 'tpl_$id',
        scheduledDate: targetDate,
        actualStartTime: start,
        actualEndTime: end,
        status: 'pending',
      );
    }

    setUp(() {
      mockScheduleRepo = MockScheduleRepository();
      mockPrefsRepo = MockPreferencesRepository();

      registerFallbackValue(DateTime.now());
      registerFallbackValue(deadlineConfig);

      container = ProviderContainer(
        overrides: [
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
          preferencesRepositoryProvider.overrideWithValue(mockPrefsRepo),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test(
      'initializes with notConfigured status when no deadline config exists',
      () async {
        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => []);
        when(() => mockPrefsRepo.getDailyPlanningDeadline())
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
            .thenAnswer((_) async => null);

        final plan = await container.read(
          dailyPlanControllerProvider(futureTargetDate).future,
        );

        expect(plan.status, equals(PlanningStatus.notConfigured));
        expect(plan.occurrences, isEmpty);
        expect(plan.canEdit, isTrue);
        expect(plan.isLocked, isFalse);
      },
    );

    test(
      'initializes with planComplete when completion record is already present',
      () async {
        final completionTime = DateTime.utc(2035, 1, 14, 18, 0);
        final occurrence = createOccurrence(
          id: 'occ_1',
          targetDate: futureTargetDate,
          start: DateTime(2035, 1, 15, 9, 0),
          end: DateTime(2035, 1, 15, 11, 0),
        );

        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => [occurrence]);
        when(() => mockPrefsRepo.getDailyPlanningDeadline())
            .thenAnswer((_) async => deadlineConfig);
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => completionTime);
        when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
            .thenAnswer((_) async => null);

        final plan = await container.read(
          dailyPlanControllerProvider(futureTargetDate).future,
        );

        expect(plan.status, equals(PlanningStatus.planComplete));
        expect(plan.isComplete, isTrue);
        expect(plan.completionRecordedAt, equals(completionTime));
        expect(plan.occurrenceCount, equals(1));
      },
    );

    test('initializes with locked when missedAt record is already present without re-writing', () async {
      final missedTime = DateTime.utc(2026, 1, 14, 21, 30);
      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => missedTime);

      final plan = await container.read(
        dailyPlanControllerProvider(pastTargetDate).future,
      );

      expect(plan.status, equals(PlanningStatus.locked));
      expect(plan.isLocked, isTrue);
      // Idempotent: should NOT call setDailyPlanMissed again
      verifyNever(() => mockPrefsRepo.setDailyPlanMissed(any(), any()));
    });

    test('reconciles missed deadline on build() when deadline passed and neither completed nor missed yet', () async {
      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.setDailyPlanMissed(any(), any()))
          .thenAnswer((_) async {});

      final plan = await container.read(
        dailyPlanControllerProvider(pastTargetDate).future,
      );

      expect(plan.status, equals(PlanningStatus.locked));
      expect(plan.isLocked, isTrue);
      verify(
        () => mockPrefsRepo.setDailyPlanMissed(
          DateTime(
            pastTargetDate.year,
            pastTargetDate.month,
            pastTargetDate.day,
          ),
          any(),
        ),
      ).called(1);
    });

    test(
      'initializes with planningOpen when deadline has not passed yet',
      () async {
        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => []);
        when(() => mockPrefsRepo.getDailyPlanningDeadline())
            .thenAnswer((_) async => deadlineConfig);
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
            .thenAnswer((_) async => null);

        final plan = await container.read(
          dailyPlanControllerProvider(futureTargetDate).future,
        );

        expect(plan.status, equals(PlanningStatus.planningOpen));
        expect(plan.canEdit, isTrue);
        expect(plan.isLocked, isFalse);
        verifyNever(() => mockPrefsRepo.setDailyPlanMissed(any(), any()));
      },
    );

    test(
      'markPlanComplete blocks late submissions when deadline has elapsed',
      () async {
        final occurrence = createOccurrence(
          id: 'occ_1',
          targetDate: futureTargetDate,
          start: DateTime(
            futureTargetDate.year,
            futureTargetDate.month,
            futureTargetDate.day,
            9,
            0,
          ),
          end: DateTime(
            futureTargetDate.year,
            futureTargetDate.month,
            futureTargetDate.day,
            11,
            0,
          ),
        );

        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => [occurrence]);
        when(() => mockPrefsRepo.getDailyPlanningDeadline())
            .thenAnswer((_) async => deadlineConfig);
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.setDailyPlanMissed(any(), any()))
            .thenAnswer((_) async {});

        final controller = container.read(
          dailyPlanControllerProvider(futureTargetDate).notifier,
        );
        await container.read(
          dailyPlanControllerProvider(futureTargetDate).future,
        );

        // 2035-01-14 21:30 is after deadline 2035-01-14 21:00
        final lateSubmission = DateTime(2035, 1, 14, 21, 30);

        await expectLater(
          () => controller.markPlanComplete(confirmedAt: lateSubmission),
          throwsA(
            isA<ValidationFailure>().having(
              (f) => f.message,
              'message',
              equals('The planning deadline has passed. Planning is locked.'),
            ),
          ),
        );

        verify(
          () => mockPrefsRepo.setDailyPlanMissed(
            DateTime(
              futureTargetDate.year,
              futureTargetDate.month,
              futureTargetDate.day,
            ),
            lateSubmission.toUtc(),
          ),
        ).called(1);

        final updatedPlan = container
            .read(dailyPlanControllerProvider(futureTargetDate))
            .value!;
        expect(updatedPlan.status, equals(PlanningStatus.locked));
        expect(updatedPlan.isLocked, isTrue);
        verifyNever(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()));
      },
    );

    test('markPlanComplete throws ValidationFailure on empty schedule before deadline', () async {
      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);

      final controller = container.read(
        dailyPlanControllerProvider(futureTargetDate).notifier,
      );
      await container.read(
        dailyPlanControllerProvider(futureTargetDate).future,
      );

      final beforeDeadlineTime = DateTime(2035, 1, 14, 18, 0);

      await expectLater(
        () => controller.markPlanComplete(confirmedAt: beforeDeadlineTime),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.message,
            'message',
            contains('Plan must contain at least one scheduled task.'),
          ),
        ),
      );

      verifyNever(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()));
      verifyNever(() => mockPrefsRepo.setDailyPlanMissed(any(), any()));
    });

    test('markPlanComplete saves completion timestamp on valid plan before deadline', () async {
      final occurrence = createOccurrence(
        id: 'occ_1',
        targetDate: futureTargetDate,
        start: DateTime(
          futureTargetDate.year,
          futureTargetDate.month,
          futureTargetDate.day,
          9,
          0,
        ),
        end: DateTime(
          futureTargetDate.year,
          futureTargetDate.month,
          futureTargetDate.day,
          11,
          0,
        ),
      );

      final normalizedFutureDate = DateTime(
        futureTargetDate.year,
        futureTargetDate.month,
        futureTargetDate.day,
      );

      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => [occurrence]);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()))
          .thenAnswer((_) async {});

      final controller = container.read(
        dailyPlanControllerProvider(futureTargetDate).notifier,
      );
      await container.read(
        dailyPlanControllerProvider(futureTargetDate).future,
      );

      final submissionTime = DateTime(2035, 1, 14, 18, 0);
      await controller.markPlanComplete(confirmedAt: submissionTime);

      verify(
        () => mockPrefsRepo.setDailyPlanCompletion(
          normalizedFutureDate,
          submissionTime.toUtc(),
        ),
      ).called(1);

      final updatedPlan = container
          .read(dailyPlanControllerProvider(futureTargetDate))
          .value!;
      expect(updatedPlan.status, equals(PlanningStatus.planComplete));
      expect(updatedPlan.completionRecordedAt, equals(submissionTime.toUtc()));
    });
  });
}
