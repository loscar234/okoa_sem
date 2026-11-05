import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/features/permissions/presentation/controllers/permission_controller.dart';
import 'package:mobile/features/permissions/presentation/screens/permission_education_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockPlatformCapabilityService mockService;

  setUp(() {
    mockService = MockPlatformCapabilityService();

    when(
      () => mockService.checkCapabilityAvailability(
        PermissionController.accessibilityServiceKey,
      ),
    ).thenAnswer((_) async => CapabilityStatus.permissionRequired);

    when(
      () => mockService.checkCapabilityAvailability(
        PermissionController.usageStatsKey,
      ),
    ).thenAnswer((_) async => CapabilityStatus.permissionRequired);

    when(
      () => mockService.checkCapabilityAvailability(
        PermissionController.systemAlertWindowKey,
      ),
    ).thenAnswer((_) async => CapabilityStatus.permissionRequired);

    when(
      () => mockService.checkCapabilityAvailability(
        PermissionController.ignoreBatteryOptimizationsKey,
      ),
    ).thenAnswer((_) async => CapabilityStatus.permissionRequired);

    when(() => mockService.requestCapabilityEnvironment(any()))
        .thenAnswer((_) async {});
  });

  Widget buildScreen() {
    return ProviderScope(
      overrides: [
        platformCapabilityServiceProvider.overrideWithValue(mockService),
      ],
      child: const MaterialApp(home: PermissionEducationScreen()),
    );
  }

  group('PermissionController Unit Tests', () {
    test('build() queries all capabilities and populates map state', () async {
      when(
        () => mockService.checkCapabilityAvailability(
          PermissionController.accessibilityServiceKey,
        ),
      ).thenAnswer((_) async => CapabilityStatus.supported);
      when(
        () => mockService.checkCapabilityAvailability(
          PermissionController.usageStatsKey,
        ),
      ).thenAnswer((_) async => CapabilityStatus.permissionRequired);
      when(
        () => mockService.checkCapabilityAvailability(
          PermissionController.systemAlertWindowKey,
        ),
      ).thenAnswer((_) async => CapabilityStatus.supported);
      when(
        () => mockService.checkCapabilityAvailability(
          PermissionController.ignoreBatteryOptimizationsKey,
        ),
      ).thenAnswer((_) async => CapabilityStatus.permissionRequired);

      final container = ProviderContainer(
        overrides: [
          platformCapabilityServiceProvider.overrideWithValue(mockService),
        ],
      );
      addTearDown(container.dispose);

      final statuses = await container.read(
        permissionControllerProvider.future,
      );

      expect(
        statuses[PermissionController.accessibilityServiceKey],
        equals(CapabilityStatus.supported),
      );
      expect(
        statuses[PermissionController.usageStatsKey],
        equals(CapabilityStatus.permissionRequired),
      );
      expect(
        statuses[PermissionController.systemAlertWindowKey],
        equals(CapabilityStatus.supported),
      );
      expect(
        statuses[PermissionController.ignoreBatteryOptimizationsKey],
        equals(CapabilityStatus.permissionRequired),
      );
    });

    test(
      'openSettingsFor() invokes service and refreshes capability state',
      () async {
        final container = ProviderContainer(
          overrides: [
            platformCapabilityServiceProvider.overrideWithValue(mockService),
          ],
        );
        addTearDown(container.dispose);

        await container.read(permissionControllerProvider.future);

        // When settings opened and permission granted
        when(
          () => mockService.checkCapabilityAvailability(
            PermissionController.accessibilityServiceKey,
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);

        await container
            .read(permissionControllerProvider.notifier)
            .openSettingsFor(PermissionController.accessibilityServiceKey);

        verify(
          () => mockService.requestCapabilityEnvironment(
            PermissionController.accessibilityServiceKey,
          ),
        ).called(1);

        final updated = container.read(permissionControllerProvider).value;
        expect(
          updated?[PermissionController.accessibilityServiceKey],
          equals(CapabilityStatus.supported),
        );
      },
    );
  });

  group('PermissionEducationScreen Widget & Lifecycle Tests', () {
    testWidgets('renders all capability cards with raw capability statuses', (
      tester,
    ) async {
      await tester.pumpWidget(buildScreen());
      await tester.pumpAndSettle();

      expect(find.text('Enforcement Permissions'), findsOneWidget);
      expect(find.text('Privacy & Device Protection'), findsOneWidget);
      expect(find.text('Accessibility Service'), findsOneWidget);
      expect(find.text('Usage Access Monitoring'), findsOneWidget);
      expect(find.text('Display Over Other Apps'), findsOneWidget);
      expect(find.text('Unrestricted Background Running'), findsOneWidget);

      // Verify raw capability statuses (Never says "Enforcement Active")
      expect(find.text('ACTION REQUIRED'), findsNWidgets(4));
      expect(find.text('Enforcement Active'), findsNothing);

      // Verify action buttons present when permission is required
      expect(
        find.byKey(const Key('open_accessibility_settings_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('open_usage_settings_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('open_overlay_settings_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('open_battery_settings_button')),
        findsOneWidget,
      );
    });

    testWidgets(
      'tapping "Open Accessibility Settings" invokes requestCapabilityEnvironment',
      (tester) async {
        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        final button = find.byKey(
          const Key('open_accessibility_settings_button'),
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        verify(
          () => mockService.requestCapabilityEnvironment(
            PermissionController.accessibilityServiceKey,
          ),
        ).called(1);
      },
    );

    testWidgets(
      'tapping "Open Usage Access Settings" invokes requestCapabilityEnvironment',
      (tester) async {
        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        final button = find.byKey(const Key('open_usage_settings_button'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        verify(
          () => mockService.requestCapabilityEnvironment(
            PermissionController.usageStatsKey,
          ),
        ).called(1);
      },
    );

    testWidgets(
      'displays "GRANTED" and hides buttons when capabilities are supported',
      (tester) async {
        when(
          () => mockService.checkCapabilityAvailability(
            PermissionController.accessibilityServiceKey,
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);
        when(
          () => mockService.checkCapabilityAvailability(
            PermissionController.usageStatsKey,
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);
        when(
          () => mockService.checkCapabilityAvailability(
            PermissionController.systemAlertWindowKey,
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);
        when(
          () => mockService.checkCapabilityAvailability(
            PermissionController.ignoreBatteryOptimizationsKey,
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);

        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        expect(find.text('GRANTED'), findsNWidgets(4));
        expect(
          find.byKey(const Key('open_accessibility_settings_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('open_usage_settings_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('open_overlay_settings_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('open_battery_settings_button')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'lifecycle resume (returning from Settings) automatically refreshes capability statuses',
      (tester) async {
        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        expect(find.text('ACTION REQUIRED'), findsNWidgets(4));

        // User goes to Android settings and enables Accessibility
        when(
          () => mockService.checkCapabilityAvailability(
            PermissionController.accessibilityServiceKey,
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);

        // App life cycle changes to paused then resumed
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        // Verify status indicator updated to GRANTED without manual reload
        expect(find.text('GRANTED'), findsOneWidget);
        expect(find.text('ACTION REQUIRED'), findsNWidgets(3));
        expect(
          find.byKey(const Key('open_accessibility_settings_button')),
          findsNothing,
        );
      },
    );

    testWidgets('manual refresh button re-fetches device capabilities', (
      tester,
    ) async {
      await tester.pumpWidget(buildScreen());
      await tester.pumpAndSettle();

      final refreshBtn = find.byKey(const Key('refresh_permissions_button'));
      expect(refreshBtn, findsOneWidget);

      await tester.tap(refreshBtn);
      await tester.pumpAndSettle();

      verify(
        () => mockService.checkCapabilityAvailability(
          PermissionController.accessibilityServiceKey,
        ),
      ).called(greaterThanOrEqualTo(2));
    });
  });
}
