import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/settings/presentation/appearance_settings_section.dart';
import 'package:mobile/features/settings/presentation/controllers/deadline_settings_controller.dart';
import 'package:mobile/features/settings/presentation/deadline_settings_section.dart';
import 'package:mobile/features/settings/presentation/settings_screen.dart';
import 'package:mobile/shared/theme/theme_controller.dart';
import 'package:mobile/shared/widgets/spatial_theme_gradient_slider.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(
      const PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 0),
        timezonePolicy: 'UTC',
      ),
    );
  });

  late MockAuthRepository mockAuthRepo;
  late MockPreferencesRepository mockPrefsRepo;
  late MockEnforcementPlatformService mockPlatformService;

  const testUser = UserEntity(
    id: 'user_123',
    email: 'student@university.edu',
    displayName: 'John Doe',
  );

  const defaultDeadline = PlanningDeadlineConfig(
    time: TimeOfDay(hour: 21, minute: 0),
    timezonePolicy: 'Africa/Nairobi',
  );

  setUp(() {
    mockAuthRepo = MockAuthRepository();
    mockPrefsRepo = MockPreferencesRepository();
    mockPlatformService = MockEnforcementPlatformService();

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockAuthRepo.logout())
        .thenAnswer((_) async => const Result.success(null));
    when(() => mockAuthRepo.deleteAccount())
        .thenAnswer((_) async => const Result.success(null));

    when(() => mockPrefsRepo.getString(any())).thenAnswer((_) async => null);
    when(() => mockPrefsRepo.setString(any(), any())).thenAnswer((_) async {});
    when(() => mockPrefsRepo.getDailyPlanningDeadline())
        .thenAnswer((_) async => defaultDeadline);
    when(() => mockPrefsRepo.setDailyPlanningDeadline(any()))
        .thenAnswer((_) async {});
    when(() => mockPrefsRepo.clear()).thenAnswer((_) async {});

    when(() => mockPlatformService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.requestAccessibilitySettings())
        .thenAnswer((_) async => true);
  });

  Widget createSubject({
    UserEntity? user = testUser,
    Color? accentOverride,
    PlanningDeadlineConfig? deadlineOverride,
    EnforcementHealth? healthOverride,
    GoRouter? router,
  }) {
    final effectiveRouter =
        router ??
        GoRouter(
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
              builder: (context, state) =>
                  const Scaffold(body: Text('Diagnostics Screen')),
            ),
            GoRoute(
              path: '/login',
              builder: (context, state) =>
                  const Scaffold(body: Text('Login Screen')),
            ),
          ],
        );

    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        preferencesRepositoryProvider.overrideWithValue(mockPrefsRepo),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
        if (user != null)
          authControllerProvider.overrideWith(() => _MockAuthNotifier(user)),
        if (accentOverride != null)
          themeControllerProvider.overrideWith(
            () => _MockThemeNotifier(accentOverride),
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
      child: MaterialApp.router(routerConfig: effectiveRouter),
    );
  }

  group('SettingsScreen Widget & Integration Tests', () {
    testWidgets('1. Renders all expected Settings sections and header', (
      tester,
    ) async {
      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      // Header
      expect(find.text('SETTINGS'), findsOneWidget);
      expect(find.text('Preferences & Account'), findsOneWidget);

      // Section A: Appearance
      expect(find.byType(AppearanceSettingsSection), findsOneWidget);
      expect(find.text('Spatial Theme Color'), findsOneWidget);
      expect(
        find.text('Drag the slider to customize your glowing accent color.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('selected_accent_color_indicator')),
        findsOneWidget,
      );
      expect(find.byType(SpatialThemeGradientSlider), findsOneWidget);

      // Section B: Planning & Deadlines
      expect(find.byType(DeadlineSettingsSection), findsOneWidget);
      expect(find.text('Daily Planning Deadline'), findsOneWidget);

      // Section C: Protection & Permissions
      expect(
        find.byKey(const Key('settings_permissions_card')),
        findsOneWidget,
      );
      expect(find.text('Device Permissions'), findsOneWidget);

      // Section D: Account & Privacy
      expect(find.byKey(const Key('account_lifecycle_card')), findsOneWidget);
      expect(find.text('Account & Data Privacy'), findsOneWidget);

      // Section E: Developer Diagnostics
      expect(
        find.byKey(const Key('developer_diagnostics_card')),
        findsOneWidget,
      );
      expect(find.text('Developer Diagnostics'), findsOneWidget);

      // Section F: About
      expect(find.byKey(const Key('about_settings_card')), findsOneWidget);
      expect(find.text('About OKOA SEM'), findsOneWidget);
      expect(find.byKey(const Key('about_version_text')), findsOneWidget);
      expect(find.text('1.0.0 (1)'), findsOneWidget);
    });

    testWidgets(
      '2. Appearance gradient slider updates live theme and persists via ThemeController',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        final sliderArea = find.byKey(
          const Key('spatial_theme_slider_gesture_area'),
        );
        expect(sliderArea, findsOneWidget);

        // Tap center of gradient track -> Cyan (#00FFFF)
        await tester.tapAt(tester.getRect(sliderArea).center);
        await tester.pumpAndSettle();

        verify(() => mockPrefsRepo.setString('accent_color', '#00FFFF'))
            .called(1);

        final settingsText = tester.widget<Text>(find.text('SETTINGS'));
        expect(settingsText.style?.color, equals(const Color(0xFF00FFFF)));

        final indicatorDecoration =
            tester
                    .widget<Container>(
                      find.byKey(const Key('selected_accent_color_indicator')),
                    )
                    .decoration
                as BoxDecoration;
        expect(indicatorDecoration.color, equals(const Color(0xFF00FFFF)));
      },
    );

    testWidgets(
      '3. Deadline section accurately reflects fixed deadline and non-editable policy',
      (tester) async {
        await tester.pumpWidget(
          createSubject(
            deadlineOverride: const PlanningDeadlineConfig(
              time: TimeOfDay(hour: 7, minute: 0),
              timezonePolicy: 'Local Device Time',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('07:00'), findsOneWidget);
        expect(find.textContaining('Non-editable'), findsOneWidget);
        expect(find.byKey(const Key('change_deadline_button')), findsNothing);
      },
    );

    testWidgets(
      '4. Protection & permissions section navigates to PermissionEducationScreen',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        final permButton = find.byKey(const Key('settings_permissions_button'));
        await tester.ensureVisible(permButton);
        await tester.tap(permButton);
        await tester.pumpAndSettle();

        expect(find.text('Permissions Education Screen'), findsOneWidget);
      },
    );

    testWidgets(
      '5. Protection recovery action deep links to system settings when degraded',
      (tester) async {
        await tester.pumpWidget(
          createSubject(healthOverride: EnforcementHealth.disabled),
        );
        await tester.pumpAndSettle();

        expect(find.text('Accessibility Service Disabled'), findsOneWidget);
        final recoveryButton = find.byKey(
          const Key('enforcement_recovery_settings_button'),
        );
        expect(recoveryButton, findsOneWidget);

        await tester.ensureVisible(recoveryButton);
        await tester.tap(recoveryButton);
        await tester.pumpAndSettle();

        verify(() => mockPlatformService.requestAccessibilitySettings())
            .called(1);
      },
    );

    testWidgets(
      '6. Account section displays user details and logout invokes auth controller',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(find.text('John Doe'), findsOneWidget);
        expect(find.text('student@university.edu'), findsOneWidget);

        final logoutButton = find.byKey(const Key('account_logout_button'));
        await tester.ensureVisible(logoutButton);
        await tester.tap(logoutButton);
        await tester.pumpAndSettle();

        verify(() => mockAuthRepo.logout()).called(1);
      },
    );

    testWidgets(
      '7. Account deletion requires explicit confirmation and calls deleteAccount',
      (tester) async {
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        final deleteButton = find.byKey(const Key('delete_account_button'));
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        // Dialog presented
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Delete Account'),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'This will permanently delete all your cloud data. This cannot be undone.',
          ),
          findsOneWidget,
        );

        // Cancel dismisses dialog without deleting
        final cancelButton = find.byKey(
          const Key('cancel_delete_account_button'),
        );
        await tester.tap(cancelButton);
        await tester.pumpAndSettle();

        expect(find.text('Delete Permanently'), findsNothing);
        verifyNever(() => mockAuthRepo.deleteAccount());

        // Open again and confirm deletion
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        final confirmButton = find.byKey(
          const Key('confirm_delete_account_button'),
        );
        await tester.tap(confirmButton);
        await tester.pumpAndSettle();

        verify(() => mockAuthRepo.deleteAccount()).called(1);
      },
    );

    testWidgets('8. Developer diagnostics navigates to /diagnostics route', (
      tester,
    ) async {
      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      final diagButton = find.byKey(const Key('open_diagnostics_button'));
      await tester.ensureVisible(diagButton);
      await tester.tap(diagButton);
      await tester.pumpAndSettle();

      expect(find.text('Diagnostics Screen'), findsOneWidget);
    });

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
            child: createSubject(healthOverride: EnforcementHealth.disabled),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('settings_screen')), findsOneWidget);
      },
    );

    testWidgets(
      '10. Respects dynamic user-selected accent color and preserves selection across navigation',
      (tester) async {
        const customAccent = Color(0xFF14B8A6);
        await tester.pumpWidget(createSubject(accentOverride: customAccent));
        await tester.pumpAndSettle();

        final initialSettingsText = tester.widget<Text>(find.text('SETTINGS'));
        expect(initialSettingsText.style?.color, equals(customAccent));

        final indicatorDecoration =
            tester
                    .widget<Container>(
                      find.byKey(const Key('selected_accent_color_indicator')),
                    )
                    .decoration
                as BoxDecoration;
        expect(indicatorDecoration.color, equals(customAccent));

        // Navigate away to permissions and back
        final permButton = find.byKey(const Key('settings_permissions_button'));
        await tester.ensureVisible(permButton);
        await tester.tap(permButton);
        await tester.pumpAndSettle();
        expect(find.text('Permissions Education Screen'), findsOneWidget);

        final router = GoRouter.of(
          tester.element(find.text('Permissions Education Screen')),
        );
        router.go('/settings');
        await tester.pumpAndSettle();

        final restoredSettingsText = tester.widget<Text>(find.text('SETTINGS'));
        expect(restoredSettingsText.style?.color, equals(customAccent));
      },
    );
  });
}

class _MockAuthNotifier extends AuthController {
  final UserEntity? _user;

  _MockAuthNotifier(this._user);

  @override
  Future<UserEntity?> build() async {
    return _user;
  }

  @override
  Future<Result<void>> deleteAccount() async {
    final authRepo = ref.read(authRepositoryProvider);
    return authRepo.deleteAccount();
  }
}

class _MockThemeNotifier extends ThemeController {
  final Color _color;

  _MockThemeNotifier(this._color);

  @override
  Future<Color> build() async {
    return _color;
  }
}

class _MockDeadlineNotifier extends DeadlineSettingsController {
  final PlanningDeadlineConfig _config;

  _MockDeadlineNotifier(this._config);

  @override
  Future<PlanningDeadlineConfig?> build() async {
    return _config;
  }
}

class _MockHealthNotifier extends EnforcementHealthController {
  final EnforcementHealth _health;

  _MockHealthNotifier(this._health);

  @override
  Future<EnforcementHealth> build() async {
    return _health;
  }
}
