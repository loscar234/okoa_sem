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
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_policy_result.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/entities/user_enforcement_status.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/enforcement/presentation/screens/focus_dashboard_screen.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/presentation/controllers/movement_tracking_controller.dart';
import 'package:mobile/features/movement/presentation/controllers/movement_tracking_state.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/shared/theme/app_theme.dart';

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class TestTimeService implements TimeService {
  final DateTime _fixedNow;
  TestTimeService(this._fixedNow);

  @override
  DateTime now() => _fixedNow;

  @override
  String currentTimeZone() => 'UTC';
}

/// Fake [EnforcementHealthController] tracking method calls and providing synchronous initial health.
class FakeEnforcementHealthController extends EnforcementHealthController {
  final EnforcementHealth initialHealth;
  int requestSettingsCallCount = 0;
  int checkHealthCallCount = 0;

  FakeEnforcementHealthController(this.initialHealth);

  @override
  Future<EnforcementHealth> build() async => initialHealth;

  @override
  Future<void> requestAccessibilitySettings() async {
    requestSettingsCallCount++;
  }

  @override
  Future<void> checkHealth() async {
    checkHealthCallCount++;
  }
}

/// Fake [EnforcementController] providing configured active tasks and policy results.
class FakeEnforcementController extends EnforcementController {
  final EnforcementPolicyResult initialPolicy;
  final TaskEntity? activeTask;
  int refreshCallCount = 0;

  FakeEnforcementController({
    this.initialPolicy = const EnforcementPolicyResult.idle(),
    this.activeTask,
  });

  @override
  TaskEntity? get currentActiveTask => activeTask;

  @override
  Future<EnforcementPolicyResult> build() async => initialPolicy;

  @override
  Future<void> refreshEnforcement() async {
    refreshCallCount++;
  }
}

/// Fake [MovementTrackingController] providing movement tracking states.
class FakeMovementTrackingController extends MovementTrackingController {
  final MovementTrackingState initialState;
  FakeMovementTrackingController(this.initialState);

  @override
  Future<MovementTrackingState> build() async => initialState;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockTaskRepository mockTaskRepo;
  late MockScheduleRepository mockScheduleRepo;
  late MockAuthRepository mockAuthRepo;
  late MockPreferencesRepository mockPrefsRepo;
  late MockPlatformCapabilityService mockPlatformService;
  late MockEnforcementPlatformService mockEnforcementPlatformService;

  // Fixed test instant: 2026-11-08 at 10:15 AM
  final fixedNow = DateTime(2026, 11, 8, 10, 15);

  const testUser = UserEntity(
    id: 'user-focus-1',
    email: 'student@university.edu',
    displayName: 'Carlos Nduva',
  );

  setUp(() {
    mockTaskRepo = MockTaskRepository();
    mockScheduleRepo = MockScheduleRepository();
    mockAuthRepo = MockAuthRepository();
    mockPrefsRepo = MockPreferencesRepository();
    mockPlatformService = MockPlatformCapabilityService();
    mockEnforcementPlatformService = MockEnforcementPlatformService();

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockPrefsRepo.getString(any())).thenAnswer((_) async => null);
    when(() => mockScheduleRepo.getAllTemplates()).thenAnswer((_) async => []);
    when(() => mockScheduleRepo.getOccurrencesForDateRange(any(), any()))
        .thenAnswer((_) async => []);
    when(() => mockPlatformService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
    when(() => mockEnforcementPlatformService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockEnforcementPlatformService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);
  });

