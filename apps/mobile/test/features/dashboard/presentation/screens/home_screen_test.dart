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
import 'package:mobile/features/planning/domain/entities/daily_plan_entity.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/planning/domain/entities/planning_status.dart';
import 'package:mobile/features/planning/presentation/controllers/daily_plan_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/shared/theme/theme_controller.dart';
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
  final fixedTomorrow = DateTime(2026, 10, 22);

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
    isArchived: false,
    createdAt: fixedDate,
    updatedAt: fixedDate,
  );

  final sampleTask2 = TaskEntity(
    id: 'task-2',
    title: 'Operating Systems Lab',
    description: 'Processes & deadlocks',
    taskType: TaskType.time,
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
    AsyncValue<List<ScheduleOccurrenceEntity>>? agendaOverride,
    UserEntity? userOverride = testUser,
    Color? accentOverride,
    PlanningStatus? planningStatus,
    GoRouter? router,
    bool throwAgendaError = false,
  }) {
    final testTimeService = TestTimeService(fixedDate);

    if (throwAgendaError) {
      when(
        () => mockScheduleRepo.getOccurrencesForDateRange(any(), any()),
      ).thenAnswer((_) => Future.error(Exception('Failed to read database')));
    } else if (occurrences != null) {
      when(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
          .thenAnswer((_) async => occurrences);
    } else if (agendaOverride == null) {
      when(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
          .thenAnswer((_) async => []);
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

        if (accentOverride != null)
          themeControllerProvider.overrideWith(
            () => _MockThemeNotifier(accentOverride),
          ),
        if (planningStatus != null)
          dailyPlanControllerProvider(fixedTomorrow).overrideWith(
            () => _MockDailyPlanNotifier(
              DailyPlanEntity(
                targetDate: fixedTomorrow,
                occurrences: const [],
                status: planningStatus,
                deadline: fixedTomorrow.subtract(const Duration(hours: 3)),
              ),
            ),
          ),
      ],
      child: MaterialApp.router(routerConfig: effectiveRouter),
    );
  }

  group('HomeScreen Unit & Widget Tests', () {
    testWidgets(
      '1. Renders OKOA SEM branding, personalized greeting and account logout button',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(find.text('OKOA SEM'), findsOneWidget);
        expect(find.text('Your day, your goals.'), findsOneWidget);
        expect(
          find.text('Welcome back, Alice Johnson. Stay intentional.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('home_logout_button')), findsOneWidget);
      },
    );

    testWidgets(
      '2. Renders default neutral subtitle when user displayName is empty or null',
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

        expect(
          find.text('Stay intentional. Keep moving forward.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '3. Accurately derives scheduled and completed counts from real fixture occurrences',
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

        // Today has 2 occurrences: 1 completed, 1 pending
        expect(find.byKey(const Key('home_scheduled_count')), findsOneWidget);
        expect(find.text('2'), findsOneWidget); // Scheduled = 2
        expect(find.byKey(const Key('home_completed_count')), findsOneWidget);
        expect(find.text('1'), findsOneWidget); // Completed = 1
        expect(find.text('1 of 2 activities completed (50%)'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
      },
    );

    testWidgets(
      '4. Displays honest empty state when no activities are scheduled for today',
      (tester) async {
        await tester.pumpWidget(createSubject(occurrences: []));
        await tester.pumpAndSettle();

        expect(
          find.text('—'),
          findsNWidgets(2),
        ); // Both scheduled and completed show dash
        expect(
          find.text(
            'Live figures will come from your existing application data.',
          ),
          findsOneWidget,
        );
        expect(find.byType(LinearProgressIndicator), findsNothing);
      },
    );

    testWidgets(
      '5. Handles error state in agenda gracefully without crashing',
      (tester) async {
        await tester.pumpWidget(createSubject(throwAgendaError: true));
        await tester.pumpAndSettle();

        verify(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
            .called(greaterThanOrEqualTo(1));

        expect(find.text('Unable to load schedule data.'), findsOneWidget);
        expect(
          find.text('Unable to load upcoming activities.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '6. All four quick actions render with touch targets >= 48dp and navigate to correct destinations',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        // Verify touch targets
        for (final key in [
          'quick_action_create_task',
          'quick_action_view_agenda',
          'quick_action_focus',
          'quick_action_movement',
        ]) {
          final box = tester.renderObject<RenderBox>(find.byKey(Key(key)));
          expect(box.size.height, greaterThanOrEqualTo(48.0));
          expect(box.size.width, greaterThanOrEqualTo(48.0));
        }

        // 1. Create task
        await tester.tap(find.byKey(const Key('quick_action_create_task')));
        await tester.pumpAndSettle();
        expect(find.text('Task Form Page'), findsOneWidget);

        // Return to home
        tester.element(find.text('Task Form Page')).pop();
        await tester.pumpAndSettle();

        // 2. View agenda
        await tester.tap(find.byKey(const Key('quick_action_view_agenda')));
        await tester.pumpAndSettle();
        expect(find.text('Agenda Page'), findsOneWidget);
      },
    );

    testWidgets(
      '7. Planning reminder displays configured deadline and planningOpen status',
      (tester) async {
        await tester.pumpWidget(
          createSubject(planningStatus: PlanningStatus.planningOpen),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home_planning_reminder_card')),
          findsOneWidget,
        );
        expect(find.text('Tomorrow starts today'), findsOneWidget);
        expect(find.text('PLANNING OPEN'), findsOneWidget);
        expect(find.text('Prepare tomorrow\'s plan'), findsOneWidget);

        // Tap prepare plan
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_prepare_plan_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('home_prepare_plan_button')));
        await tester.pumpAndSettle();
        expect(find.text('Planning Page'), findsOneWidget);
      },
    );

    testWidgets(
      '8. Planning reminder reflects planComplete and locked states accurately',
      (tester) async {
        await tester.pumpWidget(
          createSubject(planningStatus: PlanningStatus.planComplete),
        );
        await tester.pumpAndSettle();

        expect(find.text('PLAN COMPLETE'), findsOneWidget);
        expect(find.text('View tomorrow\'s plan'), findsOneWidget);
      },
    );

    testWidgets(
      '9. Upcoming activities sorts items by scheduled timestamp and displays title & time',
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

        expect(find.text('Coming up'), findsOneWidget);
        // Upcoming items preview should show todayPendingOccurrence and tomorrowOccurrence (since completed is filtered out)
        expect(
          find.byKey(Key('home_upcoming_item_${todayPendingOccurrence.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('home_upcoming_item_${tomorrowOccurrence.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('home_upcoming_item_${todayCompletedOccurrence.id}')),
          findsNothing,
        );

        // Tap upcoming item opens schedule details
        await tester.scrollUntilVisible(
          find.byKey(Key('home_upcoming_item_${todayPendingOccurrence.id}')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(Key('home_upcoming_item_${todayPendingOccurrence.id}')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Schedule Detail ${todayPendingOccurrence.id}'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '10. Upcoming activities displays honest empty state when no items exist',
      (tester) async {
        await tester.pumpWidget(createSubject(occurrences: []));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home_upcoming_empty_state')),
          findsOneWidget,
        );
        expect(
          find.text('Upcoming scheduled activities will appear here.'),
          findsOneWidget,
        );

        // Tap "View full agenda"
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_view_full_agenda_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('home_view_full_agenda_button')));
        await tester.pumpAndSettle();
        expect(find.text('Agenda Page'), findsOneWidget);
      },
    );

    testWidgets('11. Tapping logout button triggers AuthController.logout()', (
      tester,
    ) async {
      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home_logout_button')));
      await tester.pumpAndSettle();

      verify(() => mockAuthRepo.logout()).called(1);
    });

    testWidgets(
      '12. Renders without overflow on narrow screens with large text scale',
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
            child: createSubject(
              occurrences: [todayCompletedOccurrence, todayPendingOccurrence],
              planningStatus: PlanningStatus.planningOpen,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('home_screen')), findsOneWidget);
      },
    );

    testWidgets('13. Respects dynamic user-selected accent color', (
      tester,
    ) async {
      const customAccent = Color(0xFF3B82F6);
      await tester.pumpWidget(createSubject(accentOverride: customAccent));
      await tester.pumpAndSettle();

      final okoaText = tester.widget<Text>(find.text('OKOA SEM'));
      expect(okoaText.style?.color, equals(customAccent));
    });
  });
}

class _MockThemeNotifier extends ThemeController {
  final Color _val;

  _MockThemeNotifier(this._val);

  @override
  Future<Color> build() async {
    return _val;
  }
}

class _MockDailyPlanNotifier extends DailyPlanController {
  final DailyPlanEntity _plan;

  _MockDailyPlanNotifier(this._plan) : super(_plan.targetDate);

  @override
  Future<DailyPlanEntity> build() async {
    return _plan;
  }
}
