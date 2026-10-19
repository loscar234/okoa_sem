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

    final targetDate = DateTime(2026, 10, 20);

    ScheduleOccurrenceEntity createOccurrence({
      required String id,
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
      registerFallbackValue(
        const PlanningDeadlineConfig(
          time: TimeOfDay(hour: 21, minute: 0),
          timezonePolicy: 'Africa/Nairobi',
        ),
      );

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
          start: DateTime(2026, 10, 20, 9, 0),
          end: DateTime(2026, 10, 20, 11, 0),
        );

        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => [occurrence]);
        when(() => mockPrefsRepo.getDailyPlanningDeadline()).thenAnswer(
          (_) async => const PlanningDeadlineConfig(
            time: TimeOfDay(hour: 21, minute: 0),
            timezonePolicy: 'Africa/Nairobi',
          ),
        );
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => completionTime);

        final plan = await container.read(
          dailyPlanControllerProvider(targetDate).future,
        );

        expect(plan.status, equals(PlanningStatus.planComplete));
        expect(plan.isComplete, isTrue);
        expect(plan.completionRecordedAt, equals(completionTime));
        expect(plan.occurrenceCount, equals(1));
      },
    );

    test(
      'markPlanComplete throws ValidationFailure on empty schedule',
      () async {
        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => []);
        when(() => mockPrefsRepo.getDailyPlanningDeadline()).thenAnswer(
          (_) async => const PlanningDeadlineConfig(
            time: TimeOfDay(hour: 21, minute: 0),
            timezonePolicy: 'Africa/Nairobi',
          ),
        );
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);

        final controller = container.read(
          dailyPlanControllerProvider(targetDate).notifier,
        );
        await container.read(dailyPlanControllerProvider(targetDate).future);

        expect(
          () => controller.markPlanComplete(),
          throwsA(
            isA<ValidationFailure>().having(
              (f) => f.message,
              'message',
              contains('Plan must contain at least one scheduled task.'),
            ),
          ),
        );

        verifyNever(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()));
      },
    );

    test('markPlanComplete saves completion timestamp on valid plan before deadline', () async {
      final occurrence = createOccurrence(
        id: 'occ_1',
        start: DateTime(2026, 10, 20, 9, 0),
        end: DateTime(2026, 10, 20, 11, 0),
      );

      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => [occurrence]);
      when(() => mockPrefsRepo.getDailyPlanningDeadline()).thenAnswer(
        (_) async => const PlanningDeadlineConfig(
          time: TimeOfDay(hour: 21, minute: 0),
          timezonePolicy: 'Africa/Nairobi',
        ),
      );
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()))
          .thenAnswer((_) async {});

      final controller = container.read(
        dailyPlanControllerProvider(targetDate).notifier,
      );
      await container.read(dailyPlanControllerProvider(targetDate).future);

      final submissionTime = DateTime(
        2026,
        10,
        19,
        18,
        0,
      ); // 18:00 is before 21:00 cutoff
      await controller.markPlanComplete(confirmedAt: submissionTime);

      verify(
        () => mockPrefsRepo.setDailyPlanCompletion(
          targetDate,
          submissionTime.toUtc(),
        ),
      ).called(1);

      final updatedPlan = container
          .read(dailyPlanControllerProvider(targetDate))
          .value!;
      expect(updatedPlan.status, equals(PlanningStatus.planComplete));
      expect(updatedPlan.completionRecordedAt, equals(submissionTime.toUtc()));
    });

    test(
      'markPlanComplete transitions to locked when submitted after deadline',
      () async {
        final occurrence = createOccurrence(
          id: 'occ_1',
          start: DateTime(2026, 10, 20, 9, 0),
          end: DateTime(2026, 10, 20, 11, 0),
        );

        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => [occurrence]);
        when(() => mockPrefsRepo.getDailyPlanningDeadline()).thenAnswer(
          (_) async => const PlanningDeadlineConfig(
            time: TimeOfDay(hour: 21, minute: 0),
            timezonePolicy: 'Africa/Nairobi',
          ),
        );
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);

        final controller = container.read(
          dailyPlanControllerProvider(targetDate).notifier,
        );
        await container.read(dailyPlanControllerProvider(targetDate).future);

        final lateSubmission = DateTime(
          2026,
          10,
          19,
          21,
          30,
        ); // 21:30 is past 21:00 cutoff

        expect(
          () => controller.markPlanComplete(confirmedAt: lateSubmission),
          throwsA(
            isA<ValidationFailure>().having(
              (f) => f.message,
              'message',
              contains('Planning deadline has expired. Plan is locked.'),
            ),
          ),
        );

        final updatedPlan = container
            .read(dailyPlanControllerProvider(targetDate))
            .value!;
        expect(updatedPlan.status, equals(PlanningStatus.locked));
        expect(updatedPlan.isLocked, isTrue);
        verifyNever(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()));
      },
    );
  });
}