  Widget createSubject({
    required List<TaskEntity> tasks,
    UserEnforcementStatus enforcementStatus =
        UserEnforcementStatus.noRestrictionScheduled,
    EnforcementHealth health = EnforcementHealth.enabled,
    TaskEntity? activeTask,
    MovementTrackingState? movementState,
    FakeEnforcementHealthController? healthController,
    FakeEnforcementController? enforcementController,
    Color accentColor = const Color(0xFF10B981),
    String? navigatedRoute,
    void Function(String route)? onNavigate,
  }) {
    when(() => mockTaskRepo.getAllTasks()).thenAnswer((_) async => tasks);

    final actualHealthController =
        healthController ?? FakeEnforcementHealthController(health);
    final actualEnforcementController =
        enforcementController ??
        FakeEnforcementController(
          activeTask: activeTask,
          initialPolicy: EnforcementPolicyResult(
            status: enforcementStatus == UserEnforcementStatus.protectionActive
                ? EnforcementStatus.active
                : EnforcementStatus.idle,
            restrictedApps: activeTask?.restrictedApps.toSet() ?? const {},
            permittedApps: const {},
          ),
        );
    final actualMovementController = FakeMovementTrackingController(
      movementState ?? const MovementTrackingState(),
    );

    final router = GoRouter(
      initialLocation: '/focus',
      routes: [
        GoRoute(
          path: '/focus',
          builder: (context, state) => const FocusDashboardScreen(),
        ),
        GoRoute(
          path: '/agenda',
          builder: (context, state) {
            onNavigate?.call('/agenda');
            return const Scaffold(body: Text('Agenda Screen Destination'));
          },
        ),
        GoRoute(
          path: '/tasks/new',
          builder: (context, state) {
            onNavigate?.call('/tasks/new');
            return const Scaffold(body: Text('New Task Destination'));
          },
        ),
        GoRoute(
          path: '/permissions',
          builder: (context, state) {
            onNavigate?.call('/permissions');
            return const Scaffold(body: Text('Permissions Destination'));
          },
        ),
        GoRoute(
          path: '/movement',
          builder: (context, state) {
            final taskTitle = state.uri.queryParameters['taskTitle'] ?? '';
            onNavigate?.call('/movement?taskTitle=$taskTitle');
            return Scaffold(body: Text('Movement Destination: $taskTitle'));
          },
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        timeServiceProvider.overrideWithValue(TestTimeService(fixedNow)),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
        taskRepositoryProvider.overrideWithValue(mockTaskRepo),
        preferencesRepositoryProvider.overrideWithValue(mockPrefsRepo),
        platformCapabilityServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockEnforcementPlatformService,
        ),
        enforcementHealthControllerProvider.overrideWith(
          () => actualHealthController,
        ),
        enforcementControllerProvider.overrideWith(
          () => actualEnforcementController,
        ),
        userEnforcementStatusProvider.overrideWithValue(enforcementStatus),
        movementTrackingControllerProvider.overrideWith(
          () => actualMovementController,
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.darkTheme(accentColor),
        routerConfig: router,
      ),
    );
  }

  group('FocusDashboardScreen Suite', () {
    testWidgets(
      '1. Renders Focus tab header, health card, and idle state when no task is active',
      (tester) async {
        await tester.pumpWidget(createSubject(tasks: []));
        await tester.pumpAndSettle();

        // 1. Header elements
        expect(find.text('FOCUS'), findsOneWidget);
        expect(find.text('Focus & Protection'), findsOneWidget);
        expect(find.byKey(const Key('focus_refresh_button')), findsOneWidget);

        // 2. Protection Health section (default: Protection Ready)
        expect(
          find.byKey(const Key('focus_protection_health_card')),
          findsOneWidget,
        );
        expect(find.text('Protection Ready'), findsOneWidget);
        expect(find.text('READY'), findsOneWidget);

        // 3. Primary Active card in Idle state
        expect(
          find.byKey(const Key('focus_primary_active_card')),
          findsOneWidget,
        );
        expect(find.text('No Active Focus Session'), findsOneWidget);
        expect(find.text("You're currently free."), findsOneWidget);
        expect(
          find.byKey(const Key('focus_idle_view_agenda_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('focus_idle_schedule_task_button')),
          findsOneWidget,
        );

        // 4. Up Next section
        expect(find.byKey(const Key('focus_up_next_section')), findsOneWidget);
        expect(
          find.text('No more commitments scheduled for today.'),
          findsOneWidget,
        );

        // 5. Today's Focus summary (empty)
        expect(
          find.byKey(const Key('focus_today_summary_section')),
          findsOneWidget,
        );
        expect(
          find.text(
            'No verified focus activity recorded yet today. Completed sessions will automatically appear here.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '2. Idle card shows upcoming task teaser and navigates to Agenda and New Task',
      (tester) async {
        final upcomingTask = TaskEntity(
          id: 'task-upcoming-1',
          title: 'Compiler Design Lecture',
          description: 'Lexical analysis parsing',
          taskType: TaskType.time,
          startTime: '11:00',
          durationMinutes: 60,
          dateKey: '2026-11-08',
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        String? navigatedTo;
        await tester.pumpWidget(
          createSubject(
            tasks: [upcomingTask],
            onNavigate: (route) => navigatedTo = route,
          ),
        );
        await tester.pumpAndSettle();

        // Teaser text inside idle card
        expect(
          find.text('Up next: Compiler Design Lecture (11:00)'),
          findsOneWidget,
        );

        // Tap View Agenda
        await tester.tap(
          find.byKey(const Key('focus_idle_view_agenda_button')),
        );
        await tester.pumpAndSettle();
        expect(navigatedTo, equals('/agenda'));
      },
    );

    testWidgets(
      '3. Active app restriction task renders title, time window, progress, and commitment details',
      (tester) async {
        final activeTask = TaskEntity(
          id: 'task-active-app-1',
          title: 'Algorithms Deep Focus',
          description: 'Solving dynamic programming problems',
          taskType: TaskType.application,
          restrictedApps: const [
            'com.instagram.android',
            'com.zhiliaoapp.musically',
          ],
          startTime: '10:00',
          durationMinutes: 60,
          dateKey: '2026-11-08',
          overrideCount: 1,
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        await tester.pumpWidget(
          createSubject(
            tasks: [activeTask],
            activeTask: activeTask,
            enforcementStatus: UserEnforcementStatus.protectionActive,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Primary card displays active app restriction
        expect(find.text('APP RESTRICTION'), findsOneWidget);
        expect(find.text('ACTIVE NOW'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('focus_primary_active_card')),
            matching: find.text('Algorithms Deep Focus'),
          ),
          findsOneWidget,
        );
        expect(
          find.text('Solving dynamic programming problems'),
          findsOneWidget,
        );
        expect(find.text('10:00 - 11:00'), findsWidgets);
        expect(find.text('45 mins remaining'), findsOneWidget);
        expect(
          find.byKey(const Key('focus_time_progress_indicator')),
          findsOneWidget,
        );
        expect(find.text('Protected by OKOA SEM'), findsOneWidget);

        // 2. Commitment details section renders
        expect(
          find.byKey(const Key('focus_commitment_details_section')),
          findsOneWidget,
        );
        expect(find.text('App Restriction Block'), findsOneWidget);
        expect(find.text('Restricted Applications (2)'), findsOneWidget);
        expect(
          find.text('android'),
          findsOneWidget,
        ); // from package label split
        expect(find.text('musically'), findsOneWidget);
        expect(find.text('1 of 3 used'), findsOneWidget);
      },
    );

    testWidgets(
      '4. Active movement task renders steps progress, remaining steps, and Continue Movement button',
      (tester) async {
        final movementTask = TaskEntity(
          id: 'task-active-move-1',
          title: 'Campus Perimeter Walk',
          description: 'Cardio focus session',
          taskType: TaskType.movement,
          targetSteps: 3000,
          startTime: '10:00',
          durationMinutes: 45,
          dateKey: '2026-11-08',
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        const movementState = MovementTrackingState(
          occurrenceId: 'occ-move-123',
          status: MovementSessionStatus.tracking,
          accumulatedSteps: 1200,
          targetSteps: 3000,
        );

        String? navigatedTo;
        await tester.pumpWidget(
          createSubject(
            tasks: [movementTask],
            activeTask: movementTask,
            movementState: movementState,
            onNavigate: (route) => navigatedTo = route,
          ),
        );
        await tester.pumpAndSettle();

        // Header and badge
        expect(find.text('MOVEMENT COMMITMENT'), findsOneWidget);
        expect(find.text('TRACKING'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('focus_primary_active_card')),
            matching: find.text('Campus Perimeter Walk'),
          ),
          findsOneWidget,
        );

        // Step metrics
        expect(find.text('1200'), findsOneWidget);
        expect(find.text('/ 3000 steps'), findsOneWidget);
        expect(find.text('1800 left'), findsOneWidget);
        expect(
          find.byKey(const Key('focus_movement_progress_indicator')),
          findsOneWidget,
        );

        // Continue Movement button
        final continueBtn = find.byKey(
          const Key('focus_continue_movement_button'),
        );
        expect(continueBtn, findsOneWidget);

        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        expect(navigatedTo, contains('/movement'));
        expect(navigatedTo, contains('Campus Perimeter Walk'));
      },
    );

    testWidgets(
      '5. Protection Health strictly reflects real status (Permission Required, Recovery Needed, Unknown, Active)',
      (tester) async {
        // Test Permission Required
        final fakeHealthCtrl = FakeEnforcementHealthController(
          EnforcementHealth.disabled,
        );

        String? navigatedTo;
        await tester.pumpWidget(
          createSubject(
            tasks: [],
            enforcementStatus: UserEnforcementStatus.permissionRequired,
            health: EnforcementHealth.disabled,
            healthController: fakeHealthCtrl,
            onNavigate: (route) => navigatedTo = route,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Permission Required'), findsOneWidget);
        expect(find.text('ACTION REQUIRED'), findsOneWidget);
        final grantBtn = find.byKey(const Key('focus_grant_permission_button'));
        expect(grantBtn, findsOneWidget);

        await tester.tap(grantBtn);
        await tester.pumpAndSettle();
        expect(fakeHealthCtrl.requestSettingsCallCount, equals(1));
        expect(navigatedTo, equals('/permissions'));
      },
    );

    testWidgets(
      '6a. Recovery Needed action button triggers fix service callback',
      (tester) async {
        final fakeHealthCtrl = FakeEnforcementHealthController(
          EnforcementHealth.disconnected,
        );
        await tester.pumpWidget(
          createSubject(
            tasks: [],
            enforcementStatus: UserEnforcementStatus.recoveryNeeded,
            health: EnforcementHealth.disconnected,
            healthController: fakeHealthCtrl,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Recovery Needed'), findsOneWidget);
        expect(find.text('ATTENTION'), findsOneWidget);
        final fixBtn = find.byKey(const Key('focus_fix_service_button'));
        expect(fixBtn, findsOneWidget);

        await tester.tap(fixBtn);
        await tester.pumpAndSettle();
        expect(fakeHealthCtrl.requestSettingsCallCount, equals(1));
      },
    );

    testWidgets(
      '6b. Protection Status Unknown action button triggers check status callback',
      (tester) async {
        final fakeHealthCtrl = FakeEnforcementHealthController(
          EnforcementHealth.statusUnconfirmed,
        );
        await tester.pumpWidget(
          createSubject(
            tasks: [],
            enforcementStatus: UserEnforcementStatus.protectionStatusUnknown,
            health: EnforcementHealth.statusUnconfirmed,
            healthController: fakeHealthCtrl,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Protection Status Unknown'), findsOneWidget);
        expect(find.text('CHECKING'), findsOneWidget);
        final checkBtn = find.byKey(const Key('focus_check_status_button'));
        expect(checkBtn, findsOneWidget);

        final initialCount = fakeHealthCtrl.checkHealthCallCount;
        await tester.tap(checkBtn);
        await tester.pumpAndSettle();
        expect(fakeHealthCtrl.checkHealthCallCount, equals(initialCount + 1));
      },
    );

    testWidgets(
      '7. Up Next section shows upcoming task and navigates to Agenda',
      (tester) async {
        final upcomingTask = TaskEntity(
          id: 'task-next-1',
          title: 'Database Systems Revision',
          description: 'SQL queries and indexing',
          taskType: TaskType.time,
          startTime: '14:00',
          durationMinutes: 90,
          dateKey: '2026-11-08',
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        String? navigatedTo;
        await tester.pumpWidget(
          createSubject(
            tasks: [upcomingTask],
            onNavigate: (route) => navigatedTo = route,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('UP NEXT'), findsOneWidget);
        expect(find.text('Database Systems Revision'), findsOneWidget);
        expect(find.text('Starts at 14:00 • 14:00 - 15:30'), findsOneWidget);

        final viewAgendaBtn = find.byKey(
          const Key('focus_up_next_view_agenda_button'),
        );
        expect(viewAgendaBtn, findsOneWidget);

        await tester.tap(viewAgendaBtn);
        await tester.pumpAndSettle();
        expect(navigatedTo, equals('/agenda'));
      },
    );

    testWidgets(
      '8. Today Focus Summary is strictly read-only and displays completed/running tasks without checkboxes',
      (tester) async {
        final completedTask = TaskEntity(
          id: 'task-done-1',
          title: 'Morning Mathematics Sprint',
          description: 'Calculus homework',
          taskType: TaskType.time,
          startTime: '08:00',
          durationMinutes: 60,
          dateKey: '2026-11-08',
          status: 'COMPLETED',
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        final runningTask = TaskEntity(
          id: 'task-run-2',
          title: 'Algorithms Deep Focus',
          description: 'DP algorithms',
          taskType: TaskType.application,
          startTime: '10:00',
          durationMinutes: 60,
          dateKey: '2026-11-08',
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        await tester.pumpWidget(
          createSubject(
            tasks: [completedTask, runningTask],
            activeTask: runningTask,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text("TODAY'S VERIFIED ACTIVITY"), findsOneWidget);
        expect(find.text('2 logged'), findsOneWidget);

        // Verified status badges
        expect(find.text('COMPLETED'), findsOneWidget);
        expect(find.text('RUNNING'), findsOneWidget);

        // Security check: Verify NO Checkbox, CheckboxListTile, or Switch exists
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(CheckboxListTile), findsNothing);
        expect(find.byType(Switch), findsNothing);
      },
    );

    testWidgets(
      '9. UI elements respond dynamically to active theme accent color',
      (tester) async {
        const customAccent = Color(0xFFE11D48); // Custom Rose/Red

        final runningTask = TaskEntity(
          id: 'task-theme-1',
          title: 'Creative Writing Block',
          description: 'Essay drafting',
          taskType: TaskType.time,
          startTime: '10:00',
          durationMinutes: 60,
          dateKey: '2026-11-08',
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        await tester.pumpWidget(
          createSubject(
            tasks: [runningTask],
            activeTask: runningTask,
            accentColor: customAccent,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Header title 'FOCUS' uses custom accent
        final headerLabel = tester.widget<Text>(find.text('FOCUS'));
        expect(headerLabel.style?.color, equals(customAccent));

        // 2. Linear progress indicator valueColor uses custom accent
        final progressIndicator = tester.widget<LinearProgressIndicator>(
          find.byKey(const Key('focus_time_progress_indicator')),
        );
        expect(
          (progressIndicator.valueColor as AlwaysStoppedAnimation<Color>).value,
          equals(customAccent),
        );

        // 3. Remaining time text uses custom accent
        final remainingText = tester.widget<Text>(
          find.text('45 mins remaining'),
        );
        expect(remainingText.style?.color, equals(customAccent));
      },
    );

    testWidgets(
      '10. Layout remains responsive on narrow screens (320px width) with 1.4x text scaling',
      (tester) async {
        // Set physical size to 320x640 with large 1.4x text scale
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final runningTask = TaskEntity(
          id: 'task-responsive-1',
          title: 'Advanced Computer Networks Architecture & Protocols Seminar',
          description: 'Comprehensive transport layer analysis and TCP window congestion control protocols',
          taskType: TaskType.application,
          restrictedApps: const [
            'com.facebook.katana',
            'com.twitter.android',
            'com.snapchat.android',
          ],
          startTime: '10:00',
          durationMinutes: 90,
          dateKey: '2026-11-08',
          createdAt: fixedNow,
          updatedAt: fixedNow,
        );

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.4),
            ),
            child: createSubject(tasks: [runningTask], activeTask: runningTask),
          ),
        );
        await tester.pumpAndSettle();

        // Must render cleanly without throwing RenderFlex or layout exceptions
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('focus_dashboard_screen')), findsOneWidget);
        expect(find.text('FOCUS'), findsOneWidget);
        expect(find.text('APP RESTRICTION'), findsOneWidget);
      },
    );
  });
}
