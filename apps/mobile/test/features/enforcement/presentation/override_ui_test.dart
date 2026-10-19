import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/data/repositories/local_override_repository_impl.dart';
import 'package:mobile/features/enforcement/domain/entities/user_enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/services/override_policy_engine.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/override_ui_controller.dart';
import 'package:mobile/features/enforcement/presentation/widgets/override_control_widget.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime.utc(2026, 10, 20, 10, 0);
  final dayKey = OverridePolicyEngine.formatCalendarDayKey(fixedNow);

  final testTask = TaskEntity(
    id: 'task_math_1',
    title: 'Advanced Calculus',
    description: 'Study session',
    taskType: TaskType.application,
    restrictedApps: ['com.instagram.android'],
    permittedApps: [],
    createdAt: fixedNow.subtract(const Duration(days: 1)),
    updatedAt: fixedNow.subtract(const Duration(days: 1)),
  );

  const testTemplate = ScheduleTemplateEntity(
    id: 'tpl_math_1',
    taskId: 'task_math_1',
    startTime: '10:00',
    endTime: '12:00',
    recurrenceRules: [DateTime.tuesday],
    timezonePolicy: 'Africa/Nairobi',
  );

  final testOccurrence = ScheduleOccurrenceEntity(
    id: 'occ_math_1',
    templateId: 'tpl_math_1',
    scheduledDate: fixedNow,
    actualStartTime: fixedNow,
    actualEndTime: fixedNow.add(const Duration(hours: 2)),
    status: 'pending',
  );

  group('Phase 10 — Task 6: Override & Emergency UI Widget Tests', () {
    late AppDatabase database;
    late LocalOverrideRepositoryImpl overrideRepository;
    late MockPreferencesRepository mockPreferences;
    late MockEnforcementPlatformService mockPlatformService;
    late MockScheduleRepository mockScheduleRepository;
    late MockTaskRepository mockTaskRepository;
    late MockTimeService mockTimeService;

    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      overrideRepository = LocalOverrideRepositoryImpl(database);
      mockPreferences = MockPreferencesRepository();
      mockPlatformService = MockEnforcementPlatformService();
      mockScheduleRepository = MockScheduleRepository();
      mockTaskRepository = MockTaskRepository();
      mockTimeService = MockTimeService();

      when(() => mockTimeService.now()).thenReturn(fixedNow);
      when(() => mockPreferences.getString(any()))
          .thenAnswer((_) async => null);
      when(() => mockPreferences.setString(any(), any()))
          .thenAnswer((_) async {});
      when(() => mockPlatformService.updateRestrictedPackages(any()))
          .thenAnswer((_) async {});
      when(() => mockPlatformService.setEnforcementActive(any()))
          .thenAnswer((_) async => true);
      when(() => mockScheduleRepository.getActiveOccurrencesAt(any()))
          .thenAnswer((_) async => [testOccurrence]);
      when(() => mockScheduleRepository.getTemplateById('tpl_math_1'))
          .thenAnswer((_) async => testTemplate);
      when(() => mockTaskRepository.getTaskById('task_math_1'))
          .thenAnswer((_) async => testTask);
    });

    tearDown(() async {
      await database.close();
    });

    Widget createTestWidget({
      VoidCallback? onOverrideGranted,
      VoidCallback? onEmergencyGranted,
    }) {
      return ProviderScope(
        overrides: [
          overrideRepositoryProvider.overrideWithValue(overrideRepository),
          preferencesRepositoryProvider.overrideWithValue(mockPreferences),
          enforcementPlatformServiceProvider.overrideWithValue(
            mockPlatformService,
          ),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          timeServiceProvider.overrideWithValue(mockTimeService),
          userEnforcementStatusProvider.overrideWithValue(
            UserEnforcementStatus.protectionActive,
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OverrideControlWidget(
                onOverrideGranted: onOverrideGranted,
                onEmergencyGranted: onEmergencyGranted,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets(
      'a) Allowance counter correctly reflects remaining slots (2 of 2 initially)',
      (tester) async {
        await tester.pumpWidget(createTestWidget());
        await tester.pumpAndSettle();

        // Check allowance card
        expect(find.byKey(const Key('override_control_card')), findsOneWidget);
        expect(
          find.byKey(const Key('override_allowance_counter')),
          findsOneWidget,
        );
        expect(find.text('Daily Allowance: 2 of 2 remaining'), findsOneWidget);
        expect(find.text('2/2 AVAILABLE'), findsOneWidget);

        // Request button is enabled
        final requestButton = find.byKey(const Key('request_override_button'));
        expect(requestButton, findsOneWidget);
        final buttonWidget = tester.widget<ElevatedButton>(
          find.descendant(
            of: requestButton,
            matching: find.byType(ElevatedButton),
          ),
        );
        expect(buttonWidget.onPressed, isNotNull);
      },
    );

    testWidgets(
      'b) Allowance counter decrements to 1 of 2 after one override is used',
      (tester) async {
        // Record 1 override in database
        final pastTime = fixedNow.subtract(const Duration(hours: 2));
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Morning research',
          currentTime: pastTime,
        );

        await tester.pumpWidget(createTestWidget());
        await tester.pumpAndSettle();

        expect(find.text('Daily Allowance: 1 of 2 remaining'), findsOneWidget);
        expect(find.text('1/2 AVAILABLE'), findsOneWidget);

        // Request button remains enabled
        final requestButton = find.byKey(const Key('request_override_button'));
        final buttonWidget = tester.widget<ElevatedButton>(
          find.descendant(
            of: requestButton,
            matching: find.byType(ElevatedButton),
          ),
        );
        expect(buttonWidget.onPressed, isNotNull);
      },
    );

    testWidgets(
      'c) Allowance counter reflects Exhausted (0 of 2) and disables request button when quota reached',
      (tester) async {
        // Record 2 overrides earlier today
        final past1 = fixedNow.subtract(const Duration(hours: 4));
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Override 1',
          currentTime: past1,
        );
        final past2 = fixedNow.subtract(const Duration(hours: 2));
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Override 2',
          currentTime: past2,
        );

        await tester.pumpWidget(createTestWidget());
        await tester.pumpAndSettle();

        expect(
          find.text('Daily Allowance: Exhausted for today'),
          findsOneWidget,
        );
        expect(find.text('EXHAUSTED'), findsOneWidget);

        // Request button is disabled
        final requestButton = find.byKey(const Key('request_override_button'));
        final buttonWidget = tester.widget<ElevatedButton>(
          find.descendant(
            of: requestButton,
            matching: find.byType(ElevatedButton),
          ),
        );
        expect(buttonWidget.onPressed, isNull);
      },
    );

    testWidgets(
      'd) Requesting an override opens confirmation dialog, creates record, and transitions to countdown view',
      (tester) async {
        bool callbackCalled = false;
        await tester.pumpWidget(
          createTestWidget(onOverrideGranted: () => callbackCalled = true),
        );
        await tester.pumpAndSettle();

        // Tap Request Temporary Override
        await tester.tap(find.byKey(const Key('request_override_button')));
        await tester.pumpAndSettle();

        // Confirmation dialog is shown
        expect(
          find.byKey(const Key('request_override_dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('request_override_reason_field')),
          findsOneWidget,
        );

        // Cancel first to test dismissal
        await tester.tap(
          find.byKey(const Key('request_override_cancel_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('request_override_dialog')), findsNothing);

        // Tap again and confirm
        await tester.tap(find.byKey(const Key('request_override_button')));
        await tester.pumpAndSettle();

        // Enter custom reason
        await tester.enterText(
          find.byKey(const Key('request_override_reason_field')),
          'Urgent lecture PDF reference',
        );

        await tester.tap(
          find.byKey(const Key('request_override_confirm_button')),
        );
        await tester.pumpAndSettle();

        // Dialog dismissed and callback invoked
        expect(find.byKey(const Key('request_override_dialog')), findsNothing);
        expect(callbackCalled, isTrue);

        // Active countdown is now visible
        expect(
          find.byKey(const Key('override_countdown_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('override_countdown_text')),
          findsOneWidget,
        );
        expect(find.textContaining('30:00 remaining'), findsOneWidget);
        expect(
          find.text('Reason: Urgent lecture PDF reference'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('override_end_early_button')),
          findsOneWidget,
        );

        // Allowance is decremented to 1
        expect(find.text('Daily Allowance: 1 of 2 remaining'), findsOneWidget);
      },
    );

    testWidgets(
      'e) Ending an active override early re-engages restrictions and restores request button',
      (tester) async {
        // Pre-populate an active override
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Active session',
          duration: const Duration(minutes: 30),
          currentTime: fixedNow,
        );

        await tester.pumpWidget(createTestWidget());
        await tester.pumpAndSettle();

        // Countdown and End Early button visible
        expect(
          find.byKey(const Key('override_countdown_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('override_end_early_button')),
          findsOneWidget,
        );

        // Tap End Override Early
        await tester.tap(find.byKey(const Key('override_end_early_button')));
        await tester.pumpAndSettle();

        // Confirmation dialog appears
        expect(find.byKey(const Key('end_override_dialog')), findsOneWidget);

        // Tap Keep Active (Cancel)
        await tester.tap(find.byKey(const Key('end_override_cancel_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('end_override_dialog')), findsNothing);
        expect(
          find.byKey(const Key('override_countdown_section')),
          findsOneWidget,
        );

        // Tap End Override Early again and confirm
        await tester.tap(find.byKey(const Key('override_end_early_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('end_override_confirm_button')));
        await tester.pumpAndSettle();

        // Countdown removed and Request button restored
        expect(
          find.byKey(const Key('override_countdown_section')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('request_override_button')),
          findsOneWidget,
        );

        // Consumed slot remains consumed under the "Consumed on Acceptance" rule (1 of 2 remaining)
        expect(find.text('Daily Allowance: 1 of 2 remaining'), findsOneWidget);
      },
    );

    testWidgets(
      'f) Accessibility: Ordinary override and emergency buttons meet >= 48dp touch target standard',
      (tester) async {
        await tester.pumpWidget(createTestWidget());
        await tester.pumpAndSettle();

        // Request button touch target
        final requestButtonSize = tester.getSize(
          find.byKey(const Key('request_override_button')),
        );
        expect(requestButtonSize.height, greaterThanOrEqualTo(48.0));

        // Emergency button touch target
        final emergencyButtonSize = tester.getSize(
          find.byKey(const Key('override_emergency_access_button')),
        );
        expect(emergencyButtonSize.height, greaterThanOrEqualTo(48.0));
      },
    );

    test(
      'g) Rapid sequential tapping cannot bypass allowance quotas',
      () async {
        final container = ProviderContainer(
          overrides: [
            overrideRepositoryProvider.overrideWithValue(overrideRepository),
            preferencesRepositoryProvider.overrideWithValue(mockPreferences),
            enforcementPlatformServiceProvider.overrideWithValue(
              mockPlatformService,
            ),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
            taskRepositoryProvider.overrideWithValue(mockTaskRepository),
            timeServiceProvider.overrideWithValue(mockTimeService),
          ],
        );

        try {
          // First override request
          final session1 = await container
              .read(overrideUiControllerProvider.notifier)
              .requestOverride(reason: 'First tap');
          expect(session1.id, isNotNull);

          // Rapid immediate second tap while first is active MUST fail
          expect(
            () => container
                .read(overrideUiControllerProvider.notifier)
                .requestOverride(reason: 'Rapid second tap'),
            throwsException,
          );

          // End the first override
          await container
              .read(overrideUiControllerProvider.notifier)
              .cancelActiveOverride();

          // Second override request succeeds
          final session2 = await container
              .read(overrideUiControllerProvider.notifier)
              .requestOverride(reason: 'Second valid tap');
          expect(session2.id, isNotNull);

          // End second override
          await container
              .read(overrideUiControllerProvider.notifier)
              .cancelActiveOverride();

          // Third attempt MUST fail due to quota exhaustion (max 2/day)
          expect(
            () => container
                .read(overrideUiControllerProvider.notifier)
                .requestOverride(reason: 'Third attempt after 2 used'),
            throwsException,
          );

          final dayRecords = await overrideRepository.getOverridesForDay(
            dayKey,
          );
          expect(dayRecords.length, equals(2));
        } finally {
          container.dispose();
        }
      },
    );
  });
}
