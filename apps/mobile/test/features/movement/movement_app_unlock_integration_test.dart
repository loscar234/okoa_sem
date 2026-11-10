import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/repositories/override_repository.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/enforcement/presentation/screens/restriction_screen.dart';
import 'package:mobile/features/movement/data/movement_sensor_service.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
import 'package:mobile/features/movement/presentation/controllers/movement_tracking_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/presentation/screens/task_form_screen.dart';

class _MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class _MockMovementSensorService extends Mock
    implements MovementSensorService {}

class _MockOverrideRepository extends Mock implements OverrideRepository {}

class _MockPreferencesRepository extends Mock
    implements PreferencesRepository {}

class _FixedTimeService implements TimeService {
  final DateTime fixedNow;
  _FixedTimeService(this.fixedNow);

  @override
  DateTime now() => fixedNow;

  @override
  String currentTimeZone() => 'UTC';
}

class _HealthyEnforcementHealthController extends EnforcementHealthController {
  @override
  Future<EnforcementHealth> build() async => EnforcementHealth.enabled;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Movement-Based App Unlock & Native Enforcement Integration Tests', () {
    late AppDatabase db;
    late _MockEnforcementPlatformService mockPlatformService;
    late _MockMovementSensorService mockSensorService;
    late _MockOverrideRepository mockOverrideRepo;
    late _MockPreferencesRepository mockPrefs;
    late StreamController<MovementNativeStateSnapshot> nativeStateStreamCtrl;
    late StreamController<int> rawStepStreamCtrl;
    MovementNativeStateSnapshot? currentNativeSnapshot;

    final now = DateTime.utc(2026, 11, 10, 10, 30);

    setUpAll(() {
      registerFallbackValue(
        TaskEntity(
          id: 'fallback-task',
          title: 'Fallback',
          description: '',
          taskType: TaskType.time,
          createdAt: now,
          updatedAt: now,
        ),
      );
      registerFallbackValue(DateTime.utc(2026, 11, 10));
    });

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      mockPlatformService = _MockEnforcementPlatformService();
      mockSensorService = _MockMovementSensorService();
      mockOverrideRepo = _MockOverrideRepository();
      mockPrefs = _MockPreferencesRepository();
      nativeStateStreamCtrl =
          StreamController<MovementNativeStateSnapshot>.broadcast();
      rawStepStreamCtrl = StreamController<int>.broadcast();
      currentNativeSnapshot = null;

      when(() => mockPlatformService.updateRestrictedPackages(any()))
          .thenAnswer((_) async {});
      when(() => mockPlatformService.setEnforcementActive(any()))
          .thenAnswer((_) async => true);
      when(
        () => mockPlatformService.syncScheduledTasksPolicy(
          tasksJson: any(named: 'tasksJson'),
          overrideExpiresAt: any(named: 'overrideExpiresAt'),
          activeTaskTitle: any(named: 'activeTaskTitle'),
          activeWindowEndEpochMs: any(named: 'activeWindowEndEpochMs'),
        ),
      ).thenAnswer((_) async {});
      when(() => mockPlatformService.appBlockedStream)
          .thenAnswer((_) => const Stream.empty());
      when(() => mockPlatformService.getLatestBlockedPackage())
          .thenAnswer((_) async => null);
      when(() => mockPlatformService.isAccessibilityServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isEnforcementActive())
          .thenAnswer((_) async => true);

      when(() => mockSensorService.isStepCounterAvailable())
          .thenAnswer((_) async => true);
      when(() => mockSensorService.hasPermission())
          .thenAnswer((_) async => true);
      when(() => mockSensorService.startTracking())
          .thenAnswer((_) async => true);
      when(() => mockSensorService.stopTracking())
          .thenAnswer((_) async => true);
      when(() => mockSensorService.getCurrentStepCount())
          .thenAnswer((_) async => 1000);
      when(() => mockSensorService.stepReadingsStream)
          .thenAnswer((_) => rawStepStreamCtrl.stream);
      when(() => mockSensorService.movementStateStream)
          .thenAnswer((_) => nativeStateStreamCtrl.stream);
      when(() => mockSensorService.getMovementState())
          .thenAnswer((_) async => currentNativeSnapshot);
      when(() => mockSensorService.acknowledgeMovementCompletion(any()))
          .thenAnswer((_) async => true);

