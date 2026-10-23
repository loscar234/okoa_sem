import 'package:drift/drift.dart' hide isNull;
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
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/presentation/controllers/agenda_controller.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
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
    id: 'test-dash-reg-user',
    email: 'student.dash@okoasem.ac.ke',
    displayName: 'Amina Kimani',
  );

  final fixedNow = DateTime.now();
  final todayMorning = DateTime(
    fixedNow.year,
    fixedNow.month,
    fixedNow.day,
    9,
    0,
  );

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
    when(() => mockEnforcementService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementService.requestAccessibilitySettings())
        .thenAnswer((_) async => true);

    when(() => mockCapabilityService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildSubject({required Widget screen, GoRouter? router}) {
    final effectiveRouter =
        router ??
        GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (_, _) => screen),
            GoRoute(
              path: '/tasks/new',
              builder: (_, _) => const Scaffold(body: Text('Task Form Screen')),
            ),
            GoRoute(
              path: '/agenda',
              builder: (_, _) => const Scaffold(body: Text('Agenda Screen')),
            ),
            GoRoute(
              path: '/focus',
              builder: (_, _) => const Scaffold(body: Text('Focus Screen')),
            ),
            GoRoute(
              path: '/movement',
              builder: (_, _) => const Scaffold(body: Text('Movement Screen')),
            ),
            GoRoute(
              path: '/planning',
              builder: (_, _) => const Scaffold(body: Text('Planning Screen')),
            ),
          ],
        );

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
        timeServiceProvider.overrideWithValue(TestTimeService(fixedNow)),
      ],
      child: MaterialApp.router(routerConfig: effectiveRouter),
    );
  }

  group('Dashboard End-to-End Regression Tests', () {
    testWidgets(
      '1. Honest zero-state: no occurrences presents dash placeholders without fabricated progress',
      (tester) async {
        await tester.pumpWidget(buildSubject(screen: const HomeScreen()));
        await tester.pumpAndSettle();

        // Greeting is displayed
        expect(find.textContaining('Amina Kimani'), findsOneWidget);

        // Honest dash placeholders
        expect(find.text('—'), findsNWidgets(2));
        expect(find.text('0 of 0 activities completed (0%)'), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsNothing);

        // Empty message guidance
        expect(
          find.text(
            'Live figures will come from your existing application data.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '2. Database-backed schedule occurrences calculate scheduled and completed counts honestly',
      (tester) async {
        // Create 2 tasks in SQLite
        final task1 = TaskEntity(
          id: 'task-chem-1',
          title: 'Organic Chemistry Lab',
          description: 'Stereochemistry analysis',
          taskType: TaskType.time,
          isArchived: false,
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );
        final task2 = TaskEntity(
          id: 'task-calc-2',
          title: 'Calculus II Problem Set',
          description: 'Integration by parts',
          taskType: TaskType.time,
          isArchived: false,
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );
        await taskRepository.createTask(task1);
        await taskRepository.createTask(task2);

        // Create 1 template and 1 initial occurrence
        const template = ScheduleTemplateEntity(
          id: 'tpl-101',
          taskId: 'task-chem-1',
          startTime: '09:00',
          endTime: '11:00',
          recurrenceRules: [1, 2, 3, 4, 5],
          timezonePolicy: 'UTC',
        );
        final occ1 = ScheduleOccurrenceEntity(
          id: 'occ-101',
          templateId: 'tpl-101',
          scheduledDate: todayMorning,
          actualStartTime: todayMorning,
          actualEndTime: todayMorning.add(const Duration(hours: 2)),
          status: 'completed',
        );
        await scheduleRepository.createOneTimeSchedule(template, occ1);

        // Batch insert second occurrence (pending)
        final occ2 = ScheduleOccurrenceEntity(
          id: 'occ-102',
          templateId: 'tpl-101',
          scheduledDate: todayMorning.add(const Duration(hours: 5)),
          status: 'pending',
        );
        await scheduleRepository.batchInsertOccurrences([occ2]);

        await tester.pumpWidget(buildSubject(screen: const HomeScreen()));
        await tester.pumpAndSettle();

        // Verify counts derived honestly from SQLite database
        expect(find.byKey(const Key('home_scheduled_count')), findsOneWidget);
        expect(find.text('2'), findsOneWidget); // Total 2 scheduled today
        expect(find.byKey(const Key('home_completed_count')), findsOneWidget);
        expect(find.text('1'), findsOneWidget); // 1 completed

        // Progress text and indicator rendered
        expect(find.text('1 of 2 activities completed (50%)'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
      },
    );

    testWidgets(
      '3. Completing an occurrence dynamically updates progress percentage and completed count',
      (tester) async {
        final task = TaskEntity(
          id: 'task-dynamic',
          title: 'Physics Mechanics Review',
          description: 'Rotational dynamics',
          taskType: TaskType.time,
          isArchived: false,
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );
        await taskRepository.createTask(task);

        const template = ScheduleTemplateEntity(
          id: 'tpl-dyn',
          taskId: 'task-dynamic',
          startTime: '10:00',
          endTime: '12:00',
          recurrenceRules: [5],
          timezonePolicy: 'UTC',
        );
        final occ = ScheduleOccurrenceEntity(
          id: 'occ-dyn-1',
          templateId: 'tpl-dyn',
          scheduledDate: todayMorning,
          status: 'pending',
        );
        await scheduleRepository.createOneTimeSchedule(template, occ);

        await tester.pumpWidget(buildSubject(screen: const HomeScreen()));
        await tester.pumpAndSettle();

        // 1 scheduled, 0 completed
        expect(find.text('0 of 1 activities completed (0%)'), findsOneWidget);

        // Mark occurrence completed in SQLite and refresh agenda
        await (db.update(
          db.localScheduleOccurrences,
        )..where((t) => t.id.equals('occ-dyn-1'))).write(
          const LocalScheduleOccurrencesCompanion(status: Value('completed')),
        );

        final container = ProviderScope.containerOf(
          tester.element(find.byType(HomeScreen)),
        );
        await container.read(agendaControllerProvider.notifier).refresh();
        await tester.pumpAndSettle();

        // Reactively updates to 100%
        expect(find.text('1 of 1 activities completed (100%)'), findsOneWidget);
      },
    );

    testWidgets(
      '4. Quick actions and View Full Agenda links navigate to intended existing workflows',
      (tester) async {
        await tester.pumpWidget(buildSubject(screen: const HomeScreen()));
        await tester.pumpAndSettle();

        final router = GoRouter.of(tester.element(find.byType(HomeScreen)));

        // 1. Log Task quick action
        await tester.tap(find.byKey(const Key('quick_action_create_task')));
        await tester.pumpAndSettle();
        expect(find.text('Task Form Screen'), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();

        // 2. View Agenda quick action (uses go('/agenda'))
        await tester.tap(find.byKey(const Key('quick_action_view_agenda')));
        await tester.pumpAndSettle();
        expect(find.text('Agenda Screen'), findsOneWidget);
        router.go('/');
        await tester.pumpAndSettle();

        // 3. Focus Dashboard quick action (uses go('/focus'))
        await tester.tap(find.byKey(const Key('quick_action_focus')));
        await tester.pumpAndSettle();
        expect(find.text('Focus Screen'), findsOneWidget);
        router.go('/');
        await tester.pumpAndSettle();

        // 4. Movement quick action (uses push('/movement'))
        await tester.tap(find.byKey(const Key('quick_action_movement')));
        await tester.pumpAndSettle();
        expect(find.text('Movement Screen'), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();

        // 5. View Full Agenda button under Upcoming Activities (uses go('/agenda'))
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_view_full_agenda_button')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('home_view_full_agenda_button')));
        await tester.pumpAndSettle();
        expect(find.text('Agenda Screen'), findsOneWidget);
      },
    );
  });
}
