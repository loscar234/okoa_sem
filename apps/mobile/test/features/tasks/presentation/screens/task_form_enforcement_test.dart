import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/tasks/presentation/screens/task_form_screen.dart';

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockTaskRepository mockRepository;
  late MockScheduleRepository mockScheduleRepo;
  late MockPlatformCapabilityService mockCapabilityService;

  setUpAll(() {
    registerFallbackValue(
      TaskEntity(
        id: 'fallback-id',
        title: 'fallback',
        description: 'fallback',
        taskType: TaskType.time,
        isArchived: false,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    registerFallbackValue(
      ScheduleOccurrenceEntity(
        id: 'fallback-occ',
        templateId: 'test-folder-1',
        scheduledDate: DateTime.utc(2026, 1, 1),
        status: 'pending',
      ),
    );
  });

  setUp(() {
    mockRepository = MockTaskRepository();
    when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);
    when(() => mockRepository.createTask(any())).thenAnswer((_) async {});
    when(() => mockRepository.updateTask(any())).thenAnswer((_) async {});

    mockScheduleRepo = MockScheduleRepository();
    mockCapabilityService = MockPlatformCapabilityService();
    when(() => mockCapabilityService.getInstalledApplications()).thenAnswer(
      (_) async => const [
        {'packageName': 'com.whatsapp', 'appName': 'WhatsApp'},
        {'packageName': 'com.zhiliaoapp.musically', 'appName': 'TikTok'},
      ],
    );
    when(() => mockScheduleRepo.batchInsertOccurrences(any()))
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getAllTemplates()).thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getOccurrencesForDate(any()))
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getActiveOccurrencesAt(any()))
        .thenAnswer((_) async => []);
    when(
      () =>
          mockScheduleRepo.deletePendingFutureOccurrencesForTask(any(), any()),
    ).thenAnswer((_) async {});
    when(() => mockScheduleRepo.getOrCreateDailyScheduleTemplate(any()))
        .thenAnswer(
          (_) async => const ScheduleTemplateEntity(
            id: 'test-folder-1',
            name: '1 2026-11-03',
            dateKey: '2026-11-03',
            startTime: '08:00',
            endTime: '17:00',
            recurrenceRules: [1, 2, 3, 4, 5],
            timezonePolicy: 'UTC',
          ),
        );
  });

  Widget buildTaskFormScreen({String? taskId}) {
    return ProviderScope(
      overrides: [
        taskRepositoryProvider.overrideWithValue(mockRepository),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
      ],
      child: MaterialApp(home: TaskFormScreen(taskId: taskId)),
    );
  }

  group('TaskFormScreen Advanced Enforcement UI Tests', () {
    testWidgets(
      'Time type displays start time, duration, and calculated end time',
      (tester) async {
        await tester.pumpWidget(buildTaskFormScreen());
        await tester.pumpAndSettle();

        // Enter task title
        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Study Operating Systems',
        );

        // Select 'Time' type
        await tester.tap(find.text('Time'));
        await tester.pumpAndSettle();

        // Verify Time enforcement UI elements are present
        expect(
          find.byKey(const Key('task_start_time_selector')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('task_duration_input')), findsOneWidget);
        expect(find.byKey(const Key('task_end_time_display')), findsOneWidget);

        // Enter duration of 60 minutes
        await tester.enterText(
          find.byKey(const Key('task_duration_input')),
          '60',
        );
        await tester.pumpAndSettle();

        // Initial start time is default (09:00 AM) -> End time should be 10:00 AM
        expect(find.text('End Time: 10:00 AM'), findsOneWidget);

        // Change duration to 90 minutes
        await tester.enterText(
          find.byKey(const Key('task_duration_input')),
          '90',
        );
        await tester.pumpAndSettle();

        // End time updates reactively to 10:30 AM
        expect(find.text('End Time: 10:30 AM'), findsOneWidget);

        // Add at least one restricted app so the Time task has actionable enforcement
        await tester.ensureVisible(
          find.byKey(const Key('select_restricted_apps_button')),
        );
        await tester.tap(
          find.byKey(const Key('select_restricted_apps_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('app_item_checkbox_com.whatsapp')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('app_selector_done_button')));
        await tester.pumpAndSettle();

        // Save task
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Verify repository received task with startTime, durationMinutes, and restrictedApps
        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'Study Operating Systems')
                  .having((t) => t.taskType, 'taskType', TaskType.time)
                  .having((t) => t.startTime, 'startTime', '09:00')
                  .having((t) => t.durationMinutes, 'durationMinutes', 90)
                  .having((t) => t.restrictedApps, 'restrictedApps', [
                    'com.whatsapp',
                  ]),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'Movement type displays target steps, estimated distance, and time schedule toggle',
      (tester) async {
        await tester.pumpWidget(buildTaskFormScreen());
        await tester.pumpAndSettle();

        // Enter title
        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Morning Campus Walk',
        );

        // Select 'Move' type
        await tester.tap(find.text('Move'));
        await tester.pumpAndSettle();

        // Verify Movement UI elements are present
        expect(
          find.byKey(const Key('task_target_steps_input')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('task_estimated_distance_display')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('enforce_with_time_toggle')),
          findsOneWidget,
        );

        // Enter 2000 steps
        await tester.enterText(
          find.byKey(const Key('task_target_steps_input')),
          '2000',
        );
        await tester.pumpAndSettle();

        // Estimated distance: (2000 * 0.762) / 1000 = 1.524 km -> 1.52 km
        expect(find.text('Estimated Distance: 1.52 km'), findsOneWidget);

        // Enter 5000 steps
        await tester.enterText(
          find.byKey(const Key('task_target_steps_input')),
          '5000',
        );
        await tester.pumpAndSettle();

        // Estimated distance: (5000 * 0.762) / 1000 = 3.81 km
        expect(find.text('Estimated Distance: 3.81 km'), findsOneWidget);

        // By default, time fields should not be visible when toggle is false
        expect(find.byKey(const Key('task_start_time_selector')), findsNothing);

        // Toggle 'Enforce with Time Schedule' to ON
        await tester.ensureVisible(
          find.byKey(const Key('enforce_with_time_toggle')),
        );
        await tester.tap(find.byKey(const Key('enforce_with_time_toggle')));
        await tester.pumpAndSettle();

        // Time fields should now be visible
        expect(
          find.byKey(const Key('task_start_time_selector')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('task_duration_input')), findsOneWidget);
        expect(find.byKey(const Key('task_end_time_display')), findsOneWidget);

        // Enter duration 45 minutes
        await tester.enterText(
          find.byKey(const Key('task_duration_input')),
          '45',
        );
        await tester.pumpAndSettle();

        // Initial start time is 09:00 AM -> End time should be 09:45 AM
        expect(find.text('End Time: 09:45 AM'), findsOneWidget);

        // Save task
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Verify repository received task with movement and time parameters
        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'Morning Campus Walk')
                  .having((t) => t.taskType, 'taskType', TaskType.movement)
                  .having((t) => t.targetSteps, 'targetSteps', 5000)
                  .having((t) => t.enforceWithTime, 'enforceWithTime', true)
                  .having((t) => t.startTime, 'startTime', '09:00')
                  .having((t) => t.durationMinutes, 'durationMinutes', 45)
                  .having((t) => t.movementConfig, 'movementConfig', isNotNull),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'Application type displays restricted apps and time enforcement fields, saving both',
      (tester) async {
        await tester.pumpWidget(buildTaskFormScreen());
        await tester.pumpAndSettle();

        // Enter title
        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Deep Study Session',
        );

        // Select 'App' type
        await tester.tap(find.text('App'));
        await tester.pumpAndSettle();

        // Verify Restricted Apps and Time Enforcement UI elements are both present
        expect(find.text('Restricted Applications'), findsOneWidget);
        expect(find.text('Enforcement Time Schedule'), findsOneWidget);
        expect(
          find.byKey(const Key('task_start_time_selector')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('task_duration_input')), findsOneWidget);
        expect(find.byKey(const Key('task_end_time_display')), findsOneWidget);

        // Enter duration 60 minutes
        await tester.ensureVisible(
          find.byKey(const Key('task_duration_input')),
        );
        await tester.enterText(
          find.byKey(const Key('task_duration_input')),
          '60',
        );
        await tester.pumpAndSettle();

        // Select at least one restricted application
        await tester.ensureVisible(
          find.byKey(const Key('select_restricted_apps_button')),
        );
        await tester.tap(
          find.byKey(const Key('select_restricted_apps_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('app_item_checkbox_com.zhiliaoapp.musically')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('app_selector_done_button')));
        await tester.pumpAndSettle();

        // Save task
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Verify repository received task with application type, restrictedApps, startTime and durationMinutes
        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'Deep Study Session')
                  .having((t) => t.taskType, 'taskType', TaskType.application)
                  .having((t) => t.restrictedApps, 'restrictedApps', [
                    'com.zhiliaoapp.musically',
                  ])
                  .having((t) => t.startTime, 'startTime', '09:00')
                  .having((t) => t.durationMinutes, 'durationMinutes', 60),
            ),
          ),
        ).called(1);
      },
    );
  });
}
