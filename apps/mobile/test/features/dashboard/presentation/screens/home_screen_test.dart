import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class TestTimeService implements TimeService {
  final DateTime _fixedNow;
  final String _tz;

  TestTimeService(this._fixedNow, {this._tz = 'UTC'});

  @override
  DateTime now() => _fixedNow;

  @override
  String currentTimeZone() => _tz;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthRepository mockAuthRepo;
  late MockScheduleRepository mockScheduleRepo;
  late MockTaskRepository mockTaskRepo;
  late MockPreferencesRepository mockPrefsRepo;
  late MockPlatformCapabilityService mockPlatformService;

  final fixedDate = DateTime(2026, 10, 21, 10, 0);

  const testUser = UserEntity(
    id: 'user-1',
    email: 'alice@uni.edu',
    displayName: 'Alice Johnson',
  );

  final sampleTask1 = TaskEntity(
    id: 'task-1',
    title: 'Data Structures Revision',
    description: 'Binary trees & graphs',
    taskType: TaskType.time,
    durationMinutes: 30,
    isArchived: false,
    createdAt: fixedDate,
    updatedAt: fixedDate,
  );

  final sampleTask2 = TaskEntity(
    id: 'task-2',
    title: 'Operating Systems Lab',
    description: 'Processes & deadlocks',
    taskType: TaskType.time,
    durationMinutes: 30,
    isArchived: false,
    createdAt: fixedDate,
    updatedAt: fixedDate,
  );

  const sampleTemplate1 = ScheduleTemplateEntity(
    id: 'tpl-1',
    taskId: 'task-1',
    startTime: '09:00',
    endTime: '11:00',
    recurrenceRules: [1, 3, 5],
    timezonePolicy: 'UTC',
  );

  const sampleTemplate2 = ScheduleTemplateEntity(
    id: 'tpl-2',
    taskId: 'task-2',
    startTime: '14:00',
    endTime: '16:00',
    recurrenceRules: [1, 3, 5],
    timezonePolicy: 'UTC',
  );

  final todayCompletedOccurrence = ScheduleOccurrenceEntity(
    id: 'occ-1',
    templateId: 'tpl-1',
    scheduledDate: DateTime(2026, 10, 21, 9, 0),
    actualStartTime: DateTime(2026, 10, 21, 9, 0),
    actualEndTime: DateTime(2026, 10, 21, 11, 0),
    status: 'completed',
  );

  final todayPendingOccurrence = ScheduleOccurrenceEntity(
    id: 'occ-2',
    templateId: 'tpl-2',
    scheduledDate: DateTime(2026, 10, 21, 14, 0),
    actualStartTime: DateTime(2026, 10, 21, 14, 0),
    actualEndTime: DateTime(2026, 10, 21, 16, 0),
    status: 'pending',
  );

  final tomorrowOccurrence = ScheduleOccurrenceEntity(
    id: 'occ-3',
    templateId: 'tpl-1',
    scheduledDate: DateTime(2026, 10, 22, 9, 0),
    status: 'pending',
  );

  const defaultDeadline = PlanningDeadlineConfig(
    time: TimeOfDay(hour: 21, minute: 0),
    timezonePolicy: 'UTC',
  );

  setUpAll(() {
    registerFallbackValue(DateTime(2026, 1, 1));
  });

  setUp(() {
    mockAuthRepo = MockAuthRepository();
    mockScheduleRepo = MockScheduleRepository();
    mockTaskRepo = MockTaskRepository();
    mockPrefsRepo = MockPreferencesRepository();
    mockPlatformService = MockPlatformCapabilityService();

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockAuthRepo.logout())
        .thenAnswer((_) async => const Result.success(null));
    when(() => mockPrefsRepo.getString(any())).thenAnswer((_) async => null);
    when(() => mockPrefsRepo.getDailyPlanningDeadline())
        .thenAnswer((_) async => defaultDeadline);
    when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
        .thenAnswer((_) async => null);
    when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
        .thenAnswer((_) async => null);
    when(() => mockTaskRepo.getAllTasks()).thenAnswer((_) async => []);
    when(() => mockTaskRepo.getTaskById('task-1'))
        .thenAnswer((_) async => sampleTask1);
    when(() => mockTaskRepo.getTaskById('task-2'))
        .thenAnswer((_) async => sampleTask2);
    when(() => mockScheduleRepo.getAllTemplates()).thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getTemplateById('tpl-1'))
        .thenAnswer((_) async => sampleTemplate1);
    when(() => mockScheduleRepo.getTemplateById('tpl-2'))
        .thenAnswer((_) async => sampleTemplate2);
    when(() => mockScheduleRepo.getValidDailyPlan(any()))
        .thenAnswer((_) async => [tomorrowOccurrence]);
    when(() => mockPlatformService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
  });

  Widget createSubject({
    List<ScheduleOccurrenceEntity>? occurrences,
    List<TaskEntity>? tasks,
    UserEntity? userOverride = testUser,
    GoRouter? router,
  }) {
    final testTimeService = TestTimeService(fixedDate);

    if (occurrences != null) {
      when(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
          .thenAnswer((_) async => occurrences);
    } else {
      when(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
          .thenAnswer((_) async => []);
    }

    if (tasks != null) {
      when(() => mockTaskRepo.getAllTasks()).thenAnswer((_) async => tasks);
    } else {
      when(() => mockTaskRepo.getAllTasks()).thenAnswer((_) async => []);
    }

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => Result.success(userOverride));

    final effectiveRouter =
        router ??
        GoRouter(
          initialLocation: '/home',
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomeScreen(),
            ),
            GoRoute(
              path: '/tasks/new',
              builder: (context, state) =>
                  const Scaffold(body: Text('Task Form Page')),
            ),
            GoRoute(
              path: '/agenda',
              builder: (context, state) =>
                  const Scaffold(body: Text('Agenda Page')),
            ),
            GoRoute(
              path: '/focus',
              builder: (context, state) =>
                  const Scaffold(body: Text('Focus Page')),
            ),
            GoRoute(
              path: '/movement',
              builder: (context, state) =>
                  const Scaffold(body: Text('Movement Page')),
            ),
            GoRoute(
              path: '/planning',
              builder: (context, state) =>
                  const Scaffold(body: Text('Planning Page')),
            ),
            GoRoute(
              path: '/schedule/:id',
              builder: (context, state) => Scaffold(
                body: Text('Schedule Detail ${state.pathParameters['id']}'),
              ),
            ),
          ],
        );

    return ProviderScope(
      overrides: [
        timeServiceProvider.overrideWithValue(testTimeService),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
        taskRepositoryProvider.overrideWithValue(mockTaskRepo),
        preferencesRepositoryProvider.overrideWithValue(mockPrefsRepo),
        platformCapabilityServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
      ],
      child: MaterialApp.router(routerConfig: effectiveRouter),
    );
  }

  group('HomeScreen Unit & Widget Tests', () {
    testWidgets(
      '1. Renders OKOA SEM branding, dynamic greeting, subtitle, and circular action buttons',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(find.text('OKOA SEM'), findsOneWidget);
        expect(find.text('Hello, Alice Johnson.'), findsOneWidget);
        expect(find.text('Your day, your goals.'), findsOneWidget);
        expect(find.byKey(const Key('home_refresh_button')), findsOneWidget);
        expect(find.byKey(const Key('home_logout_button')), findsNothing);
        expect(find.byIcon(Icons.logout_rounded), findsNothing);
        expect(find.byTooltip('Logout'), findsNothing);
      },
    );

    testWidgets(
      '2. Renders default fallback greeting Carlos nduva when user displayName is empty or null',
      (tester) async {
        await tester.pumpWidget(
          createSubject(
            userOverride: const UserEntity(
              id: 'u2',
              email: 'bob@uni.edu',
              displayName: '',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hello, Carlos nduva.'), findsOneWidget);
        expect(find.text('Your day, your goals.'), findsOneWidget);
      },
    );

    testWidgets(
      '3. Accurately derives Today Progress ratio and circular percentage from occurrences',
      (tester) async {
        await tester.pumpWidget(
          createSubject(
            occurrences: [
              todayCompletedOccurrence,
              todayPendingOccurrence,
              tomorrowOccurrence,
            ],
          ),
        );
        await tester.pumpAndSettle();

        // 2 scheduled today: 1 completed, 1 pending -> 50%
        expect(find.byKey(const Key('home_progress_card')), findsOneWidget);
        expect(find.text("Today's Progress"), findsOneWidget);
        expect(find.text('1 of 2 commitments met'), findsOneWidget);
        expect(find.text('50%'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      },
    );

    testWidgets(
      '4. Displays honest zero-state when no commitments exist for today',
      (tester) async {
        await tester.pumpWidget(createSubject(occurrences: []));
        await tester.pumpAndSettle();

        expect(find.text('0 of 0 commitments met'), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
      },
    );

    testWidgets(
      '5. Quick actions: 2-button horizontal layout for New Task and Agenda',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('quick_action_create_task')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('quick_action_view_agenda')),
          findsOneWidget,
        );
        expect(find.text('New Task'), findsOneWidget);
        expect(find.text('Agenda'), findsOneWidget);

        // Tap New Task
        await tester.tap(find.byKey(const Key('quick_action_create_task')));
        await tester.pumpAndSettle();
        expect(find.text('Task Form Page'), findsOneWidget);

        // Go back
        tester.element(find.text('Task Form Page')).pop();
        await tester.pumpAndSettle();

        // Tap Agenda
        await tester.tap(find.byKey(const Key('quick_action_view_agenda')));
        await tester.pumpAndSettle();
        expect(find.text('Agenda Page'), findsOneWidget);
      },
    );

    testWidgets(
      '6. Tomorrow is unwritten card renders with lock icon and navigates to planning',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home_tomorrow_unwritten_card')),
          findsOneWidget,
        );
        expect(find.text('Tomorrow is unwritten'), findsOneWidget);
        expect(
          find.text("Tap to configure tomorrow's schedule."),
          findsOneWidget,
        );

        // Tap card
        await tester.tap(find.byKey(const Key('home_tomorrow_unwritten_card')));
        await tester.pumpAndSettle();
        expect(find.text('Planning Page'), findsOneWidget);
      },
    );

    testWidgets(
      '7. Movement & Activity section renders Open Movement Tracker and navigates',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(find.text('MOVEMENT & ACTIVITY'), findsOneWidget);
        expect(find.text('Open Movement Tracker'), findsOneWidget);
        expect(find.text('Track physical activity & GPS.'), findsOneWidget);
        expect(find.byKey(const Key('quick_action_movement')), findsOneWidget);

        // Tap movement tracker card
        await tester.tap(find.byKey(const Key('quick_action_movement')));
        await tester.pumpAndSettle();
        expect(find.text('Movement Page'), findsOneWidget);
      },
    );

    testWidgets(
      '8. HomeScreen does not render a logout button or trigger logout from header',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('home_logout_button')), findsNothing);
        expect(find.byIcon(Icons.logout_rounded), findsNothing);
        expect(find.text('Logout'), findsNothing);
        verifyNever(() => mockAuthRepo.logout());
      },
    );

    testWidgets(
      '9. Renders without overflow on narrow screens with large text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320 * 2.0, 640 * 2.0);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.4),
            ),
            child: createSubject(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('home_screen')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '10. Actively derives Today Progress from actual tasks created in the application, including completed and not completed counts',
      (tester) async {
        final taskCompleted = TaskEntity(
          id: 'task-c1',
          title: 'Math Study',
          description: 'Calculus derivatives',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final taskPending = TaskEntity(
          id: 'task-p1',
          title: 'Physics Lab',
          description: 'Optics experiment',
          taskType: TaskType.application,
          durationMinutes: 30,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(
          createSubject(tasks: [taskCompleted, taskPending]),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('home_progress_card')), findsOneWidget);
        expect(find.text("Today's Progress"), findsOneWidget);
        expect(find.text('1 of 2 commitments met'), findsOneWidget);
        expect(find.text('50%'), findsOneWidget);
        expect(find.text('1 completed'), findsOneWidget);
        expect(find.text('1 not completed'), findsOneWidget);
      },
    );

    testWidgets(
      "11. Displays Today's Commitments section when tasks exist, showing task details and action item",
      (tester) async {
        final taskToday = TaskEntity(
          id: 'task-active-1',
          title: 'Compiler Design',
          description: 'Lexical analysis & AST',
          taskType: TaskType.time,
          startTime: '10:00',
          durationMinutes: 45,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(createSubject(tasks: [taskToday]));
        await tester.pumpAndSettle();

        expect(find.text("TODAY'S COMMITMENTS"), findsOneWidget);
        expect(find.text('1 task'), findsOneWidget);
        expect(find.text('Compiler Design'), findsOneWidget);
        expect(
          find.byKey(const Key('home_task_item_task-active-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('toggle_task_completion_task-active-1')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '12. Historical tasks exclusion: tasks from yesterday and 2 days ago are excluded from commitments',
      (tester) async {
        final taskYesterday = TaskEntity(
          id: 'task-yesterday',
          title: 'Past Task Yesterday',
          description: '',
          dateKey: '2026-10-20',
          taskType: TaskType.time,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final taskTwoDaysAgo = TaskEntity(
          id: 'task-2days-ago',
          title: 'Past Task Two Days Ago',
          description: '',
          dateKey: '2026-10-19',
          taskType: TaskType.time,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final taskToday = TaskEntity(
          id: 'task-today-12',
          title: 'Active Today Task',
          description: '',
          dateKey: '2026-10-21',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(
          createSubject(tasks: [taskYesterday, taskTwoDaysAgo, taskToday]),
        );
        await tester.pumpAndSettle();

        expect(find.text('Past Task Yesterday'), findsNothing);
        expect(find.text('Past Task Two Days Ago'), findsNothing);
        expect(find.text('Active Today Task'), findsOneWidget);

        expect(find.text('0 of 1 commitments met'), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
        expect(find.text('1 task'), findsOneWidget);
      },
    );

    testWidgets(
      '13. Future tasks exclusion: tasks scheduled for tomorrow are excluded from commitments and progress',
      (tester) async {
        final taskTomorrow = TaskEntity(
          id: 'task-tomorrow',
          title: 'Future Task Tomorrow',
          description: '',
          dateKey: '2026-10-22',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final taskToday = TaskEntity(
          id: 'task-today-13',
          title: 'Today Task 13',
          description: '',
          dateKey: '2026-10-21',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(
          createSubject(tasks: [taskTomorrow, taskToday]),
        );
        await tester.pumpAndSettle();

        expect(find.text('Future Task Tomorrow'), findsNothing);
        expect(find.text('Today Task 13'), findsOneWidget);
        expect(find.text('1 of 1 commitments met'), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);
      },
    );

    testWidgets(
      '14. Progress percentage is derived strictly from today tasks: completed yesterday + pending today gives 0%',
      (tester) async {
        final completedYesterday = TaskEntity(
          id: 'task-c-yesterday',
          title: 'Finished Yesterday',
          description: '',
          dateKey: '2026-10-20',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final pendingToday = TaskEntity(
          id: 'task-p-today',
          title: 'Due Today',
          description: '',
          dateKey: '2026-10-21',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(
          createSubject(tasks: [completedYesterday, pendingToday]),
        );
        await tester.pumpAndSettle();

        expect(find.text('0 of 1 commitments met'), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
        expect(find.text('1 not completed'), findsOneWidget);
        expect(find.text('Finished Yesterday'), findsNothing);
      },
    );

    testWidgets(
      '15. Date boundary separation: only today occurrences in [startOfToday, startOfTomorrow) are included',
      (tester) async {
        final yesterdayTask = TaskEntity(
          id: 'task-d-yesterday',
          title: 'Yesterday Boundary',
          description: '',
          dateKey: '2026-10-20',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final todayTask1 = TaskEntity(
          id: 'task-d-today-1',
          title: 'Today Task One',
          description: '',
          dateKey: '2026-10-21',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final todayTask2 = TaskEntity(
          id: 'task-d-today-2',
          title: 'Today Task Two',
          description: '',
          dateKey: '2026-10-21',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final tomorrowTask = TaskEntity(
          id: 'task-d-tomorrow',
          title: 'Tomorrow Boundary',
          description: '',
          dateKey: '2026-10-22',
          taskType: TaskType.time,
          durationMinutes: 30,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(
          createSubject(
            tasks: [yesterdayTask, todayTask1, todayTask2, tomorrowTask],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Yesterday Boundary'), findsNothing);
        expect(find.text('Tomorrow Boundary'), findsNothing);
        expect(find.text('Today Task One'), findsOneWidget);
        expect(find.text('Today Task Two'), findsOneWidget);
        expect(find.text('2 tasks'), findsOneWidget);
        expect(find.text('1 of 2 commitments met'), findsOneWidget);
        expect(find.text('50%'), findsOneWidget);
      },
    );
  });
}
