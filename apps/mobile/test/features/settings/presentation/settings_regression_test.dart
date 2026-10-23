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
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/settings/presentation/controllers/deadline_settings_controller.dart';
import 'package:mobile/features/settings/presentation/settings_screen.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/main.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late LocalTaskRepositoryImpl taskRepository;
  late LocalScheduleRepositoryImpl scheduleRepository;
  late PreferencesRepositoryImpl preferencesRepository;
  late MockAuthRepository mockAuthRepo;
  late MockPlatformCapabilityService mockCapabilityService;
  late MockEnforcementPlatformService mockPlatformService;

  const testUser = UserEntity(
    id: 'user_reg_settings',
    email: 'student.settings@okoasem.ac.ke',
    displayName: 'Kwame Mensah',
  );

  const initialDeadline = PlanningDeadlineConfig(
    time: TimeOfDay(hour: 20, minute: 0),
    timezonePolicy: 'Africa/Nairobi',
  );

  setUpAll(() {
    registerFallbackValue(
      const PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 0),
        timezonePolicy: 'UTC',
      ),
    );
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    taskRepository = LocalTaskRepositoryImpl(db);
    scheduleRepository = LocalScheduleRepositoryImpl(db);
    preferencesRepository = PreferencesRepositoryImpl(db);

    await preferencesRepository.setOnboardingCompleted(true);
    await preferencesRepository.setDailyPlanningDeadline(initialDeadline);

    mockAuthRepo = MockAuthRepository();
    mockCapabilityService = MockPlatformCapabilityService();
    mockPlatformService = MockEnforcementPlatformService();

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockAuthRepo.logout())
        .thenAnswer((_) async => const Result.success(null));

    when(() => mockPlatformService.appBlockedStream)
        .thenAnswer((_) => const Stream<String>.empty());
    when(() => mockPlatformService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.requestAccessibilitySettings())
        .thenAnswer((_) async => true);

    when(() => mockCapabilityService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildSubject({
    bool isDevelopment = true,
    PlanningDeadlineConfig? deadlineOverride,
    EnforcementHealth? healthOverride,
  }) {
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: '/permissions',
          builder: (context, state) =>
              const Scaffold(body: Text('Permissions Education Screen')),
        ),
        GoRoute(
          path: '/diagnostics',
          builder: (context, state) => const Phase3IntegrationScreen(),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        isDevelopmentModeProvider.overrideWithValue(isDevelopment),
        appDatabaseProvider.overrideWithValue(db),
        taskRepositoryProvider.overrideWithValue(taskRepository),
        scheduleRepositoryProvider.overrideWithValue(scheduleRepository),
        preferencesRepositoryProvider.overrideWithValue(preferencesRepository),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
        if (deadlineOverride != null)
          deadlineSettingsControllerProvider.overrideWith(
            () => _MockDeadlineNotifier(deadlineOverride),
          ),
        if (healthOverride != null)
          enforcementHealthControllerProvider.overrideWith(
            () => _MockHealthNotifier(healthOverride),
          ),
      ],
      child: MaterialApp.router(routerConfig: router),
    );
  }

  group('Settings & Diagnostics Safety Regression Tests', () {
    testWidgets(
      '1. Deadline settings controller updates deadline and persists through PreferencesRepository',
      (tester) async {
        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        // Initial deadline rendered (24-hour format: 20:00)
        expect(find.text('20:00'), findsOneWidget);
        expect(find.text('Timezone: Africa/Nairobi'), findsOneWidget);

        // Update deadline via controller
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SettingsScreen)),
        );
        const newTime = TimeOfDay(hour: 22, minute: 30);

        await container
            .read(deadlineSettingsControllerProvider.notifier)
            .updateDeadline(newTime);
        await tester.pumpAndSettle();

        // Verified persisted to PreferencesRepository
        final saved = await preferencesRepository.getDailyPlanningDeadline();
        expect(saved?.time.hour, 22);
        expect(saved?.time.minute, 30);
        expect(find.text('22:30'), findsOneWidget);
      },
    );

    testWidgets(
      '2. Disabled enforcement health displays honest warning banner and provides recovery action',
      (tester) async {
        await tester.pumpWidget(
          buildSubject(healthOverride: EnforcementHealth.disabled),
        );
        await tester.pumpAndSettle();

        expect(find.text('Accessibility Service Disabled'), findsOneWidget);

        // Recovery button triggers deep link to system settings
        final recoverButton = find.byKey(
          const Key('enforcement_recovery_settings_button'),
        );
        await tester.ensureVisible(recoverButton);
        await tester.tap(recoverButton);
        await tester.pumpAndSettle();

        verify(() => mockPlatformService.requestAccessibilitySettings())
            .called(1);
      },
    );

    testWidgets(
      '3. In release mode, simulated failure actions are strictly blocked from execution',
      (tester) async {
        await tester.pumpWidget(buildSubject(isDevelopment: false));
        await tester.pumpAndSettle();

        // 1. Settings has no failure trigger buttons
        expect(find.byKey(const Key('trigger_failure_button')), findsNothing);

        // 2. Navigate directly to /diagnostics in release mode
        final router = GoRouter.of(tester.element(find.byType(SettingsScreen)));
        router.go('/diagnostics');
        await tester.pumpAndSettle();

        expect(find.byType(Phase3IntegrationScreen), findsOneWidget);

        // Simulated error button is NOT exposed in the UI
        expect(find.byKey(const Key('trigger_failure_button')), findsNothing);
        expect(find.text('Simulate Error'), findsNothing);

        // 3. Platform check remains safely available
        final checkBtn = find.byKey(const Key('check_platform_button'));
        expect(checkBtn, findsOneWidget);
      },
    );
  });
}

class _MockDeadlineNotifier extends DeadlineSettingsController {
  final PlanningDeadlineConfig _config;
  _MockDeadlineNotifier(this._config);

  @override
  Future<PlanningDeadlineConfig?> build() async => _config;
}

class _MockHealthNotifier extends EnforcementHealthController {
  final EnforcementHealth _health;
  _MockHealthNotifier(this._health);

  @override
  Future<EnforcementHealth> build() async => _health;
}
