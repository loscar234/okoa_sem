import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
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
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/tasks/presentation/controllers/task_list_controller.dart';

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

  // Keep the fixture away from midnight so "today" remains deterministic in CI.
  final now = DateTime(2026, 6, 15, 10);

  const testUser = UserEntity(
    id: 'user-1',
    email: 'student@university.edu',
    displayName: 'Carlos Nduva',
    createdAt: null,
  );

  setUpAll(() {
    registerFallbackValue(DateTime(2026, 1, 1));
    registerFallbackValue(
      TaskEntity(
        id: 'fallback-task',
        title: 'fallback',
        description: 'fallback',
        taskType: TaskType.time,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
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
        .thenAnswer((_) async => null);
    when(() => mockPrefsRepo.getDailyPlanCompletion(any()))
        .thenAnswer((_) async => null);
    when(() => mockPrefsRepo.getDailyPlanMissedAt(any()))
        .thenAnswer((_) async => null);
    when(() => mockTaskRepo.getAllTasks()).thenAnswer((_) async => []);
    when(() => mockTaskRepo.updateTask(any())).thenAnswer((_) async {});
    when(() => mockScheduleRepo.getAllTemplates()).thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getValidDailyPlan(any()))
        .thenAnswer((_) async => []);
    when(() => mockPlatformService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
  });

  Widget createSubject({required List<TaskEntity> tasks, GoRouter? router}) {
    final testTimeService = TestTimeService(now);
    when(() => mockTaskRepo.getAllTasks()).thenAnswer((_) async => tasks);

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
              path: '/tasks/edit/:id',
              builder: (context, state) => Scaffold(
                body: Text('Edit Task Page ${state.pathParameters['id']}'),
              ),
            ),
            GoRoute(
              path: '/tasks/new',
              builder: (context, state) =>
                  const Scaffold(body: Text('New Task Page')),
            ),
            GoRoute(
              path: '/agenda',
              builder: (context, state) =>
                  const Scaffold(body: Text('Agenda Page')),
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

  TaskEntity createTodayTask({
    required String id,
    required String title,
    String status = 'PENDING',
    bool isArchived = false,
    bool isFuture = true,
  }) {
    final currentNow = now;
    final targetTime = isFuture
        ? currentNow.add(const Duration(hours: 2))
        : currentNow.subtract(const Duration(hours: 2));
    final targetDateKey =
        '${targetTime.year.toString().padLeft(4, '0')}-${targetTime.month.toString().padLeft(2, '0')}-${targetTime.day.toString().padLeft(2, '0')}';
    final timeStr =
        '${targetTime.hour.toString().padLeft(2, '0')}:${targetTime.minute.toString().padLeft(2, '0')}';

    return TaskEntity(
      id: id,
      title: title,
      description: 'Study description',
      taskType: TaskType.time,
      dateKey: targetDateKey,
      startTime: timeStr,
      durationMinutes: 60,
      status: status,
      isArchived: isArchived,
      createdAt: currentNow,
      updatedAt: currentNow,
    );
  }

  group("Today's Commitments Lockdown & Read-Only Status Tests", () {
    testWidgets('Test 1 — Incomplete task displays the incomplete indicator', (
      tester,
    ) async {
      final incompleteTask = createTodayTask(
        id: 'task-incomplete-1',
        title: 'Operating Systems',
        status: 'PENDING',
        isFuture: true,
      );

      await tester.pumpWidget(createSubject(tasks: [incompleteTask]));
      await tester.pumpAndSettle();

      expect(find.text("TODAY'S COMMITMENTS"), findsOneWidget);
      expect(find.text('Operating Systems'), findsOneWidget);

      final indicatorFinder = find.byKey(
        const Key('task_completion_status_task-incomplete-1'),
      );
      expect(indicatorFinder, findsOneWidget);

      // Verify the indicator is an Icon with radio_button_unchecked_rounded
      final iconFinder = find.descendant(
        of: indicatorFinder,
        matching: find.byType(Icon),
      );
      expect(iconFinder, findsOneWidget);

      final Icon iconWidget = tester.widget(iconFinder);
      expect(iconWidget.icon, Icons.radio_button_unchecked_rounded);

      // Verify it is NOT an interactive button / IconButton
      expect(
        find.descendant(of: indicatorFinder, matching: find.byType(IconButton)),
        findsNothing,
      );
    });

    testWidgets(
      'Test 2 — Completed task automatically displays the completed indicator',
      (tester) async {
        final completedTask = createTodayTask(
          id: 'task-completed-1',
          title: 'Distributed Systems',
          status: 'COMPLETED',
          isFuture: true,
        );

        await tester.pumpWidget(createSubject(tasks: [completedTask]));
        await tester.pumpAndSettle();

        expect(find.text("TODAY'S COMMITMENTS"), findsOneWidget);
        expect(find.text('Distributed Systems'), findsOneWidget);

        final indicatorFinder = find.byKey(
          const Key('task_completion_status_task-completed-1'),
        );
        expect(indicatorFinder, findsOneWidget);

        final iconFinder = find.descendant(
          of: indicatorFinder,
          matching: find.byType(Icon),
        );
        expect(iconFinder, findsOneWidget);

        final Icon iconWidget = tester.widget(iconFinder);
        expect(iconWidget.icon, Icons.check_circle_rounded);
        expect(iconWidget.color, const Color(0xFF10B981));
      },
    );

    testWidgets(
      'Test 3 — No manual completion: tapping indicator never marks task completed or triggers repository mutation',
      (tester) async {
        final incompleteTask = createTodayTask(
          id: 'task-locked-1',
          title: 'Database Architecture',
          status: 'PENDING',
          isFuture: true,
        );

        await tester.pumpWidget(createSubject(tasks: [incompleteTask]));
        await tester.pumpAndSettle();

        final indicatorFinder = find.byKey(
          const Key('task_completion_status_task-locked-1'),
        );
        expect(indicatorFinder, findsOneWidget);

        // Attempt to tap the indicator directly
        await tester.tap(indicatorFinder);
        await tester.pumpAndSettle();

        // Verify no task update was ever called on the repository
        verifyNever(() => mockTaskRepo.updateTask(any()));

        // Verify the indicator remains incomplete
        final Icon iconWidget = tester.widget(
          find.descendant(of: indicatorFinder, matching: find.byType(Icon)),
        );
        expect(iconWidget.icon, Icons.radio_button_unchecked_rounded);
        expect(iconWidget.icon, isNot(Icons.check_circle_rounded));
      },
    );

    testWidgets(
      'Test 4 — Automatic update: changing underlying verified state updates Home Dashboard to completed state',
      (tester) async {
        final taskInitial = createTodayTask(
          id: 'task-reactive-1',
          title: 'Algorithms Revision',
          status: 'PENDING',
          isFuture: true,
        );

        final taskVerifiedCompleted = createTodayTask(
          id: 'task-reactive-1',
          title: 'Algorithms Revision',
          status: 'COMPLETED',
          isFuture: true,
        );

        // Start with pending task
        when(() => mockTaskRepo.getAllTasks())
            .thenAnswer((_) async => [taskInitial]);

        await tester.pumpWidget(createSubject(tasks: [taskInitial]));
        await tester.pumpAndSettle();

        // Initially incomplete
        final indicatorFinder = find.byKey(
          const Key('task_completion_status_task-reactive-1'),
        );
        expect(indicatorFinder, findsOneWidget);
        Icon iconWidget = tester.widget(
          find.descendant(of: indicatorFinder, matching: find.byType(Icon)),
        );
        expect(iconWidget.icon, Icons.radio_button_unchecked_rounded);

        // Simulate system verification completing the task
        when(() => mockTaskRepo.getAllTasks())
            .thenAnswer((_) async => [taskVerifiedCompleted]);

        // Re-trigger task list refresh through Riverpod provider
        final element = tester.element(find.byType(HomeScreen));
        final container = ProviderScope.containerOf(element);
        await container.read(taskListControllerProvider.notifier).loadTasks();
        await tester.pumpAndSettle();

        // Home Dashboard automatically shows completed state
        iconWidget = tester.widget(
          find.descendant(of: indicatorFinder, matching: find.byType(Icon)),
        );
        expect(iconWidget.icon, Icons.check_circle_rounded);
        expect(iconWidget.color, const Color(0xFF10B981));
      },
    );

    testWidgets(
      'Test 5 — Existing navigation: tapping the commitment card opens task details/edit',
      (tester) async {
        final task = createTodayTask(
          id: 'task-nav-1',
          title: 'Compiler Construction',
          status: 'PENDING',
          isFuture: true,
        );

        await tester.pumpWidget(createSubject(tasks: [task]));
        await tester.pumpAndSettle();

        final cardFinder = find.byKey(const Key('home_task_item_task-nav-1'));
        expect(cardFinder, findsOneWidget);

        await tester.tap(cardFinder);
        await tester.pumpAndSettle();

        expect(find.text('Edit Task Page task-nav-1'), findsOneWidget);
      },
    );

    testWidgets(
      'Test 6 — Multiple commitments: one completed task does not affect status of other tasks',
      (tester) async {
        final taskCompleted = createTodayTask(
          id: 'task-multi-1',
          title: 'Machine Learning',
          status: 'COMPLETED',
          isFuture: true,
        );

        final taskIncomplete = createTodayTask(
          id: 'task-multi-2',
          title: 'Computer Networks',
          status: 'PENDING',
          isFuture: true,
        );

        await tester.pumpWidget(
          createSubject(tasks: [taskCompleted, taskIncomplete]),
        );
        await tester.pumpAndSettle();

        // Verify task 1 is COMPLETED
        final indicator1 = find.byKey(
          const Key('task_completion_status_task-multi-1'),
        );
        final Icon icon1 = tester.widget(
          find.descendant(of: indicator1, matching: find.byType(Icon)),
        );
        expect(icon1.icon, Icons.check_circle_rounded);
        expect(icon1.color, const Color(0xFF10B981));

        // Verify task 2 remains INCOMPLETE
        final indicator2 = find.byKey(
          const Key('task_completion_status_task-multi-2'),
        );
        final Icon icon2 = tester.widget(
          find.descendant(of: indicator2, matching: find.byType(Icon)),
        );
        expect(icon2.icon, Icons.radio_button_unchecked_rounded);
        expect(icon2.color, const Color(0xFF9CA3AF));
      },
    );
  });
}
