import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/logging/app_logger.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/method_channel_capability_service.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/presentation/controllers/task_list_controller.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/main.dart';

import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mocktail/mocktail.dart';

import 'fixtures/task_fixtures.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class _BeforeSevenAmTimeService implements TimeService {
  @override
  DateTime now() => DateTime(2026, 11, 12, 6, 30);

  @override
  String currentTimeZone() => 'UTC';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 3 End-to-End Foundation Integration Tests', () {
    late AppDatabase testDb;
    late LocalTaskRepositoryImpl taskRepository;

    setUp(() async {
      testDb = AppDatabase(NativeDatabase.memory());
      taskRepository = LocalTaskRepositoryImpl(testDb);
      await PreferencesRepositoryImpl(testDb).setOnboardingCompleted(true);
    });

    tearDown(() async {
      await testDb.close();
    });

    test('1, 2 & 3: Database initializes, saves record, and retrieves record via repository', () async {
      // 1. Database initializes
      final initialTasks = await testDb.select(testDb.localTasks).get();
      expect(initialTasks, isEmpty);

      // 2. Repository saves a record
      final task = TaskFixtures.standardTask(
        id: 'e2e-task-1',
        title: 'E2E Architecture Verification',
      );
      await taskRepository.createTask(task);

      // 3. Repository retrieves the record
      final retrieved = await taskRepository.getTaskById('e2e-task-1');
      expect(retrieved.id, equals('e2e-task-1'));
      expect(retrieved.title, equals('E2E Architecture Verification'));
      expect(retrieved.taskType, equals(TaskType.time));

      final all = await taskRepository.getAllTasks();
      expect(all.length, equals(1));
      expect(all.first.id, equals('e2e-task-1'));
    });

    test('4: State controller receives repository data and transitions state to AsyncData', () async {
      // Pre-populate repository with a task
      final task = TaskFixtures.standardTask(id: 'state-flow-task-1');
      await taskRepository.createTask(task);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          taskRepositoryProvider.overrideWithValue(taskRepository),
        ],
      );
      addTearDown(container.dispose);

      // Controller loads tasks and transitions to AsyncData
      final initialAsync = await container.read(
        taskListControllerProvider.future,
      );
      expect(initialAsync.length, equals(1));
      expect(initialAsync.first.id, equals('state-flow-task-1'));

      final stateValue = container.read(taskListControllerProvider);
      expect(stateValue, isA<AsyncData<List<TaskEntity>>>());

      // Add task via controller and verify reactive update
      await container
          .read(taskListControllerProvider.notifier)
          .addTask(
            'Reactive Task',
            'Tested via notifier',
            TaskType.movement,
            targetSteps: 1500,
          );

      final updatedList = container.read(taskListControllerProvider).value!;
      expect(updatedList.length, equals(2));
      expect(updatedList.any((t) => t.title == 'Reactive Task'), isTrue);
    });

    test('5: Platform interface explicitly queries native boundary and maps CapabilityStatus', () async {
      const channel = MethodChannel('com.okoasem/platform_capabilities');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      // Mock channel returning SUPPORTED
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'checkCapabilityAvailability') {
          final cap = call.arguments['capabilityName'];
          return cap == 'ACCESSIBILITY_SERVICE' ? 'SUPPORTED' : 'UNSUPPORTED';
        }
        return null;
      });

      final service = MethodChannelCapabilityService();

      final accessibilityStatus = await service.checkCapabilityAvailability(
        'ACCESSIBILITY_SERVICE',
      );
      expect(accessibilityStatus, equals(CapabilityStatus.supported));

      final unknownStatus = await service.checkCapabilityAvailability(
        'BIOMETRIC_LOCK',
      );
      expect(unknownStatus, equals(CapabilityStatus.unsupported));

      messenger.setMockMethodCallHandler(channel, null);
    });

    test('6: Secure AppLogger cleanly processes simulated failure without crashing', () {
      final logs = <String>[];
      final logger = AppLogger(printer: (msg) => logs.add(msg));

      const failure = DatabaseFailure(
        'Simulated E2E SQLite failure for testing recovery',
        'SQLITE_READONLY',
      );

      logger.error(
        'Encountered database failure during operation',
        failure.message,
        StackTrace.current,
      );

      expect(logs.length, equals(1));
      expect(logs.first, contains('[ERROR]'));
      expect(logs.first, contains('Simulated E2E SQLite failure'));
      expect(logs.first, contains('Stack Trace (top 5 frames):'));
    });

    testWidgets(
      '7: End-to-End Widget flow renders UI, triggers platform check, and adds task via dialog',
      (tester) async {
        const channel = MethodChannel('com.okoasem/platform_capabilities');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

        messenger.setMockMethodCallHandler(
          channel,
          (call) async => 'SUPPORTED',
        );
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        final mockAuthRepo = MockAuthRepository();
        when(() => mockAuthRepo.getCurrentUser()).thenAnswer(
          (_) async => const Result.success(
            UserEntity(
              id: 'test-user',
              email: 'student@okoasem.org',
              displayName: 'Student',
            ),
          ),
        );

        // Pump the complete app with in-memory database
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(testDb),
              taskRepositoryProvider.overrideWithValue(taskRepository),
              authRepositoryProvider.overrideWithValue(mockAuthRepo),
              timeServiceProvider.overrideWithValue(
                _BeforeSevenAmTimeService(),
              ),
            ],
            child: const OkoaSemApp(),
          ),
        );

        // Initial loading pump
        await tester.pumpAndSettle();

        // Navigate to diagnostics to verify Phase 3 Integration Foundation
        GoRouter.of(tester.element(find.byType(HomeScreen))).go('/diagnostics');
        await tester.pumpAndSettle();

        // 1. Verify app title and empty state text
        expect(find.text('OKOA SEM — Phase 3 Foundation'), findsOneWidget);
        expect(
          find.text('No tasks in SQLite database.\nTap + to add one.'),
          findsOneWidget,
        );

        // 2. Check Platform capability via UI button
        final checkBtn = find.byKey(const Key('check_platform_button'));
        expect(checkBtn, findsOneWidget);
        await tester.tap(checkBtn);
        await tester.pumpAndSettle();

        expect(find.text('Capability: SUPPORTED'), findsOneWidget);
        expect(find.text('Accessibility Service: SUPPORTED'), findsOneWidget);

        // 3. Trigger simulated error via UI button
        final failureBtn = find.byKey(const Key('trigger_failure_button'));
        expect(failureBtn, findsOneWidget);
        await tester.tap(failureBtn);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Handled Failure: Deliberate test failure: disk write failure simulated.',
          ),
          findsOneWidget,
        );

        // 4. Add task via FloatingActionButton & Dialog
        final fab = find.byKey(const Key('add_task_fab'));
        await tester.tap(fab);
        await tester.pumpAndSettle();

        // Enter task info
        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'End-to-End Verified Task',
        );
        await tester.enterText(
          find.byKey(const Key('task_description_input')),
          'Fully persistent task through Riverpod and Drift',
        );

        // Tap Save in Dialog
        await tester.tap(find.byKey(const Key('dialog_save_task_button')));
        await tester.pumpAndSettle();

        // 5. Verify that the task is rendered in the ListView
        expect(find.byWidgetPredicate((w) => w is Text && w.data == 'End-to-End Verified Task'), findsOneWidget);
        expect(
          find.text('Fully persistent task through Riverpod and Drift (time)'),
          findsOneWidget,
        );

        // 6. Verify underlying SQLite DB also contains the new task
        final persistedTasks = await taskRepository.getAllTasks();
        expect(persistedTasks.length, equals(1));
        expect(persistedTasks.first.title, equals('End-to-End Verified Task'));
      },
    );
  });
}
