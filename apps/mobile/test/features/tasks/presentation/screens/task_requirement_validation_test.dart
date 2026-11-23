import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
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
        restrictedApps: const ['com.whatsapp'],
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
    mockScheduleRepo = MockScheduleRepository();
    mockCapabilityService = MockPlatformCapabilityService();

    when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);
    when(() => mockRepository.createTask(any())).thenAnswer((_) async {});
    when(() => mockRepository.updateTask(any())).thenAnswer((_) async {});

    when(() => mockCapabilityService.getInstalledApplications()).thenAnswer(
      (_) async => const [
        {'packageName': 'com.whatsapp', 'appName': 'WhatsApp'},
        {'packageName': 'com.instagram.android', 'appName': 'Instagram'},
        {'packageName': 'com.google.android.youtube', 'appName': 'YouTube'},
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
            name: '1 2026-11-11',
            dateKey: '2026-11-11',
            startTime: '08:00',
            endTime: '17:00',
            recurrenceRules: [1, 2, 3, 4, 5],
            timezonePolicy: 'UTC',
          ),
        );
  });

  Widget buildSubject({
    String? taskId,
    ThemeData? theme,
    List<TaskEntity> seededTasks = const [],
  }) {
    if (seededTasks.isNotEmpty) {
      when(() => mockRepository.getAllTasks())
          .thenAnswer((_) async => seededTasks);
    }
    return ProviderScope(
      overrides: [
        taskRepositoryProvider.overrideWithValue(mockRepository),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
      ],
      child: MaterialApp(
        theme: theme ?? ThemeData.dark(useMaterial3: true),
        home: TaskFormScreen(taskId: taskId),
      ),
    );
  }

  Future<void> selectApps(
    WidgetTester tester,
    List<String> packageNames,
  ) async {
    await tester.ensureVisible(
      find.byKey(const Key('select_restricted_apps_button')),
    );
    await tester.tap(find.byKey(const Key('select_restricted_apps_button')));
    await tester.pumpAndSettle();

    for (final pkg in packageNames) {
      await tester.tap(find.byKey(Key('app_item_checkbox_$pkg')));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const Key('app_selector_done_button')));
    await tester.pumpAndSettle();
  }

  group('TaskEntity Requirement Validation Domain Tests', () {
    test(
      'hasValidRequirements rejects empty/zero/whitespace configurations',
      () {
        expect(
          TaskEntity.hasValidRequirements(restrictedApps: const []),
          isFalse,
        );
        expect(
          TaskEntity.hasValidRequirements(
            restrictedApps: const ['   '],
            targetSteps: 0,
          ),
          isFalse,
        );
        expect(
          TaskEntity.hasValidRequirements(
            restrictedApps: const [],
            targetSteps: -100,
          ),
          isFalse,
        );
        expect(
          TaskEntity.hasValidRequirements(
            restrictedApps: const [],
            targetSteps: null,
            movementConfig: null,
          ),
          isFalse,
        );
      },
    );

    test(
      'hasValidRequirements accepts restricted apps, movement steps, or both',
      () {
        expect(
          TaskEntity.hasValidRequirements(
            restrictedApps: const ['com.whatsapp'],
          ),
          isTrue,
        );
        expect(
          TaskEntity.hasValidRequirements(
            restrictedApps: const [],
            targetSteps: 2500,
          ),
          isTrue,
        );
        expect(
          TaskEntity.hasValidRequirements(
            restrictedApps: const [],
            targetSteps: null,
            movementConfig: const MovementTaskConfiguration(targetSteps: 1800),
          ),
          isTrue,
        );
        expect(
          TaskEntity.hasValidRequirements(
            restrictedApps: const ['com.instagram.android'],
            targetSteps: 4000,
          ),
          isTrue,
        );
      },
    );
  });

  group('TaskFormScreen Task Requirement Validation Tests', () {
    testWidgets(
      'Test 1 - Empty Task: rejects save with clear message across time/app/movement tabs and blank/zero steps',
      (tester) async {
        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Passive Empty Task',
        );
        await tester.enterText(
          find.byKey(const Key('task_description_input')),
          'Just tracking time without enforcement',
        );

        // 1a. Default Time tab with no apps and no steps
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(
          find.byKey(const Key('task_requirement_validation_banner')),
          findsOneWidget,
        );
        expect(find.text('Add a task requirement'), findsOneWidget);
        expect(
          find.text(
            'Choose at least one app to restrict, set a movement goal, or use both before creating your task.',
          ),
          findsOneWidget,
        );
        verifyNever(() => mockRepository.createTask(any()));

        // 1b. Switch to App tab without picking apps -> still blocked
        await tester.ensureVisible(find.byKey(const Key('task_type_selector')));
        await tester.tap(find.text('App'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Add a task requirement'), findsOneWidget);
        verifyNever(() => mockRepository.createTask(any()));

        // 1c. Switch to Move tab with 0 steps and no apps -> still blocked (not defaulted to 2000)
        await tester.ensureVisible(find.byKey(const Key('task_type_selector')));
        await tester.tap(find.text('Move'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_target_steps_input')),
          '0',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Add a task requirement'), findsOneWidget);
        verifyNever(() => mockRepository.createTask(any()));
      },
    );

    testWidgets(
      'Test 2 - Restricted Apps Only: saves successfully with blank target steps',
      (tester) async {
        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Social Media Detox',
        );
        await tester.tap(find.text('App'));
        await tester.pumpAndSettle();

        await selectApps(tester, ['com.whatsapp']);

        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'Social Media Detox')
                  .having((t) => t.taskType, 'taskType', TaskType.application)
                  .having((t) => t.restrictedApps, 'restrictedApps', [
                    'com.whatsapp',
                  ])
                  .having((t) => t.targetSteps, 'targetSteps', isNull),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'Test 3 - Movement Only: saves successfully with 2500 target steps and no restricted apps',
      (tester) async {
        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Morning Walk',
        );
        await tester.tap(find.text('Move'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_target_steps_input')),
          '2500',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'Morning Walk')
                  .having((t) => t.taskType, 'taskType', TaskType.movement)
                  .having((t) => t.restrictedApps, 'restrictedApps', isEmpty)
                  .having((t) => t.targetSteps, 'targetSteps', 2500),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'Test 4 - Combined Task: saves successfully with restricted apps and 4000 target steps',
      (tester) async {
        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Earned Social Walk',
        );
        await tester.tap(find.text('Move'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_target_steps_input')),
          '4000',
        );
        await tester.pumpAndSettle();

        await selectApps(tester, [
          'com.instagram.android',
          'com.google.android.youtube',
        ]);

        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'Earned Social Walk')
                  .having((t) => t.taskType, 'taskType', TaskType.movement)
                  .having(
                    (t) => t.restrictedApps,
                    'restrictedApps',
                    unorderedEquals([
                      'com.instagram.android',
                      'com.google.android.youtube',
                    ]),
                  )
                  .having((t) => t.targetSteps, 'targetSteps', 4000),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'Test 5 - Editing Into Invalid State: removing all restricted apps and clearing movement goal blocks save',
      (tester) async {
        final futureDate = DateTime.now().add(const Duration(days: 2));
        final futureDateKey =
            '${futureDate.year.toString().padLeft(4, '0')}-${futureDate.month.toString().padLeft(2, '0')}-${futureDate.day.toString().padLeft(2, '0')}';

        final existingTask = TaskEntity(
          id: 'edit-valid-1',
          dateKey: futureDateKey,
          title: 'Afternoon Sprint',
          description: 'Walk before unlocking apps',
          taskType: TaskType.movement,
          restrictedApps: const ['com.whatsapp'],
          targetSteps: 3000,
          movementConfig: const MovementTaskConfiguration(targetSteps: 3000),
          createdAt: DateTime.utc(2026, 11, 1),
          updatedAt: DateTime.utc(2026, 11, 1),
        );

        when(() => mockRepository.getTaskById('edit-valid-1'))
            .thenAnswer((_) async => existingTask);

        await tester.pumpWidget(
          buildSubject(taskId: 'edit-valid-1', seededTasks: [existingTask]),
        );
        await tester.pumpAndSettle();

        // Remove restricted app chip
        final chipFinder = find.byKey(
          const Key('restricted_app_chip_com.whatsapp'),
        );
        expect(chipFinder, findsOneWidget);
        await tester.ensureVisible(chipFinder);
        await tester.tap(
          find.descendant(of: chipFinder, matching: find.byIcon(Icons.close)),
        );
        await tester.pumpAndSettle();

        // Clear movement goal
        final stepsInput = find.byKey(const Key('task_target_steps_input'));
        await tester.ensureVisible(stepsInput);
        await tester.enterText(stepsInput, '');
        await tester.pumpAndSettle();

        // Attempt save
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Add a task requirement'), findsOneWidget);
        expect(
          find.text(
            'Choose at least one app to restrict, set a movement goal, or use both before creating your task.',
          ),
          findsOneWidget,
        );
        verifyNever(() => mockRepository.updateTask(any()));

        // Restoring either requirement clears banner on save and succeeds
        await tester.ensureVisible(stepsInput);
        await tester.enterText(stepsInput, '3500');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('task_requirement_validation_banner')),
          findsNothing,
        );

        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        verify(
          () => mockRepository.updateTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.id, 'id', 'edit-valid-1')
                  .having((t) => t.targetSteps, 'targetSteps', 3500)
                  .having((t) => t.restrictedApps, 'restrictedApps', isEmpty),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'Validation banner respects theme accent color and renders without overflow on narrow screens',
      (tester) async {
        tester.view.physicalSize = const Size(320 * 2.0, 640 * 2.0);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const customAccent = Color(0xFF00E5FF);
        final customTheme = ThemeData.from(
          colorScheme: ColorScheme.fromSeed(
            seedColor: customAccent,
            brightness: Brightness.dark,
          ).copyWith(primary: customAccent),
        );

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.4),
            ),
            child: buildSubject(theme: customTheme),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Narrow Viewport Task',
        );
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final bannerFinder = find.byKey(
          const Key('task_requirement_validation_banner'),
        );
        expect(bannerFinder, findsOneWidget);
        expect(find.text('Add a task requirement'), findsOneWidget);

        final iconWidget = tester.widget<Icon>(
          find.descendant(
            of: bannerFinder,
            matching: find.byIcon(Icons.rule_folder_outlined),
          ),
        );
        expect(iconWidget.color, equals(customAccent));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
