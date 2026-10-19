import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/planning/domain/entities/planning_status.dart';
import 'package:mobile/features/planning/presentation/controllers/daily_plan_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  group('DailyPlanController', () {
    late MockScheduleRepository mockScheduleRepo;
    late MockPreferencesRepository mockPrefsRepo;
    late MockTimeService mockTimeService;
    late ProviderContainer container;

    final targetDate = DateTime(2026, 10, 20);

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
      mockTimeService = MockTimeService();

      registerFallbackValue(DateTime.now());
      registerFallbackValue(deadlineConfig);

      // Default mock time: 2026-10-19 10:00 AM in Africa/Nairobi (before 21:00 cutoff)
      when(() => mockTimeService.now())
          .thenReturn(DateTime(2026, 10, 19, 10, 0));
      when(() => mockTimeService.currentTimeZone())
          .thenReturn('Africa/Nairobi');

      container = ProviderContainer(
        overrides: [
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
          preferencesRepositoryProvider.overrideWithValue(mockPrefsRepo),
          timeServiceProvider.overrideWithValue(mockTimeService),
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
          dailyPlanControllerProvider(targetDate).future,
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
        final completionTime = DateTime.utc(2026, 10, 19, 18, 0);
        final occurrence = createOccurrence(
          id: 'occ_1',
          targetDate: targetDate,
          start: DateTime(2026, 10, 20, 9, 0),
          end: DateTime(2026, 10, 20, 11, 0),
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
          dailyPlanControllerProvider(targetDate).future,
        );

        expect(plan.status, equals(PlanningStatus.planComplete));
        expect(plan.isComplete, isTrue);
        expect(plan.completionRecordedAt, equals(completionTime));
        expect(plan.occurrenceCount, equals(1));
      },
    );

    test('initializes with locked when missedAt record is already present without re-writing', () async {
      final missedTime = DateTime.utc(2026, 10, 19, 21, 30);
      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => missedTime);

      final plan = await container.read(
        dailyPlanControllerProvider(targetDate).future,
      );

      expect(plan.status, equals(PlanningStatus.locked));
      expect(plan.isLocked, isTrue);
      verifyNever(() => mockPrefsRepo.setDailyPlanMissed(any(), any()));
    });

    test(
      'reconciles missed deadline on build() when time jumps past the deadline',
      () async {
        // Mock time past 21:00 cutoff (e.g. 21:15)
        when(() => mockTimeService.now())
            .thenReturn(DateTime(2026, 10, 19, 21, 15));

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
          dailyPlanControllerProvider(targetDate).future,
        );

        expect(plan.status, equals(PlanningStatus.locked));
        expect(plan.isLocked, isTrue);
        verify(
          () => mockPrefsRepo.setDailyPlanMissed(
            DateTime(targetDate.year, targetDate.month, targetDate.day),
            any(),
          ),
        ).called(1);
      },
    );

    test('transitions to recoveryRequired when timezone mismatch is detected on build()', () async {
      // Simulate timezone shift (e.g. user changed device timezone to America/New_York)
      when(() => mockTimeService.currentTimeZone())
          .thenReturn('America/New_York');

      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);

      final plan = await container.read(
        dailyPlanControllerProvider(targetDate).future,
      );

      expect(plan.status, equals(PlanningStatus.recoveryRequired));
      verifyNever(() => mockPrefsRepo.setDailyPlanMissed(any(), any()));
    });

    test('reconcileState recovers from recoveryRequired once timezone is corrected', () async {
      // Initially mismatched timezone
      when(() => mockTimeService.currentTimeZone())
          .thenReturn('America/New_York');

      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);

      final controller = container.read(
        dailyPlanControllerProvider(targetDate).notifier,
      );
      final initialPlan = await container.read(
        dailyPlanControllerProvider(targetDate).future,
      );
      expect(initialPlan.status, equals(PlanningStatus.recoveryRequired));

      // User corrects their device timezone back to Africa/Nairobi
      when(() => mockTimeService.currentTimeZone())
          .thenReturn('Africa/Nairobi');

      await controller.reconcileState();

      final recoveredPlan = container
          .read(dailyPlanControllerProvider(targetDate))
          .value!;
      expect(recoveredPlan.status, equals(PlanningStatus.planningOpen));
      expect(recoveredPlan.canEdit, isTrue);
    });

    test('initializes with planningOpen when deadline has not passed yet and timezone matches', () async {
      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);

      final plan = await container.read(
        dailyPlanControllerProvider(targetDate).future,
      );

      expect(plan.status, equals(PlanningStatus.planningOpen));
      expect(plan.canEdit, isTrue);
      expect(plan.isLocked, isFalse);
      verifyNever(() => mockPrefsRepo.setDailyPlanMissed(any(), any()));
    });

    test(
      'markPlanComplete blocks late submissions when deadline has elapsed',
      () async {
        final occurrence = createOccurrence(
          id: 'occ_1',
          targetDate: targetDate,
          start: DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            9,
            0,
          ),
          end: DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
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
          dailyPlanControllerProvider(targetDate).notifier,
        );
        await container.read(dailyPlanControllerProvider(targetDate).future);

        // 2026-10-19 21:30 is after deadline 2026-10-19 21:00
        final lateSubmission = DateTime(2026, 10, 19, 21, 30);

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
            DateTime(targetDate.year, targetDate.month, targetDate.day),
            lateSubmission.toUtc(),
          ),
        ).called(1);

        final updatedPlan = container
            .read(dailyPlanControllerProvider(targetDate))
            .value!;
        expect(updatedPlan.status, equals(PlanningStatus.locked));
        expect(updatedPlan.isLocked, isTrue);
        verifyNever(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()));
      },
    );

    test('markPlanComplete throws ValidationFailure when timezone anomaly is present', () async {
      final occurrence = createOccurrence(
        id: 'occ_1',
        targetDate: targetDate,
        start: DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day,
          9,
          0,
        ),
        end: DateTime(targetDate.year, targetDate.month, targetDate.day, 11, 0),
      );

      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => [occurrence]);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);

      final controller = container.read(
        dailyPlanControllerProvider(targetDate).notifier,
      );
      await container.read(dailyPlanControllerProvider(targetDate).future);

      // Mismatched timezone during submission
      when(() => mockTimeService.currentTimeZone())
          .thenReturn('America/New_York');

      await expectLater(
        () => controller.markPlanComplete(),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.message,
            'message',
            contains('Timezone anomaly detected'),
          ),
        ),
      );

      final updatedPlan = container
          .read(dailyPlanControllerProvider(targetDate))
          .value!;
      expect(updatedPlan.status, equals(PlanningStatus.recoveryRequired));
      verifyNever(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()));
    });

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
        dailyPlanControllerProvider(targetDate).notifier,
      );
      await container.read(dailyPlanControllerProvider(targetDate).future);

      final beforeDeadlineTime = DateTime(2026, 10, 19, 18, 0);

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
        targetDate: targetDate,
        start: DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day,
          9,
          0,
        ),
        end: DateTime(targetDate.year, targetDate.month, targetDate.day, 11, 0),
      );

      final normalizedDate = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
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
        dailyPlanControllerProvider(targetDate).notifier,
      );
      await container.read(dailyPlanControllerProvider(targetDate).future);

      final submissionTime = DateTime(2026, 10, 19, 18, 0);
      await controller.markPlanComplete(confirmedAt: submissionTime);

      verify(
        () => mockPrefsRepo.setDailyPlanCompletion(
          normalizedDate,
          submissionTime.toUtc(),
        ),
      ).called(1);

      final updatedPlan = container
          .read(dailyPlanControllerProvider(targetDate))
          .value!;
      expect(updatedPlan.status, equals(PlanningStatus.planComplete));
      expect(updatedPlan.completionRecordedAt, equals(submissionTime.toUtc()));
    });
  });
}
