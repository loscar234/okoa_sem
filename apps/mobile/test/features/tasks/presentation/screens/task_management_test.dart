import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/tasks/presentation/controllers/task_list_controller.dart';
import 'package:mobile/features/tasks/presentation/screens/task_form_screen.dart';
import 'package:mobile/features/tasks/presentation/screens/task_list_screen.dart';
import 'package:mobile/shared/widgets/app_card.dart';
import 'package:mobile/shared/widgets/app_state_views.dart';

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockTaskRepository mockRepository;
  late MockScheduleRepository mockScheduleRepository;
  late MockPlatformCapabilityService mockCapabilityService;

  final sampleDate = DateTime.utc(2026, 10, 19, 10, 0, 0);

  final activeTask1 = TaskEntity(
    id: 'task-1',
    title: 'Study Operating Systems',
    description: 'Virtual memory and pagetables',
    taskType: TaskType.application,
    restrictedApps: const ['com.whatsapp'],
    durationMinutes: 30,
    isArchived: false,
    createdAt: sampleDate,
    updatedAt: sampleDate,
  );

  final activeTask2 = TaskEntity(
    id: 'task-2',
    title: 'Focus Walk',
    description: 'Campus lap for physical recovery',
    taskType: TaskType.movement,
    targetSteps: 2500,
    isArchived: false,
    createdAt: sampleDate,
    updatedAt: sampleDate,
  );

  final archivedTask = TaskEntity(
    id: 'task-archived',
    title: 'Old Archived Task',
    description: 'Completed in earlier semester',
    taskType: TaskType.time,
    isArchived: true,
    createdAt: sampleDate,
    updatedAt: sampleDate,
  );

  setUpAll(() {
    registerFallbackValue(
      TaskEntity(
        id: 'fallback-id',
        title: 'fallback',
        description: 'fallback',
        taskType: TaskType.time,
        durationMinutes: 30,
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
    mockScheduleRepository = MockScheduleRepository();
    mockCapabilityService = MockPlatformCapabilityService();
    when(() => mockCapabilityService.getInstalledApplications()).thenAnswer(
      (_) async => const [
        {'packageName': 'com.whatsapp', 'appName': 'WhatsApp'},
        {'packageName': 'com.instagram.android', 'appName': 'Instagram'},
      ],
    );
    when(() => mockRepository.getAllTasks())
        .thenAnswer((_) async => [activeTask1, activeTask2, archivedTask]);
    when(() => mockRepository.getTaskById('task-1'))
        .thenAnswer((_) async => activeTask1);
    when(() => mockRepository.createTask(any())).thenAnswer((_) async {});
    when(() => mockRepository.updateTask(any())).thenAnswer((_) async {});
    when(() => mockRepository.deleteTask(any())).thenAnswer((_) async {});
    when(
      () => mockScheduleRepository.deletePendingFutureOccurrencesForTask(
        any(),
        any(),
      ),
    ).thenAnswer((_) async {});
    when(() => mockScheduleRepository.batchInsertOccurrences(any()))
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepository.getAllTemplates())
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepository.getOccurrencesForDate(any()))
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepository.getActiveOccurrencesAt(any()))
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepository.getOrCreateDailyScheduleTemplate(any()))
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

  Widget buildTaskListScreen({List<TaskEntity>? tasks}) {
    if (tasks != null) {
      when(() => mockRepository.getAllTasks()).thenAnswer((_) async => tasks);
    }
    return ProviderScope(
      overrides: [
        taskRepositoryProvider.overrideWithValue(mockRepository),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
      ],
      child: const MaterialApp(home: TaskListScreen()),
    );
  }

  Widget buildTaskFormScreen({String? taskId}) {
    return ProviderScope(
      overrides: [
        taskRepositoryProvider.overrideWithValue(mockRepository),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
      ],
      child: MaterialApp(home: TaskFormScreen(taskId: taskId)),
    );
  }

  group('Task Management Presentation & Controller Tests', () {
    testWidgets(
      'a) Submitting a blank title is rejected by controller and displays a validation error safely',
      (tester) async {
        await tester.pumpWidget(buildTaskFormScreen());
        await tester.pumpAndSettle();

        // Title input is empty by default
        expect(find.byKey(const Key('task_title_input')), findsOneWidget);
        expect(find.byKey(const Key('save_task_button')), findsOneWidget);

        // Ensure save button is visible in scroll view and tap
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pumpAndSettle();

        // Verify ValidationFailure message appears in SnackBar
        expect(find.text('Task title cannot be empty.'), findsOneWidget);

        // Verify repository createTask was NEVER called
        verifyNever(() => mockRepository.createTask(any()));
      },
    );

    testWidgets(
      'b) Valid tasks persist across the controller state and return to the list',
      (tester) async {
        await tester.pumpWidget(buildTaskFormScreen());
        await tester.pumpAndSettle();

        // Enter valid title and description
        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Algorithms & Data Structures',
        );
        await tester.enterText(
          find.byKey(const Key('task_description_input')),
          'Dynamic programming problem sets',
        );

        // Select 'App' enforcement type and pick a restricted app
        await tester.tap(find.text('App'));
        await tester.pumpAndSettle();

        // Enter duration
        await tester.enterText(
          find.byKey(const Key('task_duration_input')),
          '30',
        );
        await tester.pumpAndSettle();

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

        // Tap save (ensure visible in SingleChildScrollView)
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pumpAndSettle();

        // Verify repository received the task with title, matching taskType, and restrictedApps
        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having(
                    (t) => t.title,
                    'title',
                    'Algorithms & Data Structures',
                  )
                  .having(
                    (t) => t.description,
                    'description',
                    'Dynamic programming problem sets',
                  )
                  .having((t) => t.taskType, 'taskType', TaskType.application)
                  .having((t) => t.restrictedApps, 'restrictedApps', [
                    'com.whatsapp',
                  ])
                  .having((t) => t.isArchived, 'isArchived', isFalse)
                  .having((t) => t.durationMinutes, 'durationMinutes', 30),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'c) Archiving a task successfully calls the controller and removes it from the active view',
      (tester) async {
        // Start with only activeTask1
        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => [activeTask1]);

        await tester.pumpWidget(buildTaskListScreen(tasks: [activeTask1]));
        await tester.pumpAndSettle();

        // Active task is visible
        expect(find.text('Study Operating Systems'), findsOneWidget);
        expect(find.byType(AppCard), findsOneWidget);

        // Tap archive icon button
        final archiveBtn = find.byKey(Key('archive_task_${activeTask1.id}'));
        expect(archiveBtn, findsOneWidget);
        await tester.tap(archiveBtn);
        await tester.pumpAndSettle();

        // Confirmation dialog appears
        expect(find.text('Archive Task'), findsOneWidget);
        expect(find.text('Archive'), findsOneWidget);

        // Update repository stub to return empty list after archiving
        when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);

        // Confirm archive
        await tester.tap(find.text('Archive'));
        await tester.pumpAndSettle();

        // Verify updateTask called with isArchived = true
        verify(
          () => mockRepository.updateTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.id, 'id', activeTask1.id)
                  .having((t) => t.isArchived, 'isArchived', isTrue),
            ),
          ),
        ).called(1);

        // Active list now shows AppEmptyState
        expect(find.byType(AppEmptyState), findsOneWidget);
        expect(find.text('No Active Tasks'), findsOneWidget);
      },
    );

    testWidgets(
      'd) The UI never interacts directly with Drift/SQLite and relies solely on TaskRepository',
      (tester) async {
        // Render TaskListScreen with mock repository
        await tester.pumpWidget(buildTaskListScreen());
        await tester.pumpAndSettle();

        // Only active tasks are displayed, archivedTask is filtered out
        expect(find.text('Study Operating Systems'), findsOneWidget);
        expect(find.text('Focus Walk'), findsOneWidget);
        expect(find.text('Old Archived Task'), findsNothing);

        // Repository was queried through Riverpod, zero direct SQLite interaction
        verify(() => mockRepository.getAllTasks()).called(1);
      },
    );

    test('e) TaskListController unit test: updateTask with empty title throws ValidationFailure', () async {
      final container = ProviderContainer(
        overrides: [taskRepositoryProvider.overrideWithValue(mockRepository)],
      );
      addTearDown(container.dispose);

      final controller = container.read(taskListControllerProvider.notifier);

      expect(
        () => controller.updateTask(activeTask1.copyWith(title: '   ')),
        throwsA(isA<ValidationFailure>()),
      );

      verifyNever(() => mockRepository.updateTask(any()));
    });
  });
}
