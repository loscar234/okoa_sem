import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
import 'package:mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/presentation/screens/focus_dashboard_screen.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/presentation/screens/agenda_screen.dart';
import 'package:mobile/features/schedules/presentation/screens/one_time_schedule_screen.dart';
import 'package:mobile/features/settings/presentation/settings_screen.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/presentation/screens/task_form_screen.dart';
import 'package:mobile/features/tasks/presentation/screens/task_list_screen.dart';
import 'package:mobile/main.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class TestTimeService implements TimeService {
  final DateTime _fixed;
  TestTimeService(this._fixed);

  @override
  DateTime now() => _fixed;

  @override
  String currentTimeZone() => 'UTC';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late LocalTaskRepositoryImpl taskRepository;
  late LocalScheduleRepositoryImpl scheduleRepository;
  late PreferencesRepositoryImpl preferencesRepository;
  late MockAuthRepository mockAuthRepository;
  late MockPlatformCapabilityService mockCapabilityService;
  late MockEnforcementPlatformService mockEnforcementService;

  const testUser = UserEntity(
    id: 'test-student-nav-user',
    email: 'student@okoasem.ac.ke',
    displayName: 'Amara Okafor',
  );

  final fixedDate = DateTime(2026, 10, 23, 10, 0);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    taskRepository = LocalTaskRepositoryImpl(db);
    scheduleRepository = LocalScheduleRepositoryImpl(db);
    preferencesRepository = PreferencesRepositoryImpl(db);

    await preferencesRepository.setOnboardingCompleted(true);
    await preferencesRepository.setDailyPlanningDeadline(
      const PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 0),
        timezonePolicy: 'UTC',
      ),
    );

    mockAuthRepository = MockAuthRepository();
    mockCapabilityService = MockPlatformCapabilityService();
    mockEnforcementService = MockEnforcementPlatformService();

    when(() => mockAuthRepository.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockAuthRepository.logout())
        .thenAnswer((_) async => const Result.success(null));

    when(() => mockEnforcementService.appBlockedStream)
        .thenAnswer((_) => const Stream<String>.empty());
    when(() => mockEnforcementService.restrictionTriggerStream)
        .thenAnswer((_) => const Stream<RestrictionTriggerPayload>.empty());
    when(() => mockEnforcementService.getPendingRestrictionTrigger())
        .thenAnswer((_) async => null);
    when(() => mockEnforcementService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.requestAccessibilitySettings())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.startForegroundService())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.stopForegroundService())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.isForegroundServiceRunning())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.getLatestBlockedPackage())
        .thenAnswer((_) async => null);

    when(() => mockCapabilityService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildApp({bool authenticated = true}) {
    if (!authenticated) {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));
    }

    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        taskRepositoryProvider.overrideWithValue(taskRepository),
        scheduleRepositoryProvider.overrideWithValue(scheduleRepository),
        preferencesRepositoryProvider.overrideWithValue(preferencesRepository),
        authRepositoryProvider.overrideWithValue(mockAuthRepository),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockEnforcementService,
        ),
        timeServiceProvider.overrideWithValue(TestTimeService(fixedDate)),
      ],
      child: const OkoaSemApp(),
    );
  }

  group('Navigation & App Shell Regression Tests', () {
    testWidgets(
      '1. All 5 tabs are reachable and open the correct destination screens',
      (tester) async {
        await taskRepository.createTask(
          TaskEntity(
            id: 'task-tabs-nav',
            dateKey: '2026-10-23',
            title: 'Morning Focus Session',
            description: 'Planned study block',
            taskType: TaskType.time,
            isArchived: false,
            createdAt: fixedDate,
            updatedAt: fixedDate,
          ),
        );

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        // 1. Home tab active by default
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byKey(const Key('nav_home')), findsOneWidget);

        // 2. Navigate to Tasks tab
        await tester.tap(find.byKey(const Key('nav_tasks')));
        await tester.pumpAndSettle();
        expect(find.byType(TaskListScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);

        // 3. Navigate to Agenda tab
        await tester.tap(find.byKey(const Key('nav_agenda')));
        await tester.pumpAndSettle();
        expect(find.byType(AgendaScreen), findsOneWidget);

        // 4. Navigate to Focus tab
        await tester.tap(find.byKey(const Key('nav_focus')));
        await tester.pumpAndSettle();
        expect(find.byType(FocusDashboardScreen), findsOneWidget);

        // 5. Navigate to Settings tab
        await tester.tap(find.byKey(const Key('nav_settings')));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);

        // 6. Return to Home tab
        await tester.tap(find.byKey(const Key('nav_home')));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      '2. Sub-route navigation from Home and back button navigation returns cleanly',
      (tester) async {
        await taskRepository.createTask(
          TaskEntity(
            id: 'task-subroute-nav',
            dateKey: '2026-10-23',
            title: 'Afternoon Revision',
            description: 'Planned study block',
            taskType: TaskType.time,
            isArchived: false,
            createdAt: fixedDate,
            updatedAt: fixedDate,
          ),
        );

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);

        // Push /tasks/new directly or via context
        final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
        unawaited(router.push('/tasks/new'));
        await tester.pumpAndSettle();

        // Child TaskFormScreen rendered
        expect(find.byType(TaskFormScreen), findsOneWidget);
        expect(find.text('Create Task'), findsOneWidget);

        // Pop back to Home
        router.pop();
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(TaskFormScreen), findsNothing);
      },
    );

    testWidgets('3. Parameterized subroutes correctly parse route parameters', (
      tester,
    ) async {
      // Pre-insert a task in the database
      final testTask = TaskEntity(
        id: 'task-abc-123',
        title: 'Database Systems Revision',
        description: 'SQL queries and indexing',
        taskType: TaskType.time,
        isArchived: false,
        createdAt: fixedDate,
        updatedAt: fixedDate,
      );
      await taskRepository.createTask(testTask);
      const createdTaskId = 'task-abc-123';

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final router = GoRouter.of(tester.element(find.byType(HomeScreen)));

      // Navigate to /tasks/edit/:id
      unawaited(router.push('/tasks/edit/$createdTaskId'));
      await tester.pumpAndSettle();

      expect(find.byType(TaskFormScreen), findsOneWidget);
      expect(find.text('Edit Task'), findsOneWidget);

      // Pop back
      router.pop();
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);

      // Navigate to /schedules/new/one-time?taskId=...
      unawaited(router.push('/schedules/new/one-time?taskId=$createdTaskId'));
      await tester.pumpAndSettle();

      expect(find.byType(OneTimeScheduleScreen), findsOneWidget);
      expect(find.text('Schedule One-Time Session'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets(
      '4. Unauthenticated user accessing protected route is redirected to LoginScreen',
      (tester) async {
        await tester.pumpWidget(buildApp(authenticated: false));
        await tester.pumpAndSettle();

        // Guard directs unauthenticated session to LoginScreen
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
      },
    );
  });
}