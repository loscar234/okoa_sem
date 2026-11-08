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
import 'package:mobile/shared/theme/app_theme.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class TestTimeService implements TimeService {
  final DateTime _fixedNow;
  TestTimeService(this._fixedNow);

  @override
  DateTime now() => _fixedNow;

  @override
  String currentTimeZone() => 'UTC';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthRepository mockAuthRepo;
  late MockScheduleRepository mockScheduleRepo;
  late MockTaskRepository mockTaskRepo;
  late MockPreferencesRepository mockPrefsRepo;
  late MockPlatformCapabilityService mockPlatformService;

  final fixedDate = DateTime(2026, 11, 8, 10, 0);

  const testUser = UserEntity(
    id: 'user-theme-1',
    email: 'carlos@uni.edu',
    displayName: 'Carlos Nduva',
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
    when(() => mockScheduleRepo.getAllTemplates()).thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
        .thenAnswer((_) async => []);
    when(() => mockPlatformService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
  });

  Widget createSubject({
    required List<TaskEntity> tasks,
    Color accentColor = const Color(0xFF9333EA), // Purple accent
  }) {
    when(() => mockTaskRepo.getAllTasks()).thenAnswer((_) async => tasks);

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
      ],
    );

    return ProviderScope(
      overrides: [
        timeServiceProvider.overrideWithValue(TestTimeService(fixedDate)),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
        taskRepositoryProvider.overrideWithValue(mockTaskRepo),
        preferencesRepositoryProvider.overrideWithValue(mockPrefsRepo),
        platformCapabilityServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.darkTheme(accentColor),
        routerConfig: router,
      ),
    );
  }

  group('HomeScreen Theme & Today Progress Responsiveness', () {
    testWidgets(
      '1. HomeScreen UI elements adapt to dynamic theme accent color',
      (tester) async {
        const customAccent = Color(0xFF9333EA); // Custom Purple

        final todayTask = TaskEntity(
          id: 'task-1',
          title: 'Algorithms Homework',
          description: 'Dynamic programming',
          taskType: TaskType.time,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(
          createSubject(tasks: [todayTask], accentColor: customAccent),
        );
        await tester.pumpAndSettle();

        // OKOA SEM brand title should use the theme primary accent
        final brandText = tester.widget<Text>(find.text('OKOA SEM'));
        expect(brandText.style?.color, equals(customAccent));

        // Circular progress bar valueColor should use the theme primary accent
        final indicator = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(
          (indicator.valueColor as AlwaysStoppedAnimation<Color>).value,
          equals(customAccent),
        );

        // New Task button icon should use the theme primary accent
        final newTaskIcon = tester.widget<Icon>(
          find.byIcon(Icons.add_circle_outline_rounded),
        );
        expect(newTaskIcon.color, equals(customAccent));

        // Task count text should use the theme primary accent
        final taskCountText = tester.widget<Text>(find.text('1 task'));
        expect(taskCountText.style?.color, equals(customAccent));
      },
    );

    testWidgets(
      '2. Today Progress field accurately and reactively communicates with tasks data channel',
      (tester) async {
        final task1 = TaskEntity(
          id: 'task-1',
          title: 'Study Operating Systems',
          description: 'Virtual Memory',
          taskType: TaskType.time,
          status: 'COMPLETED',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final task2 = TaskEntity(
          id: 'task-2',
          title: 'Complete Math Quiz',
          description: 'Linear Algebra',
          taskType: TaskType.application,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        final task3 = TaskEntity(
          id: 'task-3',
          title: 'Evening Run',
          description: 'Cardio fitness',
          taskType: TaskType.movement,
          status: 'PENDING',
          isArchived: false,
          createdAt: fixedDate,
          updatedAt: fixedDate,
        );

        await tester.pumpWidget(createSubject(tasks: [task1, task2, task3]));
        await tester.pumpAndSettle();

        // 1 of 3 commitments met (33%)
        expect(find.byKey(const Key('home_progress_card')), findsOneWidget);
        expect(find.text("Today's Progress"), findsOneWidget);
        expect(find.text('1 of 3 commitments met'), findsOneWidget);
        expect(find.text('33%'), findsOneWidget);
        expect(find.text('1 completed'), findsOneWidget);
        expect(find.text('2 not completed'), findsOneWidget);

        // Now simulate task2 completing and silently refreshing
        final updatedTask2 = task2.copyWith(status: 'COMPLETED');
        when(() => mockTaskRepo.getAllTasks())
            .thenAnswer((_) async => [task1, updatedTask2, task3]);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(HomeScreen)),
        );
        await container
            .read(taskListControllerProvider.notifier)
            .refreshSilently();
        await tester.pumpAndSettle();

        // Reactively updates to 2 of 3 commitments met (67%)
        expect(find.text('2 of 3 commitments met'), findsOneWidget);
        expect(find.text('67%'), findsOneWidget);
        expect(find.text('2 completed'), findsOneWidget);
        expect(find.text('1 not completed'), findsOneWidget);
      },
    );
  });
}
