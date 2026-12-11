import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/router/app_router.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/services/daily_plan_eligibility.dart';
import 'package:mobile/features/enforcement/presentation/controllers/lockdown_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/data/services/schedule_timezone_service.dart';
import 'package:mobile/features/schedules/presentation/controllers/schedule_form_controller.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/presentation/controllers/task_list_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class _MutableTimeService implements TimeService {
  DateTime currentNow;

  _MutableTimeService(this.currentNow);

  @override
  DateTime now() => currentNow;

  @override
  String currentTimeZone() => 'Africa/Nairobi';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const lockdownChannel = MethodChannel('com.okoasem.mobile/lockdown');
  const testUser = UserEntity(
    id: 'user-1',
    email: 'student@university.edu',
    displayName: 'Carlos Nduva',
    createdAt: null,
  );

  late AppDatabase db;
  late _MockAuthRepository mockAuthRepo;
  late _MockEnforcementPlatformService mockPlatformService;
  late _MutableTimeService timeService;
  late List<MethodCall> lockdownChannelCalls;
  late StreamController<String> blockedStreamController;

  ProviderContainer createContainer() {
    return ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        timeServiceProvider.overrideWithValue(timeService),
        scheduleTimezoneServiceProvider.overrideWithValue(
          ScheduleTimezoneService(
            identifierResolver: () async => 'Africa/Nairobi',
          ),
        ),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
      ],
    );
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    mockAuthRepo = _MockAuthRepository();
    mockPlatformService = _MockEnforcementPlatformService();
    timeService = _MutableTimeService(DateTime(2026, 11, 12, 7, 5));
    lockdownChannelCalls = [];
    blockedStreamController = StreamController<String>.broadcast();

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockAuthRepo.logout())
        .thenAnswer((_) async => const Result.success(null));

    when(() => mockPlatformService.appBlockedStream)
        .thenAnswer((_) => blockedStreamController.stream);
    when(() => mockPlatformService.getLatestBlockedPackage())
        .thenAnswer((_) async => null);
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
    when(
      () => mockPlatformService.scheduleTaskStartTrigger(
        taskId: any(named: 'taskId'),
        taskTitle: any(named: 'taskTitle'),
        startTime: any(named: 'startTime'),
        endTime: any(named: 'endTime'),
        startEpochMs: any(named: 'startEpochMs'),
        restrictedPackages: any(named: 'restrictedPackages'),
      ),
    ).thenAnswer((_) async {});
    when(() => mockPlatformService.cancelTaskStartTrigger(any()))
        .thenAnswer((_) async {});

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(lockdownChannel, (call) async {
          lockdownChannelCalls.add(call);
          return null;
        });

    await db
        .into(db.appPreferences)
        .insert(
          AppPreferencesCompanion.insert(
            key: 'onboarding_completed',
            value: 'true',
          ),
        );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(lockdownChannel, null);
    await blockedStreamController.close();
    await db.close();
  });

  group('7:00 AM Unplanned-Day Lockdown Integration & Eligibility Tests', () {
    test('Scenario 1 & 2: Activates at/after 7:00 AM when authenticated without plan, stays off before 7:00 AM', () async {
      timeService.currentNow = DateTime(2026, 11, 12, 6, 30);
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(authControllerProvider.future);
      expect(await container.read(lockdownControllerProvider.future), isFalse);
      expect(
        lockdownChannelCalls.any((c) => c.method == 'disableLockdown'),
        isTrue,
      );

      lockdownChannelCalls.clear();
      timeService.currentNow = DateTime(2026, 11, 12, 7, 5);
      await container.read(lockdownControllerProvider.notifier).reevaluate();

      expect(container.read(lockdownControllerProvider).value, isTrue);
      expect(
        lockdownChannelCalls.any(
          (c) =>
              c.method == 'enableLockdown' &&
              (c.arguments as Map?)?['dayKey'] == '2026-11-12',
        ),
        isTrue,
      );
    });

    test('Scenario 3: Rejects empty daily folders, archived/cancelled items, tomorrow tasks, and orphaned templates', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      final sRepo = container.read(scheduleRepositoryProvider);
      final tRepo = container.read(taskRepositoryProvider);

      // 1. Empty daily schedule folder for today
      await sRepo.getOrCreateDailyScheduleTemplate(DateTime(2026, 11, 12));

      // 2. Archived task today
      final archivedTask = TaskEntity(
        id: 'task-archived',
        templateId: null,
        dateKey: '2026-11-12',
        title: 'Archived Block',
        description: '',
        taskType: TaskType.application,
        restrictedApps: const ['com.android.chrome'],
        durationMinutes: 30,
        isArchived: true,
        status: 'PENDING',
        createdAt: DateTime(2026, 11, 12, 7, 1).toUtc(),
        updatedAt: DateTime(2026, 11, 12, 7, 1).toUtc(),
      );
      await tRepo.createTask(archivedTask);

      // 3. Cancelled task today
      final cancelledTask = TaskEntity(
        id: 'task-cancelled',
        dateKey: '2026-11-12',
        title: 'Cancelled Block',
        description: '',
        taskType: TaskType.application,
        restrictedApps: const ['com.android.chrome'],
        durationMinutes: 30,
        status: 'CANCELLED',
        createdAt: DateTime(2026, 11, 12, 7, 2).toUtc(),
        updatedAt: DateTime(2026, 11, 12, 7, 2).toUtc(),
      );
      await tRepo.createTask(cancelledTask);

      // 4. Task created today but scheduled for TOMORROW
      final tomorrowFolder = await sRepo.getOrCreateDailyScheduleTemplate(
        DateTime(2026, 11, 13),
      );
      final tomorrowTask = TaskEntity(
        id: 'task-tomorrow',
        templateId: tomorrowFolder.id,
        dateKey: '2026-11-13',
        title: 'Tomorrow Calculus',
        description: '',
        taskType: TaskType.application,
        restrictedApps: const ['com.android.chrome'],
        durationMinutes: 30,
        createdAt: DateTime(2026, 11, 12, 7, 3).toUtc(),
        updatedAt: DateTime(2026, 11, 12, 7, 3).toUtc(),
      );
      await tRepo.createTask(tomorrowTask);

      // 5. Orphaned recurring template matching Thursday (2026-11-12 is Thursday = weekday 4)
      await sRepo.createOneTimeSchedule(
        const ScheduleTemplateEntity(
          id: 'tmpl-orphan',
          taskId: 'non-existent-task',
          startTime: '09:00',
          endTime: '10:00',
          recurrenceRules: [4],
          timezonePolicy: 'Africa/Nairobi',
        ),
        ScheduleOccurrenceEntity(
          id: 'occ-orphan',
          templateId: 'tmpl-orphan',
          scheduledDate: DateTime.utc(2026, 11, 12),
          status: 'pending',
        ),
      );

      await container.read(authControllerProvider.future);
      expect(await container.read(lockdownControllerProvider.future), isTrue);
    });

    test('Scenario 4: Creating a valid task for today unlocks immediately, and archiving or deleting re-locks', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(authControllerProvider.future);
      expect(await container.read(lockdownControllerProvider.future), isTrue);

      // Create an untimed movement commitment for today (can always be archived/deleted cleanly).
      await container
          .read(taskListControllerProvider.notifier)
          .addTask(
            'Morning Campus Walk',
            'Walk 2000 steps',
            TaskType.movement,
            date: DateTime(2026, 11, 12),
            targetSteps: 2000,
          );

      expect(container.read(lockdownControllerProvider).value, isFalse);
      expect(lockdownChannelCalls.last.method, equals('disableLockdown'));

      // Archive the only task -> re-evaluates and re-engages lockdown immediately.
      final tasks = await container.read(taskRepositoryProvider).getAllTasks();
      expect(tasks, hasLength(1));
      await container
          .read(taskListControllerProvider.notifier)
          .archiveTask(tasks.first.id);
      expect(container.read(lockdownControllerProvider).value, isTrue);

      // Unarchive / add another today task, then delete -> DB cleans up & re-locks.
      await container
          .read(taskListControllerProvider.notifier)
          .addTask(
            'Deep Study Block',
            'Read chapters 1-3',
            TaskType.application,
            date: DateTime(2026, 11, 12),
            restrictedApps: const ['com.google.android.youtube'],
            durationMinutes: 30,
          );
      expect(container.read(lockdownControllerProvider).value, isFalse);

      final updatedTasks = await container
          .read(taskRepositoryProvider)
          .getAllTasks();
      final activeTask = updatedTasks.firstWhere((t) => !t.isArchived);
      await container
          .read(taskListControllerProvider.notifier)
          .deleteTask(activeTask.id);

      expect(container.read(lockdownControllerProvider).value, isTrue);
      expect(lockdownChannelCalls.last.method, equals('enableLockdown'));
    });

    test('Scenario 4c: Deleting a scheduled task atomically deletes owned templates and occurrences', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(authControllerProvider.future);
      expect(await container.read(lockdownControllerProvider.future), isTrue);

      await container
          .read(taskListControllerProvider.notifier)
          .addTask(
            'Timed Study Block',
            'Physics problems',
            TaskType.application,
            date: DateTime(2026, 11, 12),
            restrictedApps: const ['com.google.android.youtube'],
            startTime: '22:00',
            durationMinutes: 60,
          );

      expect(container.read(lockdownControllerProvider).value, isFalse);
      expect(await db.select(db.localScheduleTemplates).get(), isNotEmpty);
      expect(await db.select(db.localScheduleOccurrences).get(), isNotEmpty);

      final tasks = await container.read(taskRepositoryProvider).getAllTasks();
      expect(tasks, hasLength(1));

      // Also attach an owned recurring template + occurrence to ensure cascade cleanup.
      await container
          .read(scheduleFormControllerProvider.notifier)
          .submitRecurringSchedule(
            taskId: tasks.first.id,
            startTime: const TimeOfDay(hour: 19, minute: 0),
            endTime: const TimeOfDay(hour: 20, minute: 0),
            recurrenceDays: const [4],
          );
      final ownedBefore = (await db.select(db.localScheduleTemplates).get())
          .where((row) => row.taskId == tasks.first.id);
      expect(ownedBefore, isNotEmpty);

      await container.read(taskRepositoryProvider).deleteTask(tasks.first.id);

      expect(await db.select(db.localTasks).get(), isEmpty);
      final ownedAfter = (await db.select(db.localScheduleTemplates).get())
          .where((row) => row.taskId == tasks.first.id);
      expect(ownedAfter, isEmpty);
      expect(await db.select(db.localScheduleOccurrences).get(), isEmpty);

      await container.read(lockdownControllerProvider.notifier).reevaluate();
      expect(container.read(lockdownControllerProvider).value, isTrue);
    });

    test('Scenario 4b: Scheduling a one-time or recurring schedule for today unlocks immediately', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      // Existing active task from yesterday (2026-11-11)
      final yestTemplate = await container
          .read(scheduleRepositoryProvider)
          .getOrCreateDailyScheduleTemplate(DateTime(2026, 11, 11));
      await container
          .read(taskRepositoryProvider)
          .createTask(
            TaskEntity(
              id: 'task-existing',
              templateId: yestTemplate.id,
              dateKey: '2026-11-11',
              title: 'Distributed Systems',
              description: 'Read paper',
              taskType: TaskType.application,
              restrictedApps: const ['com.android.chrome'],
              durationMinutes: 30,
              createdAt: DateTime(2026, 11, 11, 10, 0).toUtc(),
              updatedAt: DateTime(2026, 11, 11, 10, 0).toUtc(),
            ),
          );

      await container.read(authControllerProvider.future);
      expect(await container.read(lockdownControllerProvider.future), isTrue);

      // Schedule recurring rule covering Thursday (weekday 4 -> 2026-11-12)
      await container
          .read(scheduleFormControllerProvider.notifier)
          .submitRecurringSchedule(
            taskId: 'task-existing',
            startTime: const TimeOfDay(hour: 10, minute: 0),
            endTime: const TimeOfDay(hour: 11, minute: 0),
            recurrenceDays: const [4],
          );

      expect(container.read(lockdownControllerProvider).value, isFalse);
    });

    test('Scenario 5 & 6: Logout and midnight rollover clear unplanned-day lockdown immediately', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(authControllerProvider.future);
      expect(await container.read(lockdownControllerProvider.future), isTrue);

      // Midnight rollover: 2026-11-13 00:30 before 07:00 AM
      timeService.currentNow = DateTime(2026, 11, 13, 0, 30);
      await container.read(lockdownControllerProvider.notifier).reevaluate();
      expect(container.read(lockdownControllerProvider).value, isFalse);
      expect(lockdownChannelCalls.last.method, equals('disableLockdown'));

      // Cross 07:00 AM next day -> locks again
      timeService.currentNow = DateTime(2026, 11, 13, 7, 1);
      await container.read(lockdownControllerProvider.notifier).reevaluate();
      expect(container.read(lockdownControllerProvider).value, isTrue);

      // Logout clears native auth + disables lockdown immediately
      lockdownChannelCalls.clear();
      await container.read(authControllerProvider.notifier).logout();
      expect(await container.read(lockdownControllerProvider.future), isFalse);
      expect(
        lockdownChannelCalls.any(
          (c) =>
              c.method == 'setUserAuthenticated' &&
              (c.arguments as Map?)?['authenticated'] == false,
        ),
        isTrue,
      );
      expect(
        lockdownChannelCalls.any((c) => c.method == 'disableLockdown'),
        isTrue,
      );
    });

    testWidgets(
      'Router redirects unplanned after-7AM home navigation to /locked and allows escape to /tasks/new',
      (tester) async {
        final container = createContainer();
        addTearDown(container.dispose);

        await container.read(authControllerProvider.future);
        await container.read(lockdownControllerProvider.future);

        final router = container.read(appRouterProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/locked'),
        );
        expect(find.text('7:00 AM Deadline Passed'), findsOneWidget);

        // Native restricted-app intercept must NOT push /restricted while locked down.
        blockedStreamController.add('com.android.chrome');
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/locked'),
        );

        // Simulated native push signal keeps unplanned lockdown state synchronized.
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              'com.okoasem.mobile/lockdown',
              const StandardMethodCodec().encodeMethodCall(
                const MethodCall('onTotalLockdownTriggered'),
              ),
              (_) {},
            );
        await tester.pumpAndSettle();
        expect(container.read(lockdownControllerProvider).value, isTrue);

        // Logout moves cleanly to /login without staying locked
        await container.read(authControllerProvider.notifier).logout();
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/login'),
        );
      },
    );

    test('Pure DailyPlanEligibility helper distinguishes cancelled occurrence vs completed task', () {
      final thursday = DateTime(2026, 11, 12, 8, 0);
      final completedTask = TaskEntity(
        id: 't1',
        dateKey: '2026-11-12',
        title: 'Completed Focus',
        description: '',
        taskType: TaskType.time,
        status: 'COMPLETED',
        createdAt: DateTime(2026, 11, 12, 6, 0).toUtc(),
        updatedAt: DateTime(2026, 11, 12, 7, 30).toUtc(),
      );
      expect(
        DailyPlanEligibility.shouldLockdownAt(
          isAuthenticated: true,
          localNow: thursday,
          tasks: [completedTask],
          templates: const [],
          occurrencesForDate: const [],
        ),
        isFalse,
      );

      final cancelledRecurringTask = completedTask.copyWith(
        dateKey: '2026-11-10',
        status: 'PENDING',
      );
      const tmpl = ScheduleTemplateEntity(
        id: 'rec-1',
        taskId: 't1',
        startTime: '08:00',
        endTime: '09:00',
        recurrenceRules: [4],
        timezonePolicy: 'Africa/Nairobi',
      );
      final cancelledOcc = ScheduleOccurrenceEntity(
        id: 'occ-1',
        templateId: 'rec-1',
        scheduledDate: DateTime.utc(2026, 11, 12),
        status: 'cancelled',
      );

      expect(
        DailyPlanEligibility.shouldLockdownAt(
          isAuthenticated: true,
          localNow: thursday,
          tasks: [cancelledRecurringTask],
          templates: [tmpl],
          occurrencesForDate: [cancelledOcc],
        ),
        isTrue,
      );
    });
  });
}
