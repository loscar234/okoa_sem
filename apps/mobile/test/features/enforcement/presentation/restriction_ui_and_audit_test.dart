import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_audit_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_audit_event.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_policy_result.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/entities/user_enforcement_status.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/domain/repositories/override_repository.dart';
import 'package:mobile/features/enforcement/presentation/screens/restriction_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockTimeService extends Mock implements TimeService {}

class MockOverrideRepository extends Mock implements OverrideRepository {}

void main() {
  group('EnforcementAuditService Unit & Privacy Tests', () {
    late MockPreferencesRepository mockPrefs;
    late EnforcementAuditService auditService;
    String? storedJson;

    setUp(() {
      mockPrefs = MockPreferencesRepository();
      auditService = LocalEnforcementAuditServiceImpl(mockPrefs);
      storedJson = null;

      when(
        () => mockPrefs.getString(
          LocalEnforcementAuditServiceImpl.preferencesKey,
        ),
      ).thenAnswer((_) async => storedJson);

      when(
        () => mockPrefs.setString(
          LocalEnforcementAuditServiceImpl.preferencesKey,
          any(),
        ),
      ).thenAnswer((invocation) async {
        storedJson = invocation.positionalArguments[1] as String;
      });

      when(
        () => mockPrefs.remove(LocalEnforcementAuditServiceImpl.preferencesKey),
      ).thenAnswer((_) async {
        storedJson = null;
      });
    });

    test('1. Records diagnostic event and retrieves accurately without sensitive payloads', () async {
      final event = EnforcementAuditEvent(
        id: 'evt_1',
        eventCategory: 'app_blocked',
        timestamp: DateTime.utc(2026, 10, 19, 15, 30),
        packageIdentifier: 'com.instagram.android',
        taskId: 'task_math_101',
        occurrenceId: 'occ_math_101',
        outcome: 'blocked',
        serviceOperational: true,
      );

      await auditService.recordEvent(event);

      final events = await auditService.getRecentEvents();
      expect(events.length, equals(1));
      final retrieved = events.first;
      expect(retrieved.id, equals('evt_1'));
      expect(retrieved.eventCategory, equals('app_blocked'));
      expect(retrieved.packageIdentifier, equals('com.instagram.android'));
      expect(retrieved.taskId, equals('task_math_101'));
      expect(retrieved.occurrenceId, equals('occ_math_101'));
      expect(retrieved.outcome, equals('blocked'));
      expect(retrieved.serviceOperational, isTrue);

      // Verify privacy: map representation contains NO raw screen text or keystroke fields
      final map = retrieved.toMap();
      expect(map.containsKey('screenText'), isFalse);
      expect(map.containsKey('userTypedText'), isFalse);
      expect(map.containsKey('windowNodes'), isFalse);
    });

    test(
      '2. Bounded ring buffer: strictly caps diagnostic log size to 50 items',
      () async {
        for (int i = 0; i < 65; i++) {
          await auditService.recordEvent(
            EnforcementAuditEvent(
              id: 'evt_$i',
              eventCategory: 'app_blocked',
              timestamp: DateTime.utc(
                2026,
                10,
                19,
                12,
                0,
              ).add(Duration(minutes: i)),
              packageIdentifier: 'com.distraction.app$i',
              outcome: 'blocked',
              serviceOperational: true,
            ),
          );
        }

        final events = await auditService.getRecentEvents();
        expect(events.length, equals(50));
        // First item must be the most recently logged (evt_64)
        expect(events.first.id, equals('evt_64'));
        // Oldest retained item in 50-item buffer must be evt_15 (evt_0 to evt_14 dropped)
        expect(events.last.id, equals('evt_15'));
      },
    );

    test('3. clearLogs removes all persisted diagnostic events', () async {
      await auditService.recordEvent(
        EnforcementAuditEvent(
          id: 'evt_test',
          eventCategory: 'permission_checked',
          timestamp: DateTime.utc(2026, 10, 19, 12, 0),
          outcome: 'granted',
          serviceOperational: true,
        ),
      );

      var events = await auditService.getRecentEvents();
      expect(events, isNotEmpty);

      await auditService.clearLogs();

      events = await auditService.getRecentEvents();
      expect(events, isEmpty);
    });
  });

  group('UserEnforcementStatus Pure Logic Tests', () {
    test(
      'Resolves correct user-facing status label based on health and policy',
      () {
        // 1. Disabled health -> 'Permission required'
        expect(
          UserEnforcementStatus.resolve(
            health: EnforcementHealth.disabled,
            policyResult: null,
          ).label,
          equals('Permission required'),
        );

        // 2. Disconnected health -> 'Recovery needed'
        expect(
          UserEnforcementStatus.resolve(
            health: EnforcementHealth.disconnected,
            policyResult: null,
          ).label,
          equals('Recovery needed'),
        );

        // 3. Permission unavailable -> 'Recovery needed'
        expect(
          UserEnforcementStatus.resolve(
            health: EnforcementHealth.permissionUnavailable,
            policyResult: null,
          ).label,
          equals('Recovery needed'),
        );

        // 4. Unconfirmed -> 'Protection status unknown'
        expect(
          UserEnforcementStatus.resolve(
            health: EnforcementHealth.statusUnconfirmed,
            policyResult: null,
          ).label,
          equals('Protection status unknown'),
        );

        // 5. Enabled health + active restricted policy -> 'Protection active'
        expect(
          UserEnforcementStatus.resolve(
            health: EnforcementHealth.enabled,
            policyResult: const EnforcementPolicyResult(
              status: EnforcementStatus.active,
              restrictedApps: {'com.tiktok'},
              permittedApps: {},
            ),
          ).label,
          equals('Protection active'),
        );

        // 6. Enabled health + idle policy -> 'No restriction scheduled'
        expect(
          UserEnforcementStatus.resolve(
            health: EnforcementHealth.enabled,
            policyResult: const EnforcementPolicyResult.idle(),
          ).label,
          equals('No restriction scheduled'),
        );
      },
    );
  });

  group('RestrictionScreen Presentation & Accessibility Tests', () {
    late MockPreferencesRepository mockPrefs;
    late MockEnforcementPlatformService mockPlatformService;
    late MockTimeService mockTimeService;
    late MockOverrideRepository mockOverrideRepo;

    setUp(() {
      mockPrefs = MockPreferencesRepository();
      mockPlatformService = MockEnforcementPlatformService();
      mockTimeService = MockTimeService();
      mockOverrideRepo = MockOverrideRepository();

      when(() => mockTimeService.now())
          .thenReturn(DateTime(2026, 10, 19, 14, 0));
      when(() => mockPrefs.getString(any())).thenAnswer((_) async => null);
      when(() => mockPrefs.setString(any(), any())).thenAnswer((_) async {});
      when(() => mockPlatformService.requestAccessibilitySettings())
          .thenAnswer((_) async {});
      when(() => mockOverrideRepo.getOverridesForDay(any()))
          .thenAnswer((_) async => []);
      when(
        () => mockOverrideRepo.getActiveOverride(
          currentTime: any(named: 'currentTime'),
        ),
      ).thenAnswer((_) async => null);
    });

    testWidgets(
      'a) Renders task name, scheduled end time, exact protection status, and explanation',
      (tester) async {
        final scheduledEnd = DateTime(2026, 10, 19, 16, 45);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesRepositoryProvider.overrideWithValue(mockPrefs),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
              timeServiceProvider.overrideWithValue(mockTimeService),
              userEnforcementStatusProvider.overrideWithValue(
                UserEnforcementStatus.protectionActive,
              ),
            ],
            child: MaterialApp(
              home: RestrictionScreen(
                blockedPackage: 'com.instagram.android',
                activeTaskTitle: 'Study Data Structures',
                scheduledEndTime: scheduledEnd,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Task name
        expect(
          find.text('Restricted during active session: Study Data Structures'),
          findsOneWidget,
        );

        // 2. Scheduled end time
        expect(find.text('Scheduled until 16:45'), findsOneWidget);

        // 3. Exact user-facing service status
        expect(find.text('PROTECTION ACTIVE'), findsOneWidget);

        // 4. Short explanation
        expect(
          find.text(
            'This app has been restricted to protect your study focus according to your active schedule.',
          ),
          findsOneWidget,
        );

        // 5. Intercepted package
        expect(find.text('com.instagram.android'), findsOneWidget);

        // 6. Action buttons
        expect(
          find.byKey(const Key('restriction_return_home_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('restriction_view_agenda_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'b) Displays permission recovery guidance and settings deep link when status is degraded',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesRepositoryProvider.overrideWithValue(mockPrefs),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
              timeServiceProvider.overrideWithValue(mockTimeService),
              userEnforcementStatusProvider.overrideWithValue(
                UserEnforcementStatus.permissionRequired,
              ),
            ],
            child: const MaterialApp(
              home: RestrictionScreen(
                blockedPackage: 'com.facebook.katana',
                activeTaskTitle: 'Calculus Revision',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Recovery card should be visible
        expect(
          find.byKey(const Key('restricted_recovery_guidance_card')),
          findsOneWidget,
        );
        expect(find.text('Permission required'), findsOneWidget);
        expect(
          find.textContaining(
            'In-app planning locks remain active, but strict blocking is paused',
          ),
          findsOneWidget,
        );

        final settingsButton = find.byKey(
          const Key('restriction_recovery_settings_button'),
        );
        expect(settingsButton, findsOneWidget);

        await tester.ensureVisible(settingsButton);
        await tester.tap(settingsButton);
        await tester.pump();

        verify(() => mockPlatformService.requestAccessibilitySettings())
            .called(1);
      },
    );

    testWidgets(
      'c) Accessibility touch targets meet the 48dp minimum standard',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesRepositoryProvider.overrideWithValue(mockPrefs),
              enforcementPlatformServiceProvider.overrideWithValue(
                mockPlatformService,
              ),
              overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
              timeServiceProvider.overrideWithValue(mockTimeService),
              userEnforcementStatusProvider.overrideWithValue(
                UserEnforcementStatus.recoveryNeeded,
              ),
            ],
            child: const MaterialApp(
              home: RestrictionScreen(blockedPackage: 'com.snapchat.android'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify touch targets on all interactive buttons
        final homeButtonSize = tester.getSize(
          find.byKey(const Key('restriction_return_home_button')),
        );
        expect(homeButtonSize.height, greaterThanOrEqualTo(48.0));

        final agendaButtonSize = tester.getSize(
          find.byKey(const Key('restriction_view_agenda_button')),
        );
        expect(agendaButtonSize.height, greaterThanOrEqualTo(48.0));

        final recoveryButtonSize = tester.getSize(
          find.byKey(const Key('restriction_recovery_settings_button')),
        );
        expect(recoveryButtonSize.height, greaterThanOrEqualTo(48.0));
      },
    );
  });
}