      when(
        () => mockOverrideRepo.getActiveOverride(
          currentTime: any(named: 'currentTime'),
        ),
      ).thenAnswer((_) async => null);
      when(() => mockOverrideRepo.getOverridesForDay(any()))
          .thenAnswer((_) async => []);

      when(() => mockPrefs.getString(any())).thenAnswer((_) async => null);
      when(() => mockPrefs.setString(any(), any()))
          .thenAnswer((_) async => true);
    });

    tearDown(() async {
      await nativeStateStreamCtrl.close();
      await rawStepStreamCtrl.close();
      await db.close();
    });

    test('1. LocalTaskRepository persists Movement task with restrictedApps and targetSteps cleanly', () async {
      final repo = LocalTaskRepositoryImpl(db);
      final task = TaskEntity(
        id: 'move-repo-1',
        title: 'Walk to Unlock Socials',
        description: 'Movement-gated app unlock task',
        taskType: TaskType.movement,
        restrictedApps: const ['com.youtube.android', 'com.tiktok'],
        targetSteps: 3000,
        movementConfig: const MovementTaskConfiguration(targetSteps: 3000),
        startTime: '10:00',
        durationMinutes: 60,
        enforceWithTime: true,
        dateKey: '2026-11-10',
        createdAt: now,
        updatedAt: now,
      );

      await repo.createTask(task);
      final fetched = await repo.getTaskById('move-repo-1');

      expect(fetched.taskType, TaskType.movement);
      expect(fetched.targetSteps, 3000);
      expect(
        fetched.restrictedApps,
        equals(['com.youtube.android', 'com.tiktok']),
      );
      expect(fetched.hasAppRestrictions, isTrue);
      expect(fetched.hasMovementRequirement, isTrue);
      expect(fetched.isMovementGatedRestriction, isTrue);
    });

    testWidgets(
      '2. TaskFormScreen allows editing Movement tasks while retaining restrictedApps and saving both',
      (tester) async {
        final taskRepo = LocalTaskRepositoryImpl(db);
        final existingMovementTask = TaskEntity(
          id: 'move-form-1',
          title: 'Campus Cardio',
          description: 'Walk before YouTube',
          taskType: TaskType.movement,
          restrictedApps: const ['com.youtube.android'],
          targetSteps: 2500,
          movementConfig: const MovementTaskConfiguration(targetSteps: 2500),
          dateKey: '2026-11-10',
          createdAt: now,
          updatedAt: now,
        );
        await taskRepo.createTask(existingMovementTask);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              taskRepositoryProvider.overrideWithValue(taskRepo),
              timeServiceProvider.overrideWithValue(_FixedTimeService(now)),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              movementSensorServiceProvider.overrideWithValue(
                mockSensorService,
              ),
              overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
              preferencesRepositoryProvider.overrideWithValue(mockPrefs),
            ],
            child: const MaterialApp(
              home: TaskFormScreen(taskId: 'move-form-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Movement task displays Restricted Apps selector and retains preselected chip
        expect(
          find.byKey(const Key('select_restricted_apps_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('restricted_app_chip_com.youtube.android')),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pumpAndSettle();

        final saved = await taskRepo.getTaskById('move-form-1');
        expect(saved.taskType, TaskType.movement);
        expect(saved.targetSteps, 2500);
        expect(saved.restrictedApps, equals(['com.youtube.android']));
      },
    );

    testWidgets(
      '3. RestrictionScreen renders real-time steps, distance, and transitions across stationary/verifying/moving/sensorUnavailable',
      (tester) async {
        final taskRepo = LocalTaskRepositoryImpl(db);
        final movementTask = TaskEntity(
          id: 'move-wall-1',
          title: 'Morning Walk',
          description: 'Reach 3000 steps to complete goal',
          taskType: TaskType.movement,
          restrictedApps: const ['com.youtube.android'],
          targetSteps: 3000,
          movementConfig: const MovementTaskConfiguration(targetSteps: 3000),
          startTime: '10:00',
          durationMinutes: 60,
          dateKey: '2026-11-10',
          createdAt: now,
          updatedAt: now,
        );
        await taskRepo.createTask(movementTask);

        currentNativeSnapshot = const MovementNativeStateSnapshot(
          occurrenceId: 'occ-wall-1',
          taskId: 'move-wall-1',
          taskTitle: 'Morning Walk',
          accumulatedSteps: 1245,
          targetSteps: 3000,
          activityStatus: MovementActivityStatus.stationary,
          taskProgressStatus: MovementTaskProgressStatus.inProgress,
          isMoving: false,
          recentStepsInWindow: 0,
          stepsNeededToVerify: 12,
          sensorAvailable: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              taskRepositoryProvider.overrideWithValue(taskRepo),
              overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
              preferencesRepositoryProvider.overrideWithValue(mockPrefs),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              movementSensorServiceProvider.overrideWithValue(
                mockSensorService,
              ),
              timeServiceProvider.overrideWithValue(_FixedTimeService(now)),
            ],
            child: MaterialApp(
              home: RestrictionScreen(
                blockedPackage: 'com.youtube.android',
                activeTask: movementTask,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('CURRENT STEPS'), findsOneWidget);
        expect(find.text('1245 / 3000 steps'), findsOneWidget);
        expect(find.text('ESTIMATED DISTANCE'), findsOneWidget);
        expect(find.text('0.95 km'), findsOneWidget);
        expect(
          find.byKey(const Key('restriction_movement_progress_bar')),
          findsOneWidget,
        );
        expect(find.text('MOVEMENT PAUSED • WALK TO UNLOCK'), findsOneWidget);

        // Transition to VERIFYING MOVEMENT (7/12)
        nativeStateStreamCtrl.add(
          const MovementNativeStateSnapshot(
            occurrenceId: 'occ-wall-1',
            accumulatedSteps: 1252,
            targetSteps: 3000,
            activityStatus: MovementActivityStatus.verifying,
            taskProgressStatus: MovementTaskProgressStatus.inProgress,
            isMoving: false,
            recentStepsInWindow: 7,
            stepsNeededToVerify: 5,
            sensorAvailable: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1252 / 3000 steps'), findsOneWidget);
        expect(find.text('VERIFYING MOVEMENT (7/12)'), findsOneWidget);

        // Transition to MOVING
        nativeStateStreamCtrl.add(
          const MovementNativeStateSnapshot(
            occurrenceId: 'occ-wall-1',
            accumulatedSteps: 1260,
            targetSteps: 3000,
            activityStatus: MovementActivityStatus.moving,
            taskProgressStatus: MovementTaskProgressStatus.inProgress,
            isMoving: true,
            leaseRemainingMs: 20000,
            recentStepsInWindow: 15,
            stepsNeededToVerify: 0,
            sensorAvailable: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('0.96 km'), findsOneWidget);
        expect(find.text('MOVING • UNLOCK ACTIVE'), findsOneWidget);

        // Fail closed when sensor unavailable
        nativeStateStreamCtrl.add(
          const MovementNativeStateSnapshot(
            occurrenceId: 'occ-wall-1',
            accumulatedSteps: 1260,
            targetSteps: 3000,
            activityStatus: MovementActivityStatus.sensorUnavailable,
            taskProgressStatus: MovementTaskProgressStatus.inProgress,
            isMoving: false,
            sensorAvailable: false,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('SENSOR UNAVAILABLE • RESTRICTED'), findsOneWidget);
      },
    );

    test('4. End-to-end strict precedence, lease expiry re-lock, multi-occurrence independent completion, and cold-start recovery', () async {
      final taskRepo = LocalTaskRepositoryImpl(db);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          taskRepositoryProvider.overrideWithValue(taskRepo),
          overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
          preferencesRepositoryProvider.overrideWithValue(mockPrefs),
          enforcementPlatformServiceProvider.overrideWithValue(
            mockPlatformService,
          ),
          movementSensorServiceProvider.overrideWithValue(mockSensorService),
          enforcementHealthControllerProvider.overrideWith(
            _HealthyEnforcementHealthController.new,
          ),
          timeServiceProvider.overrideWithValue(_FixedTimeService(now)),
        ],
      );
      addTearDown(container.dispose);

      final scheduleRepo = container.read(scheduleRepositoryProvider);

      // Create 1 strict TaskType.application + 2 concurrent TaskType.movement tasks
      final strictTask = TaskEntity(
        id: 'task-strict-e2e',
        title: 'Strict Study',
        description: 'Always blocked',
        taskType: TaskType.application,
        restrictedApps: const ['com.instagram.android'],
        startTime: '10:00',
        durationMinutes: 60,
        dateKey: '2026-11-10',
        createdAt: now,
        updatedAt: now,
      );
      final moveShort = TaskEntity(
        id: 'task-move-short',
        title: 'Short Walk',
        description: 'Unlocks YouTube',
        taskType: TaskType.movement,
        restrictedApps: const ['com.youtube.android'],
        targetSteps: 500,
        movementConfig: const MovementTaskConfiguration(targetSteps: 500),
        startTime: '10:00',
        durationMinutes: 60,
        dateKey: '2026-11-10',
        createdAt: now,
        updatedAt: now,
      );
      final moveLong = TaskEntity(
        id: 'task-move-long',
        title: 'Long Walk',
        description: 'Unlocks TikTok',
        taskType: TaskType.movement,
        restrictedApps: const ['com.tiktok'],
        targetSteps: 2000,
        movementConfig: const MovementTaskConfiguration(targetSteps: 2000),
        startTime: '10:00',
        durationMinutes: 60,
        dateKey: '2026-11-10',
        createdAt: now,
        updatedAt: now,
      );

      await taskRepo.createTask(strictTask);
      await taskRepo.createTask(moveShort);
      await taskRepo.createTask(moveLong);

      final winStart = DateTime.utc(2026, 11, 10, 10, 0);
      final winEnd = DateTime.utc(2026, 11, 10, 11, 0);

      await scheduleRepo.createOneTimeSchedule(
        const ScheduleTemplateEntity(
          id: 'tpl-strict-e2e',
          taskId: 'task-strict-e2e',
          dateKey: '2026-11-10',
          startTime: '10:00',
          endTime: '11:00',
          recurrenceRules: [2],
          timezonePolicy: 'UTC',
        ),
        ScheduleOccurrenceEntity(
          id: 'occ-strict-e2e',
          templateId: 'tpl-strict-e2e',
          scheduledDate: DateTime.utc(2026, 11, 10),
          actualStartTime: winStart,
          actualEndTime: winEnd,
          status: 'pending',
        ),
      );
      await scheduleRepo.createOneTimeSchedule(
        const ScheduleTemplateEntity(
          id: 'tpl-move-short',
          taskId: 'task-move-short',
          dateKey: '2026-11-10',
          startTime: '10:00',
          endTime: '11:00',
          recurrenceRules: [2],
          timezonePolicy: 'UTC',
        ),
        ScheduleOccurrenceEntity(
          id: 'occ-move-short',
          templateId: 'tpl-move-short',
          scheduledDate: DateTime.utc(2026, 11, 10),
          actualStartTime: winStart,
          actualEndTime: winEnd,
          status: 'pending',
        ),
      );
      await scheduleRepo.createOneTimeSchedule(
        const ScheduleTemplateEntity(
          id: 'tpl-move-long',
          taskId: 'task-move-long',
          dateKey: '2026-11-10',
          startTime: '10:00',
          endTime: '11:00',
          recurrenceRules: [2],
          timezonePolicy: 'UTC',
        ),
        ScheduleOccurrenceEntity(
          id: 'occ-move-long',
          templateId: 'tpl-move-long',
          scheduledDate: DateTime.utc(2026, 11, 10),
          actualStartTime: winStart,
          actualEndTime: winEnd,
          status: 'pending',
        ),
      );

      await taskRepo.updateTask(
        strictTask.copyWith(templateId: 'tpl-strict-e2e'),
      );
      await taskRepo.updateTask(
        moveShort.copyWith(templateId: 'tpl-move-short'),
      );
      await taskRepo.updateTask(moveLong.copyWith(templateId: 'tpl-move-long'));

      // Initial stationary state -> all 3 apps blocked
      currentNativeSnapshot = const MovementNativeStateSnapshot(
        occurrenceId: 'occ-move-short',
        accumulatedSteps: 100,
        targetSteps: 500,
        activityStatus: MovementActivityStatus.stationary,
        taskProgressStatus: MovementTaskProgressStatus.inProgress,
        isMoving: false,
        sensorAvailable: true,
      );

      await container.read(movementTrackingControllerProvider.future);
      final initialPolicy = await container.read(
        enforcementControllerProvider.future,
      );
      expect(initialPolicy.status, EnforcementStatus.active);
      expect(
        initialPolicy.restrictedApps,
        equals({'com.instagram.android', 'com.youtube.android', 'com.tiktok'}),
      );

      // Moving -> movement apps unlock while strict app (Instagram) stays locked
      currentNativeSnapshot = const MovementNativeStateSnapshot(
        occurrenceId: 'occ-move-short',
        accumulatedSteps: 200,
        targetSteps: 500,
        activityStatus: MovementActivityStatus.moving,
        taskProgressStatus: MovementTaskProgressStatus.inProgress,
        isMoving: true,
        leaseRemainingMs: 20000,
        sensorAvailable: true,
      );
      nativeStateStreamCtrl.add(currentNativeSnapshot!);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final movingPolicy = container.read(enforcementControllerProvider).value!;
      expect(movingPolicy.status, EnforcementStatus.active);
      expect(movingPolicy.restrictedApps, equals({'com.instagram.android'}));

      // occ-move-short completes while stationary & occ-move-long stays active
      currentNativeSnapshot = const MovementNativeStateSnapshot(
        occurrenceId: 'occ-move-long',
        accumulatedSteps: 520,
        targetSteps: 2000,
        activityStatus: MovementActivityStatus.stationary,
        taskProgressStatus: MovementTaskProgressStatus.inProgress,
        isMoving: false,
        sensorAvailable: true,
        pendingCompletedOccurrenceId: 'occ-move-short',
        pendingCompletedOccurrenceIds: {'occ-move-short'},
        completedOccurrenceIds: {'occ-move-short'},
      );
      nativeStateStreamCtrl.add(currentNativeSnapshot!);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      // Verify SQLite completion recorded ONLY for occ-move-short
      final completions = await db.select(db.localCompletionRecords).get();
      expect(
        completions.map((c) => c.occurrenceId).toList(),
        equals(['occ-move-short']),
      );
      verify(
        () => mockSensorService.acknowledgeMovementCompletion('occ-move-short'),
      ).called(1);

      final partialDonePolicy = container
          .read(enforcementControllerProvider)
          .value!;
      expect(
        partialDonePolicy.restrictedApps,
        equals({'com.instagram.android', 'com.tiktok'}),
      );

      // Sensor unavailable fails closed even if stale isMoving flag were true
      currentNativeSnapshot = const MovementNativeStateSnapshot(
        occurrenceId: 'occ-move-long',
        accumulatedSteps: 520,
        targetSteps: 2000,
        activityStatus: MovementActivityStatus.sensorUnavailable,
        taskProgressStatus: MovementTaskProgressStatus.inProgress,
        isMoving: true,
        sensorAvailable: false,
        completedOccurrenceIds: {'occ-move-short'},
      );
      nativeStateStreamCtrl.add(currentNativeSnapshot!);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final sensorFailPolicy = container
          .read(enforcementControllerProvider)
          .value!;
      expect(
        sensorFailPolicy.restrictedApps,
        equals({'com.instagram.android', 'com.tiktok'}),
      );

      // Cold-start / container recreation recovers steps & distance from native state
      currentNativeSnapshot = const MovementNativeStateSnapshot(
        occurrenceId: 'occ-move-long',
        accumulatedSteps: 1245,
        targetSteps: 2000,
        activityStatus: MovementActivityStatus.stationary,
        taskProgressStatus: MovementTaskProgressStatus.inProgress,
        isMoving: false,
        sensorAvailable: true,
      );
      final coldContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          movementSensorServiceProvider.overrideWithValue(mockSensorService),
        ],
      );
      addTearDown(coldContainer.dispose);

      final restored = await coldContainer.read(
        movementTrackingControllerProvider.future,
      );
      expect(restored.occurrenceId, equals('occ-move-long'));
      expect(restored.accumulatedSteps, equals(1245));
      expect(restored.estimatedDistanceKm, closeTo(0.94869, 0.001));
      expect(
        restored.activityStatus,
        equals(MovementActivityStatus.stationary),
      );
    });
  });
}
