import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_audit_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/data/repositories/local_override_repository_impl.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/entities/user_enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/services/override_policy_engine.dart';
import 'package:mobile/features/enforcement/presentation/controllers/emergency_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/presentation/screens/restriction_screen.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime.utc(2026, 10, 20, 10, 0);
  final dayKey = OverridePolicyEngine.formatCalendarDayKey(fixedNow);

  final testTask = TaskEntity(
    id: 'task_app_1',
    title: 'Distraction-free Study',
    description: 'Focus block',
    taskType: TaskType.application,
    restrictedApps: ['com.instagram.android', 'com.tiktok.android'],
    permittedApps: [],
    createdAt: fixedNow.subtract(const Duration(days: 1)),
    updatedAt: fixedNow.subtract(const Duration(days: 1)),
  );

  const testTemplate = ScheduleTemplateEntity(
    id: 'tpl_1',
    taskId: 'task_app_1',
    startTime: '10:00',
    endTime: '12:00',
    recurrenceRules: [DateTime.tuesday],
    timezonePolicy: 'Africa/Nairobi',
  );

  final testOccurrence = ScheduleOccurrenceEntity(
    id: 'occ_1',
    templateId: 'tpl_1',
    scheduledDate: fixedNow,
    actualStartTime: fixedNow,
    actualEndTime: fixedNow.add(const Duration(hours: 2)),
    status: 'pending',
  );

  group('Phase 10 — Task 5: Emergency Access Controller & Repository Tests', () {
    late AppDatabase database;
    late LocalOverrideRepositoryImpl overrideRepository;
    late MockPreferencesRepository mockPreferences;
    late MockEnforcementPlatformService mockPlatformService;
    late MockScheduleRepository mockScheduleRepository;
    late MockTaskRepository mockTaskRepository;
    late MockTimeService mockTimeService;
    late ProviderContainer container;

    String? storedAuditJson;

    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      overrideRepository = LocalOverrideRepositoryImpl(database);
      mockPreferences = MockPreferencesRepository();
      mockPlatformService = MockEnforcementPlatformService();
      mockScheduleRepository = MockScheduleRepository();
      mockTaskRepository = MockTaskRepository();
      mockTimeService = MockTimeService();
      storedAuditJson = null;

      when(() => mockTimeService.now()).thenReturn(fixedNow);

      when(
        () => mockPreferences.getString(
          LocalEnforcementAuditServiceImpl.preferencesKey,
        ),
      ).thenAnswer((_) async => storedAuditJson);

      when(
        () => mockPreferences.setString(
          LocalEnforcementAuditServiceImpl.preferencesKey,
          any(),
        ),
      ).thenAnswer((invocation) async {
        storedAuditJson = invocation.positionalArguments[1] as String;
      });

      when(() => mockScheduleRepository.getActiveOccurrencesAt(any()))
          .thenAnswer((_) async => [testOccurrence]);

      when(() => mockScheduleRepository.getTemplateById('tpl_1'))
          .thenAnswer((_) async => testTemplate);

      when(() => mockTaskRepository.getTaskById('task_app_1'))
          .thenAnswer((_) async => testTask);

      when(() => mockPlatformService.updateRestrictedPackages(any()))
          .thenAnswer((_) async {});

      when(() => mockPlatformService.setEnforcementActive(any()))
          .thenAnswer((_) async => true);

      container = ProviderContainer(
        overrides: [
          overrideRepositoryProvider.overrideWithValue(overrideRepository),
          preferencesRepositoryProvider.overrideWithValue(mockPreferences),
          enforcementPlatformServiceProvider.overrideWithValue(
            mockPlatformService,
          ),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          timeServiceProvider.overrideWithValue(mockTimeService),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await database.close();
    });

    test(
      '1. Emergency access bypasses exhausted daily quota (2/2 ordinary used)',
      () async {
        // Exhaust ordinary allowance: create 2 ordinary overrides earlier in the day
        final t1 = fixedNow.subtract(const Duration(hours: 3));
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Ordinary 1',
          currentTime: t1,
        );
        final t2 = fixedNow.subtract(const Duration(hours: 2));
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Ordinary 2',
          currentTime: t2,
        );

        // Verify day has 2 ordinary overrides
        final ordinaryRecords = await overrideRepository.getOverridesForDay(
          dayKey,
        );
        expect(ordinaryRecords.length, equals(2));

        // Attempting a 3rd ordinary override should fail with quota exhaustion
        expect(
          () => overrideRepository.createOverride(
            localDayKey: dayKey,
            reason: 'Ordinary 3',
            currentTime: fixedNow,
          ),
          throwsException,
        );

        // Activating emergency access via EmergencyController MUST succeed despite quota
        final emergencySession = await container
            .read(emergencyControllerProvider.notifier)
            .activateEmergencyAccess();

        expect(emergencySession.isEmergency, isTrue);
        expect(emergencySession.reason, equals('Emergency Access'));
        expect(
          emergencySession.expiresAt,
          equals(fixedNow.add(const Duration(minutes: 30))),
        );

        // Verify active override in repository is now the emergency override
        final activeOverride = await overrideRepository.getActiveOverride(
          currentTime: fixedNow,
        );
        expect(activeOverride, isNotNull);
        expect(activeOverride!.id, equals(emergencySession.id));
        expect(activeOverride.isEmergency, isTrue);
      },
    );

    test('2. Audit event is logged with zero sensitive telemetry', () async {
      final auditService = container.read(enforcementAuditServiceProvider);

      await container
          .read(emergencyControllerProvider.notifier)
          .activateEmergencyAccess();

      final events = await auditService.getRecentEvents();
      expect(events, isNotEmpty);

      final emergencyEvent = events.firstWhere(
        (e) => e.eventCategory == 'emergency_activated',
      );
      expect(emergencyEvent.outcome, equals('granted'));
      expect(emergencyEvent.packageIdentifier, isNull);
      expect(emergencyEvent.occurrenceId, equals('occ_1'));

      // Strict privacy check: ensure map representation contains NO user content, SMS, or locations
      final map = emergencyEvent.toMap();
      expect(map.containsKey('screenText'), isFalse);
      expect(map.containsKey('smsContent'), isFalse);
      expect(map.containsKey('callLog'), isFalse);
      expect(map.containsKey('gpsLocation'), isFalse);
    });

    test('3. Activating emergency access immediately forces EnforcementStatus.overridden and clears native restrictions', () async {
      // Initialize enforcement controller
      final initialResult = await container.read(
        enforcementControllerProvider.future,
      );
      expect(initialResult.status, equals(EnforcementStatus.active));
      expect(initialResult.restrictedApps, contains('com.instagram.android'));

      // Platform service received active restrictions
      verify(
        () => mockPlatformService.updateRestrictedPackages([
          'com.instagram.android',
          'com.tiktok.android',
        ]),
      ).called(1);
      verify(() => mockPlatformService.setEnforcementActive(true)).called(1);

      // Now activate emergency access
      await container
          .read(emergencyControllerProvider.notifier)
          .activateEmergencyAccess();

      // Enforcement controller must be in overridden status
      final updatedResult = container.read(enforcementControllerProvider).value;
      expect(updatedResult?.status, equals(EnforcementStatus.overridden));
      expect(updatedResult?.restrictedApps, isEmpty);

      // Platform service must have received empty restrictions and inactive state
      verify(() => mockPlatformService.updateRestrictedPackages([])).called(1);
      verify(() => mockPlatformService.setEnforcementActive(false)).called(1);
    });

    test('4. Emergency access expiration restores active enforcement if schedule is active', () async {
      // Activate emergency access
      final emergencySession = await container
          .read(emergencyControllerProvider.notifier)
          .activateEmergencyAccess();
      expect(emergencySession.isEmergency, isTrue);

      expect(
        container.read(enforcementControllerProvider).value?.status,
        equals(EnforcementStatus.overridden),
      );

      // Advance time past 30 minutes (session expired)
      final expiredTime = fixedNow.add(const Duration(minutes: 31));
      when(() => mockTimeService.now()).thenReturn(expiredTime);

      // Trigger enforcement refresh
      await container
          .read(enforcementControllerProvider.notifier)
          .refreshEnforcement();

      final restoredResult = container
          .read(enforcementControllerProvider)
          .value;
      expect(restoredResult?.status, equals(EnforcementStatus.active));
      expect(restoredResult?.restrictedApps, contains('com.instagram.android'));

      // Verify repository expired the emergency record
      final expiredRecord = await overrideRepository.getActiveOverride(
        currentTime: expiredTime,
      );
      expect(expiredRecord, isNull);
    });
  });

  group('RestrictionScreen Emergency Access Widget & Dialog Tests', () {
    late MockPreferencesRepository mockPreferences;
    late MockEnforcementPlatformService mockPlatformService;
    late MockTimeService mockTimeService;
    late MockScheduleRepository mockScheduleRepository;
    late MockTaskRepository mockTaskRepository;
    late AppDatabase database;
    late LocalOverrideRepositoryImpl overrideRepository;

    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      overrideRepository = LocalOverrideRepositoryImpl(database);
      mockPreferences = MockPreferencesRepository();
      mockPlatformService = MockEnforcementPlatformService();
      mockScheduleRepository = MockScheduleRepository();
      mockTaskRepository = MockTaskRepository();
      mockTimeService = MockTimeService();

      when(() => mockTimeService.now()).thenReturn(fixedNow);
      when(() => mockPreferences.getString(any()))
          .thenAnswer((_) async => null);
      when(() => mockPreferences.setString(any(), any()))
          .thenAnswer((_) async {});
      when(() => mockPlatformService.updateRestrictedPackages(any()))
          .thenAnswer((_) async {});
      when(() => mockPlatformService.setEnforcementActive(any()))
          .thenAnswer((_) async => true);
      when(() => mockScheduleRepository.getActiveOccurrencesAt(any()))
          .thenAnswer((_) async => [testOccurrence]);
      when(() => mockScheduleRepository.getTemplateById('tpl_1'))
          .thenAnswer((_) async => testTemplate);
      when(() => mockTaskRepository.getTaskById('task_app_1'))
          .thenAnswer((_) async => testTask);
    });

    tearDown(() async {
      await database.close();
    });

    Widget createTestApp() {
      return ProviderScope(
        overrides: [
          overrideRepositoryProvider.overrideWithValue(overrideRepository),
          preferencesRepositoryProvider.overrideWithValue(mockPreferences),
          enforcementPlatformServiceProvider.overrideWithValue(
            mockPlatformService,
          ),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          timeServiceProvider.overrideWithValue(mockTimeService),
          userEnforcementStatusProvider.overrideWithValue(
            UserEnforcementStatus.protectionActive,
          ),
        ],
        child: const MaterialApp(
          home: RestrictionScreen(
            blockedPackage: 'com.tiktok.android',
            activeTaskTitle: 'Deep Study Block',
          ),
        ),
      );
    }

    testWidgets(
      'renders Emergency Access button with >= 48dp touch target standard',
      (tester) async {
        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        final emergencyButtonFinder = find.byKey(
          const Key('restriction_emergency_access_button'),
        );
        expect(emergencyButtonFinder, findsOneWidget);
        expect(find.text('Emergency Access'), findsOneWidget);

        final size = tester.getSize(emergencyButtonFinder);
        expect(size.height, greaterThanOrEqualTo(48.0));
      },
    );

    testWidgets(
      'tapping Emergency Access displays confirmation dialog; Cancel dismisses it without activation',
      (tester) async {
        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Tap the Emergency Access button
        final emergencyButtonFinder = find.byKey(
          const Key('restriction_emergency_access_button'),
        );
        await tester.ensureVisible(emergencyButtonFinder);
        await tester.tap(emergencyButtonFinder);
        await tester.pumpAndSettle();

        // Dialog should be presented
        expect(
          find.byKey(const Key('emergency_access_dialog')),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Emergency access immediately suspends all application restrictions for 30 minutes',
          ),
          findsOneWidget,
        );

        // Tap Cancel button
        await tester.tap(
          find.byKey(const Key('emergency_access_cancel_button')),
        );
        await tester.pumpAndSettle();

        // Dialog dismissed
        expect(find.byKey(const Key('emergency_access_dialog')), findsNothing);

        // No override created
        final activeOverride = await overrideRepository.getActiveOverride(
          currentTime: fixedNow,
        );
        expect(activeOverride, isNull);
      },
    );

    testWidgets(
      'confirming Emergency Access in dialog activates override and displays SnackBar',
      (tester) async {
        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Tap the Emergency Access button
        final emergencyButtonFinder = find.byKey(
          const Key('restriction_emergency_access_button'),
        );
        await tester.ensureVisible(emergencyButtonFinder);
        await tester.tap(emergencyButtonFinder);
        await tester.pumpAndSettle();

        // Confirm
        await tester.tap(
          find.byKey(const Key('emergency_access_confirm_button')),
        );
        await tester.pumpAndSettle();

        // Dialog dismissed
        expect(find.byKey(const Key('emergency_access_dialog')), findsNothing);

        // SnackBar shown
        expect(
          find.text('Emergency access active for 30 minutes.'),
          findsOneWidget,
        );

        // Emergency override active in repository
        final activeOverride = await overrideRepository.getActiveOverride(
          currentTime: fixedNow,
        );
        expect(activeOverride, isNotNull);
        expect(activeOverride!.isEmergency, isTrue);
      },
    );
  });
}
