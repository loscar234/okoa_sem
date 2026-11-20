import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/network_providers.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/data/remote_auth_repository_impl.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/main.dart';
import 'package:mobile/shared/theme/app_theme.dart';
import 'package:mobile/shared/widgets/okoa_brand_loading_indicator.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockDio extends Mock implements Dio {}

void main() {
  late MockAuthRepository mockAuthRepository;

  const testUser = UserEntity(
    id: 'user-okoa-001',
    email: 'student@okoa.ac.ke',
    displayName: 'Amina Kimani',
  );

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    when(() => mockAuthRepository.getCurrentUser())
        .thenAnswer((_) async => const Result.success(null));
  });

  Widget buildTestApp({required Widget child}) {
    return ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(mockAuthRepository)],
      child: MaterialApp(theme: AppTheme.darkTheme(), home: child),
    );
  }

  group('Authentication Architecture Decoupling (Bootstrap vs Login)', () {
    test('bootstrap starts true and transitions to false once session check finishes', () async {
      final sessionCompleter = Completer<Result<UserEntity?>>();
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) => sessionCompleter.future);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(authBootstrapProvider), isTrue);

      sessionCompleter.complete(const Result.success(null));
      await container.read(authControllerProvider.future);

      expect(container.read(authBootstrapProvider), isFalse);
    });

    test(
      'login submission does NOT reset authBootstrapProvider to true',
      () async {
        final loginCompleter = Completer<Result<UserEntity>>();
        when(
          () => mockAuthRepository.login(
            email: 'student@okoa.ac.ke',
            password: 'Password123!',
          ),
        ).thenAnswer((_) => loginCompleter.future);

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepository),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authControllerProvider.future);
        expect(container.read(authBootstrapProvider), isFalse);

        final notifier = container.read(authControllerProvider.notifier);
        final loginFuture = notifier.login(
          email: 'student@okoa.ac.ke',
          password: 'Password123!',
        );

        expect(container.read(authBootstrapProvider), isFalse);

        loginCompleter.complete(const Result.success(testUser));
        final result = await loginFuture;

        expect(result.isSuccess, isTrue);
        expect(container.read(authBootstrapProvider), isFalse);
      },
    );
  });

  group('Full App Root Stability & Persistence-Before-Navigation Tests', () {
    late MockPreferencesRepository mockPreferencesRepository;
    late MockTaskRepository mockTaskRepository;
    late MockScheduleRepository mockScheduleRepository;
    late MockFlutterSecureStorage mockSecureStorage;
    late MockPlatformCapabilityService mockPlatformService;
    late MockDio mockDio;

    setUp(() {
      mockPreferencesRepository = MockPreferencesRepository();
      mockTaskRepository = MockTaskRepository();
      mockScheduleRepository = MockScheduleRepository();
      mockSecureStorage = MockFlutterSecureStorage();
      mockPlatformService = MockPlatformCapabilityService();
      mockDio = MockDio();

      when(() => mockPreferencesRepository.getString(any()))
          .thenAnswer((_) async => null);
      when(() => mockPreferencesRepository.hasCompletedOnboarding())
          .thenAnswer((_) async => true);
      when(() => mockPreferencesRepository.setOnboardingCompleted(any()))
          .thenAnswer((_) async {});
      when(() => mockPreferencesRepository.getDailyPlanningDeadline())
          .thenAnswer((_) async => null);
      when(() => mockPreferencesRepository.getDailyPlanCompletion(any()))
          .thenAnswer((_) async => null);
      when(() => mockPreferencesRepository.getDailyPlanMissedAt(any()))
          .thenAnswer((_) async => null);
      when(() => mockTaskRepository.getAllTasks()).thenAnswer((_) async => []);
      when(
        () => mockScheduleRepository.getOccurrencesForDateRange(any(), any()),
      ).thenAnswer((_) async => []);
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

    testWidgets(
      'full OkoaSemApp keeps LoginScreen mounted without bootstrap canvas and navigates only after secure storage write succeeds',
      (tester) async {
        final storageWriteCompleter = Completer<void>();

        when(
          () => mockDio.post<Map<String, dynamic>>(
            '/auth/login',
            data: any<Object?>(named: 'data'),
          ),
        ).thenAnswer(
          (_) async => Response(
            requestOptions: RequestOptions(path: '/auth/login'),
            statusCode: 200,
            data: {
              'accessToken': 'jwt-access-token',
              'refreshToken': 'jwt-refresh-token',
              'user': testUser.toMap(),
            },
          ),
        );

        when(
          () => mockSecureStorage.write(
            key: RemoteAuthRepositoryImpl.accessTokenKey,
            value: 'jwt-access-token',
          ),
        ).thenAnswer((_) => storageWriteCompleter.future);

        when(
          () => mockSecureStorage.write(
            key: RemoteAuthRepositoryImpl.refreshTokenKey,
            value: 'jwt-refresh-token',
          ),
        ).thenAnswer((_) async {});

        when(
          () => mockSecureStorage.write(
            key: RemoteAuthRepositoryImpl.userProfileKey,
            value: any(named: 'value'),
          ),
        ).thenAnswer((_) async {});

        final realRepo = RemoteAuthRepositoryImpl(
          dio: mockDio,
          secureStorage: mockSecureStorage,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesRepositoryProvider.overrideWithValue(
                mockPreferencesRepository,
              ),
              authRepositoryProvider.overrideWithValue(realRepo),
              taskRepositoryProvider.overrideWithValue(mockTaskRepository),
              scheduleRepositoryProvider.overrideWithValue(
                mockScheduleRepository,
              ),
              secureStorageProvider.overrideWithValue(mockSecureStorage),
              platformCapabilityServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
            ],
            child: const OkoaSemApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(
          find.byKey(const Key('startup_anti_flash_canvas')),
          findsNothing,
        );

        await tester.enterText(
          find.byKey(const Key('login_email_input')),
          'student@okoa.ac.ke',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_input')),
          'Password123!',
        );

        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();

        // While secure storage write is still pending:
        // 1. Root bootstrap canvas is NOT shown
        // 2. LoginScreen remains mounted
        // 3. Branded loading overlay is active
        // 4. HomeScreen is NOT navigated to yet
        expect(
          find.byKey(const Key('startup_anti_flash_canvas')),
          findsNothing,
        );
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(OkoaBrandLoadingOverlay), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);

        // Complete secure storage persistence -> now navigation to HomeScreen proceeds
        storageWriteCompleter.complete();
        await tester.pumpAndSettle();

        expect(find.byType(OkoaBrandLoadingOverlay), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'does not navigate or publish authenticated state if secure credential persistence fails',
      (tester) async {
        when(
          () => mockDio.post<Map<String, dynamic>>(
            '/auth/login',
            data: any<Object?>(named: 'data'),
          ),
        ).thenAnswer(
          (_) async => Response(
            requestOptions: RequestOptions(path: '/auth/login'),
            statusCode: 200,
            data: {
              'accessToken': 'jwt-access-token',
              'refreshToken': 'jwt-refresh-token',
              'user': testUser.toMap(),
            },
          ),
        );

        when(
          () => mockSecureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenThrow(Exception('Android Keystore write failure'));

        final realRepo = RemoteAuthRepositoryImpl(
          dio: mockDio,
          secureStorage: mockSecureStorage,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesRepositoryProvider.overrideWithValue(
                mockPreferencesRepository,
              ),
              authRepositoryProvider.overrideWithValue(realRepo),
              taskRepositoryProvider.overrideWithValue(mockTaskRepository),
              scheduleRepositoryProvider.overrideWithValue(
                mockScheduleRepository,
              ),
              secureStorageProvider.overrideWithValue(mockSecureStorage),
              platformCapabilityServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
            ],
            child: const OkoaSemApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_input')),
          'student@okoa.ac.ke',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_input')),
          'Password123!',
        );

        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(OkoaBrandLoadingOverlay), findsNothing);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(
          find.text('Failed to securely persist authentication session.'),
          findsAtLeastNWidgets(1),
        );
      },
    );
  });

  group('LoginScreen Submission Lifecycle & Loading Overlay Widget Tests', () {
    testWidgets(
      'submitting credentials shows OkoaBrandLoadingOverlay without distorting existing form layout',
      (tester) async {
        final loginCompleter = Completer<Result<UserEntity>>();
        when(
          () => mockAuthRepository.login(
            email: 'student@okoa.ac.ke',
            password: 'Password123!',
          ),
        ).thenAnswer((_) => loginCompleter.future);

        await tester.pumpWidget(buildTestApp(child: const LoginScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(OkoaBrandLoadingOverlay), findsNothing);

        await tester.enterText(
          find.byKey(const Key('login_email_input')),
          'student@okoa.ac.ke',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_input')),
          'Password123!',
        );

        // Capture exact geometry before submitting
        final emailRectBefore = tester.getRect(
          find.byKey(const Key('login_email_input')),
        );
        final passwordRectBefore = tester.getRect(
          find.byKey(const Key('login_password_input')),
        );
        final buttonRectBefore = tester.getRect(
          find.byKey(const Key('login_submit_button')),
        );

        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();

        // Overlay is visible and underlying form geometry is completely preserved
        expect(find.byType(OkoaBrandLoadingOverlay), findsOneWidget);
        expect(find.byType(OkoaBrandLoadingIndicator), findsOneWidget);
        expect(find.text('Signing in to OKOA SEM...'), findsOneWidget);
        expect(
          tester.getRect(find.byKey(const Key('login_email_input'))),
          equals(emailRectBefore),
        );
        expect(
          tester.getRect(find.byKey(const Key('login_password_input'))),
          equals(passwordRectBefore),
        );
        expect(
          tester.getRect(find.byKey(const Key('login_submit_button'))),
          equals(buttonRectBefore),
        );

        loginCompleter.complete(const Result.success(testUser));
        await tester.pumpAndSettle();

        expect(find.byType(OkoaBrandLoadingOverlay), findsNothing);
      },
    );

    testWidgets('prevents double submission while login request is in flight', (
      tester,
    ) async {
      final loginCompleter = Completer<Result<UserEntity>>();
      when(
        () => mockAuthRepository.login(
          email: 'student@okoa.ac.ke',
          password: 'Password123!',
        ),
      ).thenAnswer((_) => loginCompleter.future);

      await tester.pumpWidget(buildTestApp(child: const LoginScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_input')),
        'student@okoa.ac.ke',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_input')),
        'Password123!',
      );

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pump();

      expect(find.byType(OkoaBrandLoadingOverlay), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('login_submit_button')),
        warnIfMissed: false,
      );
      await tester.pump();

      verify(
        () => mockAuthRepository.login(
          email: 'student@okoa.ac.ke',
          password: 'Password123!',
        ),
      ).called(1);

      loginCompleter.complete(const Result.success(testUser));
      await tester.pumpAndSettle();
    });

    testWidgets(
      'dismisses loading overlay and stays mounted on invalid credentials error',
      (tester) async {
        when(
          () => mockAuthRepository.login(
            email: 'student@okoa.ac.ke',
            password: 'WrongPassword!',
          ),
        ).thenAnswer(
          (_) async => const Result.failure(
            ValidationFailure('Invalid email or password.'),
          ),
        );

        await tester.pumpWidget(buildTestApp(child: const LoginScreen()));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_input')),
          'student@okoa.ac.ke',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_input')),
          'WrongPassword!',
        );

        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(OkoaBrandLoadingOverlay), findsNothing);
        expect(find.byKey(const Key('login_email_input')), findsOneWidget);
        expect(
          find.text('Invalid email or password.'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets(
      'dismisses loading overlay and displays message on network timeout error',
      (tester) async {
        when(
          () => mockAuthRepository.login(
            email: 'student@okoa.ac.ke',
            password: 'Password123!',
          ),
        ).thenAnswer(
          (_) async => const Result.failure(
            PlatformFailure(
              'Unable to connect to the authentication server. Please check your network connection.',
            ),
          ),
        );

        await tester.pumpWidget(buildTestApp(child: const LoginScreen()));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_input')),
          'student@okoa.ac.ke',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_input')),
          'Password123!',
        );

        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(OkoaBrandLoadingOverlay), findsNothing);
        expect(
          find.text(
            'Unable to connect to the authentication server. Please check your network connection.',
          ),
          findsAtLeastNWidgets(1),
        );
      },
    );
  });
}
