import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/features/enforcement/data/enforcement_audit_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_audit_event.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/enforcement/presentation/widgets/enforcement_health_banner.dart';
import 'package:mocktail/mocktail.dart';

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class FakeEnforcementAuditService implements EnforcementAuditService {
  @override
  Future<void> recordEvent(EnforcementAuditEvent event) async {}

  @override
  Future<List<EnforcementAuditEvent>> getRecentEvents() async => [];

  @override
  Future<void> clearLogs() async {}
}

void main() {
  group('EnforcementHealthController Unit Tests', () {
    late MockPlatformCapabilityService mockCapabilityService;
    late MockEnforcementPlatformService mockPlatformService;
    late FakeEnforcementAuditService fakeAuditService;
    late ProviderContainer container;

    setUp(() {
      mockCapabilityService = MockPlatformCapabilityService();
      mockPlatformService = MockEnforcementPlatformService();
      fakeAuditService = FakeEnforcementAuditService();

      when(() => mockPlatformService.requestAccessibilitySettings())
          .thenAnswer((_) async {});
    });

    tearDown(() {
      container.dispose();
    });

    ProviderContainer createContainer() {
      return ProviderContainer(
        overrides: [
          platformCapabilityServiceProvider.overrideWithValue(
            mockCapabilityService,
          ),
          enforcementPlatformServiceProvider.overrideWithValue(
            mockPlatformService,
          ),
          enforcementAuditServiceProvider.overrideWithValue(fakeAuditService),
        ],
      );
    }

    test('1. Enabled health state: maps to enabled when capability is supported and service is active', () async {
      when(
        () => mockCapabilityService.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        ),
      ).thenAnswer((_) async => CapabilityStatus.supported);
      when(() => mockPlatformService.isAccessibilityServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => true);

      container = createContainer();

      final health = await container.read(
        enforcementHealthControllerProvider.future,
      );

      expect(health, equals(EnforcementHealth.enabled));
      expect(health.isOperational, isTrue);
      expect(health.requiresAction, isFalse);
    });

    test('2. Disabled health state: maps to disabled when permission is required in settings', () async {
      when(
        () => mockCapabilityService.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        ),
      ).thenAnswer((_) async => CapabilityStatus.permissionRequired);
      when(() => mockPlatformService.isAccessibilityServiceEnabled())
          .thenAnswer((_) async => false);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => false);

      container = createContainer();

      final health = await container.read(
        enforcementHealthControllerProvider.future,
      );

      expect(health, equals(EnforcementHealth.disabled));
      expect(health.isOperational, isFalse);
      expect(health.requiresAction, isTrue);
    });

    test('3. Disconnected health state: maps to disconnected when enabled in settings but service process is unbound', () async {
      when(
        () => mockCapabilityService.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        ),
      ).thenAnswer((_) async => CapabilityStatus.supported);
      when(() => mockPlatformService.isAccessibilityServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => false);

      container = createContainer();

      final health = await container.read(
        enforcementHealthControllerProvider.future,
      );

      expect(health, equals(EnforcementHealth.disconnected));
      expect(health.isOperational, isFalse);
      expect(health.requiresAction, isTrue);
    });

    test('4. Permission unavailable state: maps when capability is denied or unsupported', () async {
      when(
        () => mockCapabilityService.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        ),
      ).thenAnswer((_) async => CapabilityStatus.permissionDenied);

      container = createContainer();

      final health = await container.read(
        enforcementHealthControllerProvider.future,
      );

      expect(health, equals(EnforcementHealth.permissionUnavailable));
      expect(health.isOperational, isFalse);
      expect(health.requiresAction, isTrue);
    });

    test('5. checkHealth re-evaluates and updates controller state on lifecycle resume', () async {
      // Start in disabled state
      when(
        () => mockCapabilityService.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        ),
      ).thenAnswer((_) async => CapabilityStatus.permissionRequired);
      when(() => mockPlatformService.isAccessibilityServiceEnabled())
          .thenAnswer((_) async => false);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => false);

      container = createContainer();

      final initial = await container.read(
        enforcementHealthControllerProvider.future,
      );
      expect(initial, equals(EnforcementHealth.disabled));

      // Simulate user enabling service and returning (lifecycle resume)
      when(
        () => mockCapabilityService.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        ),
      ).thenAnswer((_) async => CapabilityStatus.supported);
      when(() => mockPlatformService.isAccessibilityServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => true);

      await container
          .read(enforcementHealthControllerProvider.notifier)
          .checkHealth();

      final updated = container.read(enforcementHealthControllerProvider).value;
      expect(updated, equals(EnforcementHealth.enabled));
      expect(updated?.isOperational, isTrue);
    });

    test(
      '6. requestAccessibilitySettings delegates to platform service',
      () async {
        when(
          () => mockCapabilityService.checkCapabilityAvailability(
            'ACCESSIBILITY_SERVICE',
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);
        when(() => mockPlatformService.isAccessibilityServiceEnabled())
            .thenAnswer((_) async => true);
        when(() => mockPlatformService.isAccessibilityServiceActive())
            .thenAnswer((_) async => true);

        container = createContainer();
        await container.read(enforcementHealthControllerProvider.future);

        await container
            .read(enforcementHealthControllerProvider.notifier)
            .requestAccessibilitySettings();

        verify(() => mockPlatformService.requestAccessibilitySettings())
            .called(1);
      },
    );
  });

  group('EnforcementHealthBanner Widget Tests', () {
    late MockPlatformCapabilityService mockCapabilityService;
    late MockEnforcementPlatformService mockPlatformService;

    setUp(() {
      mockCapabilityService = MockPlatformCapabilityService();
      mockPlatformService = MockEnforcementPlatformService();

      when(() => mockPlatformService.requestAccessibilitySettings())
          .thenAnswer((_) async {});
    });

    testWidgets(
      'a) Renders disabled instructions, fallback notice, and deep-link button when disabled',
      (tester) async {
        when(
          () => mockCapabilityService.checkCapabilityAvailability(
            'ACCESSIBILITY_SERVICE',
          ),
        ).thenAnswer((_) async => CapabilityStatus.permissionRequired);
        when(() => mockPlatformService.isAccessibilityServiceEnabled())
            .thenAnswer((_) async => false);
        when(() => mockPlatformService.isAccessibilityServiceActive())
            .thenAnswer((_) async => false);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              platformCapabilityServiceProvider.overrideWithValue(
                mockCapabilityService,
              ),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              enforcementAuditServiceProvider.overrideWithValue(
                FakeEnforcementAuditService(),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: EnforcementHealthBanner()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('enforcement_health_banner')),
          findsOneWidget,
        );
        expect(find.text('Accessibility Service Disabled'), findsOneWidget);
        expect(
          find.byKey(const Key('enforcement_health_missing_capability_text')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('enforcement_health_fallback_text')),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Fallback Active: In-app planning locks remain fully active',
          ),
          findsOneWidget,
        );

        final buttonFinder = find.byKey(
          const Key('enforcement_recovery_settings_button'),
        );
        expect(buttonFinder, findsOneWidget);

        await tester.tap(buttonFinder);
        await tester.pump();

        verify(() => mockPlatformService.requestAccessibilitySettings())
            .called(1);
      },
    );

    testWidgets(
      'b) Renders disconnected instructions and settings button when service is disconnected',
      (tester) async {
        when(
          () => mockCapabilityService.checkCapabilityAvailability(
            'ACCESSIBILITY_SERVICE',
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);
        when(() => mockPlatformService.isAccessibilityServiceEnabled())
            .thenAnswer((_) async => true);
        when(() => mockPlatformService.isAccessibilityServiceActive())
            .thenAnswer((_) async => false);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              platformCapabilityServiceProvider.overrideWithValue(
                mockCapabilityService,
              ),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              enforcementAuditServiceProvider.overrideWithValue(
                FakeEnforcementAuditService(),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: EnforcementHealthBanner()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Accessibility Service Disconnected'), findsOneWidget);
        expect(
          find.textContaining('service was temporarily unbound'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('enforcement_recovery_settings_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets('c) Hides banner when healthy and showWhenHealthy is false', (
      tester,
    ) async {
      when(
        () => mockCapabilityService.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        ),
      ).thenAnswer((_) async => CapabilityStatus.supported);
      when(() => mockPlatformService.isAccessibilityServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            platformCapabilityServiceProvider.overrideWithValue(
              mockCapabilityService,
            ),
            enforcementPlatformServiceProvider.overrideWithValue(
              mockPlatformService,
            ),
            enforcementAuditServiceProvider.overrideWithValue(
              FakeEnforcementAuditService(),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: EnforcementHealthBanner(showWhenHealthy: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('enforcement_health_banner')), findsNothing);
    });

    testWidgets(
      'd) Renders verified active banner when healthy and showWhenHealthy is true',
      (tester) async {
        when(
          () => mockCapabilityService.checkCapabilityAvailability(
            'ACCESSIBILITY_SERVICE',
          ),
        ).thenAnswer((_) async => CapabilityStatus.supported);
        when(() => mockPlatformService.isAccessibilityServiceEnabled())
            .thenAnswer((_) async => true);
        when(() => mockPlatformService.isAccessibilityServiceActive())
            .thenAnswer((_) async => true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              platformCapabilityServiceProvider.overrideWithValue(
                mockCapabilityService,
              ),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              enforcementAuditServiceProvider.overrideWithValue(
                FakeEnforcementAuditService(),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: EnforcementHealthBanner(showWhenHealthy: true),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('enforcement_health_banner')),
          findsOneWidget,
        );
        expect(find.text('Protection Verified & Active'), findsOneWidget);
        expect(find.text('ENABLED'), findsOneWidget);
        expect(
          find.byKey(const Key('enforcement_recovery_settings_button')),
          findsNothing,
        );
      },
    );
  });
}
