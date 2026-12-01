import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/network_providers.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/data/remote_auth_repository_impl.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:mobile/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/main.dart';
import 'package:mocktail/mocktail.dart';

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

void main() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Load dotenv configuration for tests (same as main.dart)
  try {
    await dotenv.load(fileName: 'assets/.env');
  } catch (e) {
    // Ignore dotenv load failures in tests
  }

  late MockPreferencesRepository mockPreferencesRepository;
  late MockAuthRepository mockAuthRepository;
  late MockTaskRepository mockTaskRepository;
  late MockScheduleRepository mockScheduleRepository;
  late MockFlutterSecureStorage mockSecureStorage;
  late MockPlatformCapabilityService mockPlatformService;

  const testUser = UserEntity(
    id: 'user-nav-123',
    email: 'student.nav@university.edu',
    displayName: 'Sam Taylor',
  );

  setUp(() {
    mockPreferencesRepository = MockPreferencesRepository();
    mockAuthRepository = MockAuthRepository();
    mockTaskRepository = MockTaskRepository();
    mockScheduleRepository = MockScheduleRepository();
    mockSecureStorage = MockFlutterSecureStorage();
    mockPlatformService = MockPlatformCapabilityService();

    when(() => mockPreferencesRepository.getString(any()))
        .thenAnswer((_) async => null);
    when(() => mockPreferencesRepository.setOnboardingCompleted(any()))
        .thenAnswer((_) async {});
    when(() => mockPreferencesRepository.getDailyPlanningDeadline())
        .thenAnswer((_) async => null);
    when(() => mockPreferencesRepository.getDailyPlanCompletion(any()))
        .thenAnswer((_) async => null);
    when(() => mockPreferencesRepository.getDailyPlanMissedAt(any()))
        .thenAnswer((_) async => null);
    when(() => mockTaskRepository.getAllTasks()).thenAnswer((_) async => []);
    when(() => mockScheduleRepository.getOccurrencesForDateRange(any(), any()))
        .thenAnswer((_) async => []);
    when(() => mockScheduleRepository.getValidDailyPlan(any()))
        .thenAnswer((_) async => []);
    when(() => mockPlatformService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
    when(() => mockPlatformService.requestCapabilityEnvironment(any()))
        .thenAnswer((_) async {});
    when(() => mockSecureStorage.read(key: any(named: 'key')))
        .thenAnswer((_) async => null);
    when(() => mockSecureStorage.delete(key: any(named: 'key')))
        .thenAnswer((_) async {});
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(
          mockPreferencesRepository,
        ),
        authRepositoryProvider.overrideWithValue(mockAuthRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        secureStorageProvider.overrideWithValue(mockSecureStorage),
        platformCapabilityServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
      ],
      child: const OkoaSemApp(),
    );
  }

  group('Phase 5 — Task 7: Protected Navigation and Recovery Tests', () {
    testWidgets(
      'a) a new user (no preferences) opens the app and routes to Onboarding',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => false);
        when(() => mockAuthRepository.getCurrentUser())
            .thenAnswer((_) async => const Result.success(null));

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingScreen), findsOneWidget);
        expect(find.text('Welcome to OKOA SEM'), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
        expect(find.byType(Phase3IntegrationScreen), findsNothing);
      },
    );

    testWidgets(
      'b) an interrupted onboarding (flag = false) resumes at Onboarding',
      (tester) async {
        // Simulating second app launch where onboarding was started but not finished
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => false);
        when(() => mockAuthRepository.getCurrentUser())
            .thenAnswer((_) async => const Result.success(null));

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingScreen), findsOneWidget);
        expect(find.byKey(const Key('onboarding_page_view')), findsOneWidget);
      },
    );

    testWidgets(
      'c) a registered user (onboarding = true, no session) routes to Login',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => true);
        when(() => mockAuthRepository.getCurrentUser())
            .thenAnswer((_) async => const Result.success(null));

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
        expect(find.byKey(const Key('login_email_input')), findsOneWidget);
      },
    );

    testWidgets('d) a valid session routes to Home', (tester) async {
      when(() => mockPreferencesRepository.hasCompletedOnboarding())
          .thenAnswer((_) async => true);
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(testUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('OKOA SEM'), findsOneWidget);
      expect(find.byKey(const Key('bottom_nav_bar')), findsOneWidget);
    });

    testWidgets(
      'e) network unavailable (mock repository throws SocketException) still routes to Home because the local session cache survives',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => true);

        // Network is down: auth repository query throws SocketException
        when(() => mockAuthRepository.getCurrentUser())
            .thenThrow(const SocketException('Network unreachable (offline)'));

        // Local FlutterSecureStorage has cached session
        when(
          () => mockSecureStorage.read(
            key: RemoteAuthRepositoryImpl.userProfileKey,
          ),
        ).thenAnswer((_) async => jsonEncode(testUser.toMap()));
        when(
          () => mockSecureStorage.read(
            key: RemoteAuthRepositoryImpl.accessTokenKey,
          ),
        ).thenAnswer((_) async => 'cached-jwt-offline-token');

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        // Must still route to Home because local cache survived
        expect(find.byType(LoginScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('OKOA SEM'), findsOneWidget);
        expect(find.byKey(const Key('bottom_nav_bar')), findsOneWidget);
      },
    );

    testWidgets('f) the user signs out from Settings and routes to Login', (
      tester,
    ) async {
      when(() => mockPreferencesRepository.hasCompletedOnboarding())
          .thenAnswer((_) async => true);
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(testUser));
      when(() => mockAuthRepository.logout())
          .thenAnswer((_) async => const Result.success(null));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Initially at Home and Home does not expose a logout button
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byKey(const Key('home_logout_button')), findsNothing);

      // Navigate to Settings where logout lives
      final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
      router.go('/settings');
      await tester.pumpAndSettle();

      // Tap logout button in Settings -> Account Lifecycle
      final logoutBtn = find.byKey(const Key('account_logout_button'));
      await tester.ensureVisible(logoutBtn);
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();

      // Guard redirects to LoginScreen
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
    });

    testWidgets('g) navigating to /diagnostics opens Phase3IntegrationScreen', (
      tester,
    ) async {
      when(() => mockPreferencesRepository.hasCompletedOnboarding())
          .thenAnswer((_) async => true);
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(testUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);

      final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
      router.go('/diagnostics');
      await tester.pumpAndSettle();

      expect(find.byType(Phase3IntegrationScreen), findsOneWidget);
      expect(find.text('OKOA SEM — Phase 3 Foundation'), findsOneWidget);
    });
  });
}
