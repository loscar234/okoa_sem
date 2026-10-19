import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/planning/presentation/screens/daily_planning_screen.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/shared/widgets/app_button.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockScheduleRepository mockScheduleRepo;
  late MockPreferencesRepository mockPrefsRepo;
  late MockTaskRepository mockTaskRepo;
  late MockTimeService mockTimeService;

  final targetDate = DateTime(2026, 10, 20);

  const deadlineConfig = PlanningDeadlineConfig(
    time: TimeOfDay(hour: 21, minute: 0),
    timezonePolicy: 'Africa/Nairobi',
  );

  final sampleTask = TaskEntity(
    id: 'task-1',
    title: 'Operating Systems Study',
    description: 'Process Scheduling',
    taskType: TaskType.time,
    isArchived: false,
    createdAt: DateTime.utc(2026, 10, 19, 8, 0),
    updatedAt: DateTime.utc(2026, 10, 19, 8, 0),
  );

  const sampleTemplate = ScheduleTemplateEntity(
    id: 'tpl-1',
    taskId: 'task-1',
    startTime: '09:00',
    endTime: '11:00',
    recurrenceRules: [2],
    timezonePolicy: 'Africa/Nairobi',
  );

  final sampleOccurrence = ScheduleOccurrenceEntity(
    id: 'occ-1',
    templateId: 'tpl-1',
    scheduledDate: targetDate,
    actualStartTime: DateTime(2026, 10, 20, 9, 0),
    actualEndTime: DateTime(2026, 10, 20, 11, 0),
    status: 'pending',
  );

  setUpAll(() {
    registerFallbackValue(DateTime.now());
    registerFallbackValue(deadlineConfig);
    registerFallbackValue(sampleOccurrence);
  });

  setUp(() {
    mockScheduleRepo = MockScheduleRepository();
    mockPrefsRepo = MockPreferencesRepository();
    mockTaskRepo = MockTaskRepository();
    mockTimeService = MockTimeService();

    // Default mock time: Oct 19, 2026 10:00 AM (before 21:00 cutoff)
    when(() => mockTimeService.now()).thenReturn(DateTime(2026, 10, 19, 10, 0));
    when(() => mockTimeService.currentTimeZone()).thenReturn('Africa/Nairobi');

    when(() => mockTaskRepo.getTaskById('task-1'))
        .thenAnswer((_) async => sampleTask);
    when(() => mockScheduleRepo.getTemplateById('tpl-1'))
        .thenAnswer((_) async => sampleTemplate);
  });

  Widget buildScreen({DateTime? customTargetDate}) {
    return ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
        preferencesRepositoryProvider.overrideWithValue(mockPrefsRepo),
        taskRepositoryProvider.overrideWithValue(mockTaskRepo),
        timeServiceProvider.overrideWithValue(mockTimeService),
      ],
      child: MaterialApp(
        home: DailyPlanningScreen(targetDate: customTargetDate ?? targetDate),
      ),
    );
  }

  group('DailyPlanningScreen Presentation Tests', () {
    testWidgets(
      'a) Confirm Plan button is disabled when occurrences are empty',
      (tester) async {
        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => []);
        when(() => mockPrefsRepo.getDailyPlanningDeadline())
            .thenAnswer((_) async => deadlineConfig);
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
            .thenAnswer((_) async => null);

        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        // Verify Empty State is displayed
        expect(find.byKey(const Key('planning_empty_state')), findsOneWidget);
        expect(find.text('No Sessions Scheduled'), findsOneWidget);

        // Verify Confirm Plan button is disabled
        final confirmBtnFinder = find.byKey(const Key('confirm_plan_button'));
        expect(confirmBtnFinder, findsOneWidget);
        final confirmBtn = tester.widget<AppButton>(confirmBtnFinder);
        expect(confirmBtn.isDisabled, isTrue);
      },
    );

    testWidgets('b) Confirm Plan button is disabled when status is locked', (
      tester,
    ) async {
      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => [sampleOccurrence]);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => DateTime.utc(2026, 10, 19, 21, 30));

      await tester.pumpWidget(buildScreen());
      await tester.pumpAndSettle();

      // Verify Status indicator shows PLAN LOCKED
      expect(find.text('PLAN LOCKED'), findsOneWidget);
      expect(
        find.text(
          'The daily planning deadline has passed. Planning is locked for tomorrow.',
        ),
        findsOneWidget,
      );

      // Verify Confirm Plan button is disabled
      final confirmBtnFinder = find.byKey(const Key('confirm_plan_button'));
      expect(confirmBtnFinder, findsOneWidget);
      final confirmBtn = tester.widget<AppButton>(confirmBtnFinder);
      expect(confirmBtn.isDisabled, isTrue);
    });

    testWidgets(
      'c) Confirm Plan calls markPlanComplete when valid and tapped',
      (tester) async {
        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => [sampleOccurrence]);
        when(() => mockPrefsRepo.getDailyPlanningDeadline())
            .thenAnswer((_) async => deadlineConfig);
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.setDailyPlanCompletion(any(), any()))
            .thenAnswer((_) async {});

        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        // Verify status is PLANNING OPEN
        expect(find.text('PLANNING OPEN'), findsOneWidget);

        // Verify occurrence card is rendered
        expect(
          find.byKey(Key('plan_occurrence_card_${sampleOccurrence.id}')),
          findsOneWidget,
        );
        expect(find.text('Operating Systems Study'), findsOneWidget);

        // Confirm button must be enabled
        final confirmBtnFinder = find.byKey(const Key('confirm_plan_button'));
        expect(confirmBtnFinder, findsOneWidget);
        final confirmBtn = tester.widget<AppButton>(confirmBtnFinder);
        expect(confirmBtn.isDisabled, isFalse);

        // Tap confirm button
        await tester.tap(confirmBtnFinder);
        await tester.pumpAndSettle();

        // Verify repository recorded completion
        verify(
          () => mockPrefsRepo.setDailyPlanCompletion(
            DateTime(targetDate.year, targetDate.month, targetDate.day),
            any(),
          ),
        ).called(1);

        // Verify UI displays PLAN COMPLETE and SnackBar
        expect(find.text('PLAN COMPLETE'), findsOneWidget);
        expect(find.text('Plan confirmed successfully!'), findsOneWidget);
        expect(find.text('Plan Confirmed'), findsOneWidget);
      },
    );

    testWidgets(
      'd) Recovery button appears and calls reconcileState in recoveryRequired state',
      (tester) async {
        // Mismatch timezone detected
        when(() => mockTimeService.currentTimeZone())
            .thenReturn('America/New_York');

        when(() => mockScheduleRepo.getValidDailyPlan(any()))
            .thenAnswer((_) async => [sampleOccurrence]);
        when(() => mockPrefsRepo.getDailyPlanningDeadline())
            .thenAnswer((_) async => deadlineConfig);
        when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
            .thenAnswer((_) async => null);
        when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
            .thenAnswer((_) async => null);

        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        // Verify status indicator shows RECOVERY REQUIRED
        expect(find.text('RECOVERY REQUIRED'), findsOneWidget);

        // Verify Re-check Timezone recovery button is present
        final recoveryBtnFinder = find.byKey(
          const Key('recheck_timezone_button'),
        );
        expect(recoveryBtnFinder, findsOneWidget);

        // Fix device timezone back to Africa/Nairobi
        when(() => mockTimeService.currentTimeZone())
            .thenReturn('Africa/Nairobi');

        // Tap recovery button
        await tester.tap(recoveryBtnFinder);
        await tester.pumpAndSettle();

        // Verify recovery completed: status becomes PLANNING OPEN, recovery button disappears
        expect(find.text('PLANNING OPEN'), findsOneWidget);
        expect(find.byKey(const Key('recheck_timezone_button')), findsNothing);
      },
    );

    testWidgets('refresh button triggers reload of daily plan', (tester) async {
      when(() => mockScheduleRepo.getValidDailyPlan(any()))
          .thenAnswer((_) async => [sampleOccurrence]);
      when(() => mockPrefsRepo.getDailyPlanningDeadline())
          .thenAnswer((_) async => deadlineConfig);
      when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);

      await tester.pumpWidget(buildScreen());
      await tester.pumpAndSettle();

      final refreshBtn = find.byKey(const Key('refresh_planning_button'));
      expect(refreshBtn, findsOneWidget);

      await tester.tap(refreshBtn);
      await tester.pumpAndSettle();

      verify(() => mockScheduleRepo.getValidDailyPlan(any()))
          .called(greaterThanOrEqualTo(2));
    });
  });
}
