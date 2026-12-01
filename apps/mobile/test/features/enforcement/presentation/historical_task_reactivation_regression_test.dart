import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_policy_result.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/entities/override_session_entity.dart';
import 'package:mobile/features/enforcement/domain/services/enforcement_policy_engine.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/enforcement/presentation/screens/focus_dashboard_screen.dart';
import 'package:mobile/features/movement/data/movement_sensor_service.dart';
import 'package:mobile/features/movement/data/movement_session_repository_impl.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
import 'package:mobile/features/movement/presentation/controllers/movement_tracking_controller.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/shared/theme/app_theme.dart';

class _MutableTimeService implements TimeService {
  DateTime currentNow;
  _MutableTimeService(this.currentNow);

  @override
  DateTime now() => currentNow;

  @override
  String currentTimeZone() => 'Africa/Nairobi';
}

class _MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class _MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockMovementSensorService extends Mock
    implements MovementSensorService {}

class _FakeHealthController extends EnforcementHealthController {
  @override
  Future<EnforcementHealth> build() async => EnforcementHealth.enabled;

  @override
  Future<void> checkHealth() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late LocalTaskRepositoryImpl taskRepo;
  late LocalScheduleRepositoryImpl scheduleRepo;
  late LocalMovementSessionRepositoryImpl movementSessionRepo;
  late _MutableTimeService timeService;
  late _MockEnforcementPlatformService mockPlatformService;
  late _MockPlatformCapabilityService mockCapabilityService;
  late _MockAuthRepository mockAuthRepo;
  late _MockMovementSensorService mockSensorService;
  late StreamController<int> stepStreamController;
  late List<String> syncedTasksPayloads;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    taskRepo = LocalTaskRepositoryImpl(database);
    scheduleRepo = LocalScheduleRepositoryImpl(database);
    movementSessionRepo = LocalMovementSessionRepositoryImpl(
      database: database,
      preferences: PreferencesRepositoryImpl(database),
    );

