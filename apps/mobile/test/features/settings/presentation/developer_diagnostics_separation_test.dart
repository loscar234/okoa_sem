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
import 'package:mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/settings/presentation/appearance_settings_section.dart';
import 'package:mobile/features/settings/presentation/settings_screen.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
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

class _MockAuthNotifier extends AuthController {
  final UserEntity? _user;
  _MockAuthNotifier(this._user);

  @override
  Future<UserEntity?> build() async {
    return _user;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase testDb;
  late LocalTaskRepositoryImpl taskRepository;
  late LocalScheduleRepositoryImpl scheduleRepository;
  late PreferencesRepositoryImpl preferencesRepository;
  late MockAuthRepository mockAuthRepo;
  late MockPlatformCapabilityService mockCapabilityService;
  late MockEnforcementPlatformService mockEnforcementService;

  const testUser = UserEntity(
    id: 'user_123',
    email: 'student@university.ac.ke',
    displayName: 'Amara Okafor',
  );

  final fixedDate = DateTime(2026, 10, 23, 10, 0);

  setUpAll(() {
    registerFallbackValue(
      const PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 0),
        timezonePolicy: 'UTC',
      ),
    );
  });

  setUp(() async {
    testDb = AppDatabase(NativeDatabase.memory());
    taskRepository = LocalTaskRepositoryImpl(testDb);
    scheduleRepository = LocalScheduleRepositoryImpl(testDb);
    preferencesRepository = PreferencesRepositoryImpl(testDb);

    await preferencesRepository.setOnboardingCompleted(true);
    await preferencesRepository.setDailyPlanningDeadline(
      const PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 0),
        timezonePolicy: 'UTC',
      ),
    );

    mockAuthRepo = MockAuthRepository();
    mockCapabilityService = MockPlatformCapabilityService();
    mockEnforcementService = MockEnforcementPlatformService();

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockAuthRepo.logout())
        .thenAnswer((_) async => const Result.success(null));
    when(() => mockAuthRepo.deleteAccount())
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
    await testDb.close();
  });

  Widget buildSubject({required Widget screen, bool isDevelopment = true}) {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => screen),
        GoRoute(
          path: '/diagnostics',
          builder: (_, _) => const Phase3IntegrationScreen(),
        ),
        GoRoute(
          path: '/permissions',
          builder: (_, _) =>
              const Scaffold(body: Text('Permissions Education Screen')),
        ),
        GoRoute(
          path: '/tasks',
          builder: (_, _) => const Scaffold(body: Text('Tasks Screen')),
        ),
        GoRoute(
          path: '/agenda',
          builder: (_, _) => const Scaffold(body: Text('Agenda Screen')),
        ),
        GoRoute(
          path: '/planning',
          builder: (_, _) => const Scaffold(body: Text('Planning Screen')),
        ),
        GoRoute(
          path: '/movement',
          builder: (_, _) => const Scaffold(body: Text('Movement Screen')),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        isDevelopmentModeProvider.overrideWithValue(isDevelopment),
        appDatabaseProvider.overrideWithValue(testDb),
        taskRepositoryProvider.overrideWithValue(taskRepository),
        scheduleRepositoryProvider.overrideWithValue(scheduleRepository),
        preferencesRepositoryProvider.overrideWithValue(preferencesRepository),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        authControllerProvider.overrideWith(() => _MockAuthNotifier(testUser)),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockEnforcementService,
        ),
        timeServiceProvider.overrideWithValue(TestTimeService(fixedDate)),
      ],
      child: MaterialApp.router(routerConfig: router),
    );
  }

  group('Task 6: Developer Diagnostics Separation Tests', () {
    testWidgets(
      '1. Student Home Dashboard contains zero developer diagnostic controls',
      (tester) async {
        await tester.pumpWidget(buildSubject(screen: const HomeScreen()));
        await tester.pumpAndSettle();

        // Normal student home content is present
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.textContaining('Amara Okafor'), findsOneWidget);

        // Developer diagnostics controls MUST NOT be present on Home
        expect(find.byKey(const Key('open_diagnostics_button')), findsNothing);
        expect(find.byKey(const Key('check_platform_button')), findsNothing);
        expect(find.byKey(const Key('trigger_failure_button')), findsNothing);
        expect(find.text('Developer Diagnostics'), findsNothing);
        expect(find.text('Simulate Error'), findsNothing);
        expect(find.text('Check Platform'), findsNothing);
      },
    );

    testWidgets(
      '2. Release configuration in Settings does NOT expose developer diagnostics by default',
      (tester) async {
        await tester.pumpWidget(
          buildSubject(screen: const SettingsScreen(), isDevelopment: false),
        );
        await tester.pumpAndSettle();

        // Normal student settings cards are visible
        expect(find.text('Preferences & Account'), findsOneWidget);
        expect(find.byType(AppearanceSettingsSection), findsOneWidget);
        expect(find.byKey(const Key('deadline_settings_card')), findsOneWidget);
        expect(
          find.byKey(const Key('settings_permissions_card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('account_lifecycle_card')), findsOneWidget);
        expect(find.byKey(const Key('about_settings_card')), findsOneWidget);

        // Developer diagnostics card and button are NOT rendered
        expect(
          find.byKey(const Key('developer_diagnostics_card')),
          findsNothing,
        );
        expect(find.byKey(const Key('open_diagnostics_button')), findsNothing);
        expect(find.text('Developer Diagnostics'), findsNothing);
      },
    );

    testWidgets(
      '3. Tapping version 7 times in release mode enables developer options and reveals diagnostics',
      (tester) async {
        await tester.pumpWidget(
          buildSubject(screen: const SettingsScreen(), isDevelopment: false),
        );
        await tester.pumpAndSettle();

        // Diagnostics card starts absent
        expect(
          find.byKey(const Key('developer_diagnostics_card')),
          findsNothing,
        );

        final versionRow = find.byKey(const Key('about_version_row'));
        await tester.ensureVisible(versionRow);

        // Tap 7 times to activate developer mode
        for (var i = 0; i < 7; i++) {
          await tester.tap(versionRow);
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();

        // Notification snackbar appears
        expect(
          find.byKey(const Key('developer_mode_activated_snackbar')),
          findsOneWidget,
        );
        expect(find.text('Developer options enabled'), findsOneWidget);

        // Developer diagnostics card is now revealed
        final devCard = find.byKey(const Key('developer_diagnostics_card'));
        await tester.ensureVisible(devCard);
        expect(devCard, findsOneWidget);

        final openButton = find.byKey(const Key('open_diagnostics_button'));
        expect(openButton, findsOneWidget);

        // Tapping it routes to /diagnostics
        await tester.tap(openButton);
        await tester.pumpAndSettle();

        expect(find.byType(Phase3IntegrationScreen), findsOneWidget);
        expect(find.text('OKOA SEM — Phase 3 Foundation'), findsOneWidget);
      },
    );

    testWidgets(
      '4. Development configuration in Settings reveals diagnostics card by default',
      (tester) async {
        await tester.pumpWidget(
          buildSubject(screen: const SettingsScreen(), isDevelopment: true),
        );
        await tester.pumpAndSettle();

        final devCard = find.byKey(const Key('developer_diagnostics_card'));
        await tester.ensureVisible(devCard);
        expect(devCard, findsOneWidget);

        final openButton = find.byKey(const Key('open_diagnostics_button'));
        expect(openButton, findsOneWidget);

        await tester.tap(openButton);
        await tester.pumpAndSettle();

        expect(find.byType(Phase3IntegrationScreen), findsOneWidget);
      },
    );

    testWidgets(
      '5. In development mode, /diagnostics exposes platform check, test error, and test task FAB',
      (tester) async {
        await tester.pumpWidget(
          buildSubject(
            screen: const Phase3IntegrationScreen(),
            isDevelopment: true,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Check Platform button is present and functional
        final checkBtn = find.byKey(const Key('check_platform_button'));
        expect(checkBtn, findsOneWidget);
        await tester.tap(checkBtn);
        await tester.pumpAndSettle();
        verify(
          () => mockCapabilityService.checkCapabilityAvailability(
            'ACCESSIBILITY_SERVICE',
          ),
        ).called(greaterThanOrEqualTo(1));
        expect(find.text('Capability: SUPPORTED'), findsOneWidget);

        // 2. Trigger Failure button is explicitly labeled as dev test tool
        final failureBtn = find.byKey(const Key('trigger_failure_button'));
        expect(failureBtn, findsOneWidget);
        expect(find.text('Simulate Error (Dev Test)'), findsOneWidget);

        await tester.tap(failureBtn);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Handled Failure: Deliberate test failure: disk write failure simulated.',
          ),
          findsOneWidget,
        );

        // 3. Test Task FAB is available in dev mode
        expect(find.byKey(const Key('add_task_fab')), findsOneWidget);
      },
    );

    testWidgets(
      '6. In release mode, /diagnostics keeps safe platform check but omits simulated failure button and test FAB',
      (tester) async {
        await tester.pumpWidget(
          buildSubject(
            screen: const Phase3IntegrationScreen(),
            isDevelopment: false,
          ),
        );
        await tester.pumpAndSettle();

        // Safe platform check is still available for real diagnostics
        final checkBtn = find.byKey(const Key('check_platform_button'));
        expect(checkBtn, findsOneWidget);
        await tester.tap(checkBtn);
        await tester.pumpAndSettle();
        verify(
          () => mockCapabilityService.checkCapabilityAvailability(
            'ACCESSIBILITY_SERVICE',
          ),
        ).called(greaterThanOrEqualTo(1));

        // Simulated failure controls are NOT exposed in release mode
        expect(find.byKey(const Key('trigger_failure_button')), findsNothing);
        expect(find.text('Simulate Error (Dev Test)'), findsNothing);
        expect(find.text('Simulate Error'), findsNothing);

        // Test task creation FAB is omitted in release mode
        expect(find.byKey(const Key('add_task_fab')), findsNothing);
      },
    );
  });
}