    timeService = _MutableTimeService(DateTime(2026, 11, 10, 10, 45));
    mockPlatformService = _MockEnforcementPlatformService();
    mockCapabilityService = _MockPlatformCapabilityService();
    mockAuthRepo = _MockAuthRepository();
    mockSensorService = _MockMovementSensorService();
    stepStreamController = StreamController<int>.broadcast();
    syncedTasksPayloads = [];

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
    ).thenAnswer((invocation) async {
      syncedTasksPayloads.add(
        invocation.namedArguments[const Symbol('tasksJson')] as String,
      );
    });
    when(() => mockPlatformService.appBlockedStream)
        .thenAnswer((_) => const Stream.empty());
    when(() => mockPlatformService.getLatestBlockedPackage())
        .thenAnswer((_) async => null);
    when(() => mockPlatformService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);

    when(() => mockCapabilityService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
    when(() => mockAuthRepo.getCurrentUser()).thenAnswer(
      (_) async => const Result.success(
        UserEntity(
          id: 'user-reg-1',
          email: 'student@okoa.edu',
          displayName: 'Regression Student',
        ),
      ),
    );

    when(() => mockSensorService.isStepCounterAvailable())
        .thenAnswer((_) async => true);
    when(() => mockSensorService.hasPermission()).thenAnswer((_) async => true);
    when(() => mockSensorService.startTracking()).thenAnswer((_) async => true);
    when(() => mockSensorService.stopTracking()).thenAnswer((_) async => true);
    when(() => mockSensorService.getCurrentStepCount())
        .thenAnswer((_) async => 1000);
    when(() => mockSensorService.stepReadingsStream)
        .thenAnswer((_) => stepStreamController.stream);
    when(() => mockSensorService.movementStateStream)
        .thenAnswer((_) => const Stream.empty());
    when(() => mockSensorService.getMovementState())
        .thenAnswer((_) async => null);
    when(() => mockSensorService.acknowledgeMovementCompletion(any()))
        .thenAnswer((_) async => true);
  });

  tearDown(() async {
    await stepStreamController.close();
    await database.close();
  });

  ProviderContainer createContainer() {
    return ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        timeServiceProvider.overrideWithValue(timeService),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        movementSensorServiceProvider.overrideWithValue(mockSensorService),
        enforcementHealthControllerProvider.overrideWith(
          () => _FakeHealthController(),
        ),
      ],
    );
  }

  Future<void> seedScheduledTask({
    required String taskId,
    required String templateId,
    required String occurrenceId,
    required String title,
    required String dateKey,
    required String startTime,
    required String endTime,
    required DateTime scheduledStartLocal,
    required DateTime scheduledEndLocal,
    String taskStatus = 'PENDING',
    String occurrenceStatus = 'pending',
    bool isArchived = false,
    TaskType taskType = TaskType.application,
    List<String> restrictedApps = const ['com.instagram.android'],
    List<int> recurrenceRules = const [],
  }) async {
    final template = ScheduleTemplateEntity(
      id: templateId,
      name: title,
      dateKey: recurrenceRules.isEmpty ? dateKey : null,
      taskId: taskId,
      startTime: startTime,
      endTime: endTime,
      recurrenceRules: recurrenceRules,
      timezonePolicy: 'LOCAL',
    );
    final occurrence = ScheduleOccurrenceEntity(
      id: occurrenceId,
      templateId: templateId,
      scheduledDate: DateTime(
        scheduledStartLocal.year,
        scheduledStartLocal.month,
        scheduledStartLocal.day,
      ),
      actualStartTime: scheduledStartLocal.toUtc(),
      actualEndTime: scheduledEndLocal.toUtc(),
      status: occurrenceStatus,
    );
    await scheduleRepo.createOneTimeSchedule(template, occurrence);

    final durationMinutes = scheduledEndLocal
        .difference(scheduledStartLocal)
        .inMinutes;
    // Ensure minimum 30 minutes for TIME/APPLICATION tasks
    final effectiveDuration =
        durationMinutes < 30 &&
            (taskType == TaskType.time || taskType == TaskType.application)
        ? 30
        : durationMinutes;
    final task = TaskEntity(
      id: taskId,
      templateId: templateId,
      dateKey: dateKey,
      title: title,
      description: 'Scheduled task',
      taskType: taskType,
      restrictedApps: restrictedApps,
      startTime: startTime,
      durationMinutes: effectiveDuration,
      status: taskStatus,
      isArchived: isArchived,
      createdAt: scheduledStartLocal,
      updatedAt: scheduledStartLocal,
    );
    await taskRepo.createTask(task);
  }

  group('Historical Task Reactivation & Date/Status Regression Tests', () {
    test('Test Case 1: Yesterday completed task (Nov 9 10:40-11:10 COMPLETED) does NOT reactivate on Nov 10 10:45', () async {
      await seedScheduledTask(
        taskId: 'task-nov9-done',
        templateId: 'tpl-nov9-done',
        occurrenceId: 'occ-nov9-done',
        title: 'Yesterday Study Sprint',
        dateKey: '2026-11-09',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 9, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 9, 11, 10),
        taskStatus: 'COMPLETED',
        occurrenceStatus: 'completed',
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      final activeOccs = await scheduleRepo.getActiveOccurrencesAt(
        timeService.now(),
      );
      expect(activeOccs, isEmpty);

      final result = await container.read(enforcementControllerProvider.future);
      final controller = container.read(enforcementControllerProvider.notifier);

      expect(result.status, equals(EnforcementStatus.idle));
      expect(result.restrictedApps, isEmpty);
      expect(controller.currentActiveTask, isNull);
      expect(controller.currentFocusTask, isNull);
      expect(controller.currentActiveOccurrence, isNull);

      final allowed = await controller.revalidateRestrictionTrigger(
        blockedPackage: 'com.instagram.android',
      );
      expect(allowed, isFalse);

      expect(syncedTasksPayloads, isNotEmpty);
      final exported = jsonDecode(syncedTasksPayloads.last) as List<dynamic>;
      expect(exported, isEmpty);
    });

    test('Test Case 2: Yesterday incomplete task (Nov 9 10:40-11:10 PENDING) does NOT reactivate on Nov 10 10:45', () async {
      await seedScheduledTask(
        taskId: 'task-nov9-missed',
        templateId: 'tpl-nov9-missed',
        occurrenceId: 'occ-nov9-missed',
        title: 'Yesterday Unfinished Task',
        dateKey: '2026-11-09',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 9, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 9, 11, 10),
        taskStatus: 'PENDING',
        occurrenceStatus: 'pending',
      );

      // Also check null-dateKey TaskEntity never floats to today
      final floatingNullDateTask = TaskEntity(
        id: 'task-null-key',
        title: 'Legacy Task',
        description: 'No dateKey',
        taskType: TaskType.application,
        startTime: '10:40',
        durationMinutes: 30,
        restrictedApps: const ['com.instagram.android'],
        createdAt: DateTime(2026, 11, 9, 8, 0),
        updatedAt: DateTime(2026, 11, 9, 8, 0),
      );
      expect(
        floatingNullDateTask.scheduledStartDateTime,
        equals(DateTime(2026, 11, 9, 10, 40)),
      );
      expect(
        EnforcementPolicyEngine.isTaskCurrentlyEnforceable(
          floatingNullDateTask,
          DateTime(2026, 11, 10, 10, 45),
        ),
        isFalse,
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      final result = await container.read(enforcementControllerProvider.future);
      final controller = container.read(enforcementControllerProvider.notifier);

      expect(result.status, equals(EnforcementStatus.idle));
      expect(controller.currentActiveTask, isNull);
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.instagram.android',
        ),
        isFalse,
      );
    });

    test('Test Case 3: Today active task (Nov 10 10:40-11:10 PENDING) IS active at 10:45 and stops at 11:10', () async {
      await seedScheduledTask(
        taskId: 'task-nov10-active',
        templateId: 'tpl-nov10-active',
        occurrenceId: 'occ-nov10-active',
        title: 'Today Deep Focus',
        dateKey: '2026-11-10',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 10, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 10, 11, 10),
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      final result = await container.read(enforcementControllerProvider.future);
      final controller = container.read(enforcementControllerProvider.notifier);

      expect(result.status, equals(EnforcementStatus.active));
      expect(result.restrictedApps, contains('com.instagram.android'));
      expect(controller.currentActiveTask?.id, equals('task-nov10-active'));
      expect(controller.currentFocusTask?.id, equals('task-nov10-active'));
      expect(
        controller.currentActiveOccurrence?.id,
        equals('occ-nov10-active'),
      );
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.instagram.android',
        ),
        isTrue,
      );
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.whatsapp',
        ),
        isFalse,
      );

      // Exact half-open boundary: at 11:10:00, enforcement stops immediately
      timeService.currentNow = DateTime(2026, 11, 10, 11, 10);
      await controller.refreshEnforcement();
      final afterEnd = container.read(enforcementControllerProvider).value!;
      expect(afterEnd.status, equals(EnforcementStatus.idle));
      expect(controller.currentActiveTask, isNull);
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.instagram.android',
        ),
        isFalse,
      );
    });

    test('Test Case 4: Today completed task (Nov 10 10:40-11:10 COMPLETED at 10:50) stops immediately', () async {
      await seedScheduledTask(
        taskId: 'task-nov10-done',
        templateId: 'tpl-nov10-done',
        occurrenceId: 'occ-nov10-done',
        title: 'Early Finished Task',
        dateKey: '2026-11-10',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 10, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 10, 11, 10),
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      var result = await container.read(enforcementControllerProvider.future);
      expect(result.status, equals(EnforcementStatus.active));

      // Complete both occurrence and task at 10:50
      timeService.currentNow = DateTime(2026, 11, 10, 10, 50);
      await scheduleRepo.updateOccurrenceStatus('occ-nov10-done', 'completed');
      final existing = await taskRepo.getTaskById('task-nov10-done');
      await taskRepo.updateTask(existing.copyWith(status: 'COMPLETED'));

      final controller = container.read(enforcementControllerProvider.notifier);
      await controller.refreshEnforcement();
      result = container.read(enforcementControllerProvider).value!;

      expect(result.status, equals(EnforcementStatus.idle));
      expect(result.restrictedApps, isEmpty);
      expect(controller.currentActiveTask, isNull);
      expect(controller.currentFocusTask, isNull);
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.instagram.android',
        ),
        isFalse,
      );
    });

    test('Test Case 5: Future task (Nov 11 10:40-11:10) is NOT active on Nov 10 10:45', () async {
      await seedScheduledTask(
        taskId: 'task-nov11',
        templateId: 'tpl-nov11',
        occurrenceId: 'occ-nov11',
        title: 'Tomorrow Lecture',
        dateKey: '2026-11-11',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 11, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 11, 11, 10),
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      final result = await container.read(enforcementControllerProvider.future);
      final controller = container.read(enforcementControllerProvider.notifier);
      expect(result.status, equals(EnforcementStatus.idle));
      expect(controller.currentActiveTask, isNull);

      // Next day at 10:45 -> activates cleanly
      timeService.currentNow = DateTime(2026, 11, 11, 10, 45);
      await controller.refreshEnforcement();
      final tomorrowResult = container
          .read(enforcementControllerProvider)
          .value!;
      expect(tomorrowResult.status, equals(EnforcementStatus.active));
      expect(controller.currentActiveTask?.id, equals('task-nov11'));
    });

    test('Test Case 6: Full override marks task OVERRIDDEN/overridden and never reactivates today or next day', () async {
      await seedScheduledTask(
        taskId: 'task-override-full',
        templateId: 'tpl-override-full',
        occurrenceId: 'occ-override-full',
        title: 'Overridden Task',
        dateKey: '2026-11-10',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 10, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 10, 11, 10),
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(enforcementControllerProvider.future);
      final controller = container.read(enforcementControllerProvider.notifier);

      // Execute full override state changes
      await scheduleRepo.updateOccurrenceStatus(
        'occ-override-full',
        'overridden',
      );
      final task = await taskRepo.getTaskById('task-override-full');
      await taskRepo.updateTask(
        task.copyWith(status: 'OVERRIDDEN', isArchived: true),
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 50);
      await controller.refreshEnforcement();
      expect(
        container.read(enforcementControllerProvider).value!.status,
        equals(EnforcementStatus.idle),
      );
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.instagram.android',
        ),
        isFalse,
      );

      // Advance to next day same time -> still never reactivates
      timeService.currentNow = DateTime(2026, 11, 11, 10, 50);
      await controller.refreshEnforcement();
      expect(
        container.read(enforcementControllerProvider).value!.status,
        equals(EnforcementStatus.idle),
      );
    });

    test('Test Case 7: Partial override reschedules occurrence/task to later time -> inactive at old time, active at new time', () async {
      await seedScheduledTask(
        taskId: 'task-override-partial',
        templateId: 'tpl-override-partial',
        occurrenceId: 'occ-override-partial',
        title: 'Rescheduled Focus',
        dateKey: '2026-11-10',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 10, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 10, 11, 10),
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(enforcementControllerProvider.future);
      final controller = container.read(enforcementControllerProvider.notifier);

      // Reschedule to 12:00 - 12:30
      final newStart = DateTime(2026, 11, 10, 12, 0);
      final newEnd = DateTime(2026, 11, 10, 12, 30);
      final occ = controller.currentActiveOccurrence!;
      await scheduleRepo.updateOccurrence(
        occ.copyWith(
          actualStartTime: newStart.toUtc(),
          actualEndTime: newEnd.toUtc(),
        ),
      );
      final task = await taskRepo.getTaskById('task-override-partial');
      await taskRepo.updateTask(
        task.copyWith(startTime: '12:00', overrideCount: 1),
      );

      // Old window (10:50) -> idle
      timeService.currentNow = DateTime(2026, 11, 10, 10, 50);
      await controller.refreshEnforcement();
      expect(
        container.read(enforcementControllerProvider).value!.status,
        equals(EnforcementStatus.idle),
      );
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.instagram.android',
        ),
        isFalse,
      );

      // New window (12:05) -> active
      timeService.currentNow = DateTime(2026, 11, 10, 12, 5);
      await controller.refreshEnforcement();
      expect(
        container.read(enforcementControllerProvider).value!.status,
        equals(EnforcementStatus.active),
      );
      expect(
        await controller.revalidateRestrictionTrigger(
          blockedPackage: 'com.instagram.android',
        ),
        isTrue,
      );
    });

    test('Test Case 8: Restriction Wall safety gate rejects stale triggers when overridden or non-active', () {
      final now = DateTime(2026, 11, 10, 10, 45);
      final validTask = TaskEntity(
        id: 't1',
        title: 'Active Task',
        description: '',
        taskType: TaskType.application,
        dateKey: '2026-11-10',
        startTime: '10:40',
        durationMinutes: 30,
        restrictedApps: const ['com.instagram.android'],
        createdAt: now,
        updatedAt: now,
      );
      final validOcc = ScheduleOccurrenceEntity(
        id: 'occ1',
        templateId: 'tpl1',
        scheduledDate: DateTime(2026, 11, 10),
        actualStartTime: DateTime(2026, 11, 10, 10, 40).toUtc(),
        actualEndTime: DateTime(2026, 11, 10, 11, 10).toUtc(),
        status: 'pending',
      );
      const activePolicy = EnforcementPolicyResult(
        status: EnforcementStatus.active,
        restrictedApps: {'com.instagram.android'},
        permittedApps: {},
      );

      // Blocks when active & eligible
      expect(
        EnforcementPolicyEngine.canTriggerRestrictionWall(
          policyResult: activePolicy,
          activeTask: validTask,
          activeOccurrence: validOcc,
          activeOverride: null,
          now: now,
          blockedPackage: 'com.instagram.android',
        ),
        isTrue,
      );

      // Suppresses when active temporary override hasn't expired
      expect(
        EnforcementPolicyEngine.canTriggerRestrictionWall(
          policyResult: activePolicy,
          activeTask: validTask,
          activeOccurrence: validOcc,
          activeOverride: OverrideSessionEntity(
            id: 'ovr1',
            createdAt: now.subtract(const Duration(minutes: 2)),
            expiresAt: now.add(const Duration(minutes: 5)),
            reason: 'Emergency',
          ),
          now: now,
          blockedPackage: 'com.instagram.android',
        ),
        isFalse,
      );

      // Suppresses when occurrence status is completed even if policy cache looks stale
      expect(
        EnforcementPolicyEngine.canTriggerRestrictionWall(
          policyResult: activePolicy,
          activeTask: validTask,
          activeOccurrence: validOcc.copyWith(status: 'completed'),
          activeOverride: null,
          now: now,
          blockedPackage: 'com.instagram.android',
        ),
        isFalse,
      );
    });

    test('Midnight boundary: Nov 9 23:50-00:20 remains active at Nov 10 00:10 and stops at 00:20 and Nov 10 23:55', () async {
      await seedScheduledTask(
        taskId: 'task-midnight',
        templateId: 'tpl-midnight',
        occurrenceId: 'occ-midnight',
        title: 'Late Night Review',
        dateKey: '2026-11-09',
        startTime: '23:50',
        endTime: '00:20',
        scheduledStartLocal: DateTime(2026, 11, 9, 23, 50),
        scheduledEndLocal: DateTime(2026, 11, 10, 0, 20),
      );

      timeService.currentNow = DateTime(2026, 11, 10, 0, 10);
      final container = createContainer();
      addTearDown(container.dispose);

      final duringMidnight = await container.read(
        enforcementControllerProvider.future,
      );
      expect(duringMidnight.status, equals(EnforcementStatus.active));

      final controller = container.read(enforcementControllerProvider.notifier);
      timeService.currentNow = DateTime(2026, 11, 10, 0, 20);
      await controller.refreshEnforcement();
      expect(
        container.read(enforcementControllerProvider).value!.status,
        equals(EnforcementStatus.idle),
      );

      // Same clock time next night (Nov 10 23:55) must stay idle
      timeService.currentNow = DateTime(2026, 11, 10, 23, 55);
      await controller.refreshEnforcement();
      expect(
        container.read(enforcementControllerProvider).value!.status,
        equals(EnforcementStatus.idle),
      );
    });

    test('Movement enforcement gate rejects yesterday completed/incomplete and allows only today eligible occurrence', () async {
      await seedScheduledTask(
        taskId: 'task-move-nov9',
        templateId: 'tpl-move-nov9',
        occurrenceId: 'occ-move-nov9',
        title: 'Yesterday Jog',
        dateKey: '2026-11-09',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 9, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 9, 11, 10),
        taskType: TaskType.movement,
        restrictedApps: const [],
        taskStatus: 'COMPLETED',
        occurrenceStatus: 'completed',
      );

      await seedScheduledTask(
        taskId: 'task-move-nov10',
        templateId: 'tpl-move-nov10',
        occurrenceId: 'occ-move-nov10',
        title: 'Today Walk',
        dateKey: '2026-11-10',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 10, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 10, 11, 10),
        taskType: TaskType.movement,
        restrictedApps: const [],
      );

      timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(movementTrackingControllerProvider.future);
      final moveCtrl = container.read(
        movementTrackingControllerProvider.notifier,
      );

      // 1. Rejects yesterday's completed occurrence at same clock time
      await moveCtrl.startSession(
        occurrenceId: 'occ-move-nov9',
        config: const MovementTaskConfiguration(targetSteps: 500),
      );
      expect(
        container.read(movementTrackingControllerProvider).value!.status,
        equals(MovementSessionStatus.notStarted),
      );
      verifyNever(() => mockSensorService.startTracking());

      // 2. Rejects yesterday's incomplete occurrence too on reconcileInterruptedSession
      await seedScheduledTask(
        taskId: 'task-move-nov9-pending',
        templateId: 'tpl-move-nov9-pending',
        occurrenceId: 'occ-move-nov9-pending',
        title: 'Yesterday Missed Walk',
        dateKey: '2026-11-09',
        startTime: '10:40',
        endTime: '11:10',
        scheduledStartLocal: DateTime(2026, 11, 9, 10, 40),
        scheduledEndLocal: DateTime(2026, 11, 9, 11, 10),
        taskType: TaskType.movement,
        restrictedApps: const [],
      );
      await moveCtrl.reconcileInterruptedSession(
        occurrenceId: 'occ-move-nov9-pending',
        config: const MovementTaskConfiguration(targetSteps: 500),
      );
      expect(
        container.read(movementTrackingControllerProvider).value!.status,
        equals(MovementSessionStatus.notStarted),
      );

      // 3. Starts valid today active movement occurrence
      await moveCtrl.startSession(
        occurrenceId: 'occ-move-nov10',
        config: const MovementTaskConfiguration(targetSteps: 500),
      );
      expect(
        container.read(movementTrackingControllerProvider).value!.status,
        equals(MovementSessionStatus.ready),
      );
      verify(() => mockSensorService.startTracking()).called(1);

      // 4. Record completion -> marks occurrence & task COMPLETED; reconcileOnResume clears session
      await movementSessionRepo.recordCompletion(
        occurrenceId: 'occ-move-nov10',
        isVerifiedBySystem: true,
      );
      final updatedTask = await taskRepo.getTaskById('task-move-nov10');
      expect(updatedTask.status, equals('COMPLETED'));

      // Cannot restart completed occurrence later in same window
      await moveCtrl.startSession(
        occurrenceId: 'occ-move-nov10',
        config: const MovementTaskConfiguration(targetSteps: 500),
      );
      expect(
        container.read(movementTrackingControllerProvider).value!.status,
        equals(MovementSessionStatus.notStarted),
      );
    });

    testWidgets(
      'FocusDashboardScreen shows idle state on Nov 10 10:45 when only Nov 9 10:40 completed task exists',
      (tester) async {
        await seedScheduledTask(
          taskId: 'task-focus-nov9',
          templateId: 'tpl-focus-nov9',
          occurrenceId: 'occ-focus-nov9',
          title: 'Nov 9 Completed Study',
          dateKey: '2026-11-09',
          startTime: '10:40',
          endTime: '11:10',
          scheduledStartLocal: DateTime(2026, 11, 9, 10, 40),
          scheduledEndLocal: DateTime(2026, 11, 9, 11, 10),
          taskStatus: 'COMPLETED',
          occurrenceStatus: 'completed',
        );

        timeService.currentNow = DateTime(2026, 11, 10, 10, 45);
        final router = GoRouter(
          initialLocation: '/focus',
          routes: [
            GoRoute(
              path: '/focus',
              builder: (_, _) => const FocusDashboardScreen(),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(database),
              timeServiceProvider.overrideWithValue(timeService),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              platformCapabilityServiceProvider.overrideWithValue(
                mockCapabilityService,
              ),
              authRepositoryProvider.overrideWithValue(mockAuthRepo),
              movementSensorServiceProvider.overrideWithValue(
                mockSensorService,
              ),
              enforcementHealthControllerProvider.overrideWith(
                () => _FakeHealthController(),
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.darkTheme(const Color(0xFF10B981)),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No Active Focus Session'), findsOneWidget);
        expect(find.text("You're currently free."), findsOneWidget);
        expect(find.text('Nov 9 Completed Study'), findsNothing);
      },
    );
  });
}
