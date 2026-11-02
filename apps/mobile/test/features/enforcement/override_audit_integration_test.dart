import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_audit_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/data/repositories/local_override_repository_impl.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_audit_event.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/presentation/controllers/emergency_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/override_ui_controller.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  late AppDatabase database;
  late PreferencesRepository preferencesRepository;
  late EnforcementAuditService auditService;
  late LocalOverrideRepositoryImpl overrideRepository;
  late LocalScheduleRepositoryImpl scheduleRepository;
  late LocalTaskRepositoryImpl taskRepository;
  late MockEnforcementPlatformService mockPlatformService;
  late MockPlatformCapabilityService mockCapabilityService;
  late MockTimeService mockTimeService;

  DateTime currentTime = DateTime.utc(2026, 10, 20, 10, 0);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    preferencesRepository = PreferencesRepositoryImpl(database);
    auditService = LocalEnforcementAuditServiceImpl(preferencesRepository);
    overrideRepository = LocalOverrideRepositoryImpl(database);
    scheduleRepository = LocalScheduleRepositoryImpl(database);
    taskRepository = LocalTaskRepositoryImpl(database);

    mockPlatformService = MockEnforcementPlatformService();
    mockCapabilityService = MockPlatformCapabilityService();
    mockTimeService = MockTimeService();

    currentTime = DateTime.utc(2026, 10, 20, 10, 0);
    when(() => mockTimeService.now()).thenAnswer((_) => currentTime);

    when(() => mockPlatformService.updateRestrictedPackages(any()))
        .thenAnswer((_) async {});
    when(() => mockPlatformService.setEnforcementActive(any()))
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isEnforcementActive())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.appBlockedStream)
        .thenAnswer((_) => const Stream.empty());

    when(() => mockCapabilityService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);
  });

  tearDown(() async {
    await database.close();
  });

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        preferencesRepositoryProvider.overrideWithValue(preferencesRepository),
        enforcementAuditServiceProvider.overrideWithValue(auditService),
        overrideRepositoryProvider.overrideWithValue(overrideRepository),
        scheduleRepositoryProvider.overrideWithValue(scheduleRepository),
        taskRepositoryProvider.overrideWithValue(taskRepository),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
        timeServiceProvider.overrideWithValue(mockTimeService),
      ],
    );
    return container;
  }

  group('Phase 10 — Task 7: Comprehensive Zero-Knowledge Override Audit Lifecycle', () {
    test('a) Every accepted, denied, expired, ended-early, and emergency override logs a corresponding durable audit record with zero sensitive data', () async {
      final container = createContainer();
      try {
        // 1. Request ordinary override -> logs override_requested & override_accepted
        final session = await container
            .read(overrideUiControllerProvider.notifier)
            .requestOverride(reason: 'Legitimate study research');

        expect(session.id, isNotNull);

        var events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory == EnforcementAuditCategories.overrideRequested,
          ),
          isTrue,
        );
        expect(
          events.any(
            (e) =>
                e.eventCategory == EnforcementAuditCategories.overrideAccepted,
          ),
          isTrue,
        );

        // Zero-Knowledge Privacy Verification
        for (final e in events) {
          final map = e.toMap();
          expect(map.containsKey('screenText'), isFalse);
          expect(map.containsKey('userTypedText'), isFalse);
          expect(map.containsKey('messageContent'), isFalse);
          expect(map.containsKey('locationCoordinates'), isFalse);
          expect(map.containsKey('keystrokes'), isFalse);
        }

        // 2. Denied override: second request while one is active -> logs override_denied
        await expectLater(
          container
              .read(overrideUiControllerProvider.notifier)
              .requestOverride(reason: 'Duplicate request'),
          throwsA(isA<ValidationFailure>()),
        );

        events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory == EnforcementAuditCategories.overrideDenied &&
                e.outcome.contains('already_active'),
          ),
          isTrue,
        );

        // 3. Early override termination -> logs override_ended_early
        await container
            .read(overrideUiControllerProvider.notifier)
            .cancelActiveOverride();

        events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory ==
                EnforcementAuditCategories.overrideEndedEarly,
          ),
          isTrue,
        );

        // 4. Quota exhaustion denial: use 2nd override, end it, then 3rd fails
        await container
            .read(overrideUiControllerProvider.notifier)
            .requestOverride(reason: 'Second valid override');
        await container
            .read(overrideUiControllerProvider.notifier)
            .cancelActiveOverride();

        // 3rd attempt: daily quota is exhausted (max 2/day)
        await expectLater(
          container
              .read(overrideUiControllerProvider.notifier)
              .requestOverride(reason: 'Third attempt after quota spent'),
          throwsA(isA<ValidationFailure>()),
        );

        events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory == EnforcementAuditCategories.overrideDenied &&
                e.outcome.contains('allowance_exhausted'),
          ),
          isTrue,
        );

        // 5. Expiration audit event: create an override on next day and advance clock past expiration
        currentTime = DateTime.utc(2026, 10, 21, 10, 0);
        final override3 = await overrideRepository.createOverride(
          id: 'override_to_expire',
          localDayKey: '2026-10-21',
          reason: 'Time-bound test',
          duration: const Duration(minutes: 5),
          currentTime: currentTime,
        );
        expect(override3.id, equals('override_to_expire'));

        // Controller recognizes active override
        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();

        // Advance time past 5 minutes
        currentTime = currentTime.add(const Duration(minutes: 6));
        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();

        events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory == EnforcementAuditCategories.overrideExpired,
          ),
          isTrue,
        );

        // 6. Emergency access activation and conclusion
        await container
            .read(emergencyControllerProvider.notifier)
            .activateEmergencyAccess(reason: 'Medical call');

        events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory ==
                EnforcementAuditCategories.emergencyActivated,
          ),
          isTrue,
        );

        await container
            .read(emergencyControllerProvider.notifier)
            .endEmergencyAccess();

        events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) => e.eventCategory == EnforcementAuditCategories.emergencyEnded,
          ),
          isTrue,
        );
      } finally {
        container.dispose();
      }
    });

    test('b) Permission recovery and status uncertainty log distinct diagnostic records', () async {
      final container = createContainer();
      try {
        // Simulate permission disabled
        when(() => mockCapabilityService.checkCapabilityAvailability(any()))
            .thenAnswer((_) async => CapabilityStatus.permissionRequired);
        when(() => mockPlatformService.isAccessibilityServiceEnabled())
            .thenAnswer((_) async => false);

        await container
            .read(enforcementHealthControllerProvider.notifier)
            .checkHealth();

        var events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory ==
                EnforcementAuditCategories.permissionRecoveryRequired,
          ),
          isTrue,
        );

        // Simulate status uncertain / error
        when(() => mockCapabilityService.checkCapabilityAvailability(any()))
            .thenThrow(Exception('Simulated platform failure'));

        await container
            .read(enforcementHealthControllerProvider.notifier)
            .checkHealth();

        events = await auditService.getRecentEvents();
        expect(
          events.any(
            (e) =>
                e.eventCategory == EnforcementAuditCategories.statusUncertain,
          ),
          isTrue,
        );
      } finally {
        container.dispose();
      }
    });
  });

  group('Phase 10 — Task 7: Audit Idempotency & Deduplication', () {
    test('a) Duplicate lifecycle events with identical ID or identical payload within 1s do not duplicate in audit log', () async {
      final now = DateTime.utc(2026, 10, 20, 11, 0);

      final event1 = EnforcementAuditEvent(
        id: 'unique_evt_1',
        eventCategory: EnforcementAuditCategories.overrideAccepted,
        timestamp: now,
        taskId: 'task_alpha',
        occurrenceId: 'occ_alpha',
        outcome: 'accepted',
        serviceOperational: true,
      );

      // Record first time
      await auditService.recordEvent(event1);
      var events = await auditService.getRecentEvents();
      expect(events.length, equals(1));

      // Re-record exact same event with same ID -> ignored
      await auditService.recordEvent(event1);
      events = await auditService.getRecentEvents();
      expect(events.length, equals(1));

      // Rapid identical trigger with different ID within 500ms -> ignored
      final duplicateRapidEvent = EnforcementAuditEvent(
        id: 'unique_evt_2_rapid',
        eventCategory: EnforcementAuditCategories.overrideAccepted,
        timestamp: now.add(const Duration(milliseconds: 500)),
        taskId: 'task_alpha',
        occurrenceId: 'occ_alpha',
        outcome: 'accepted',
        serviceOperational: true,
      );

      await auditService.recordEvent(duplicateRapidEvent);
      events = await auditService.getRecentEvents();
      expect(
        events.length,
        equals(1),
        reason: 'Rapid duplicate lifecycle event must be deduplicated',
      );

      // Different category or distinct timestamp (> 1s) is recorded properly
      final distinctEvent = EnforcementAuditEvent(
        id: 'unique_evt_3',
        eventCategory: EnforcementAuditCategories.overrideEndedEarly,
        timestamp: now.add(const Duration(seconds: 2)),
        taskId: 'task_alpha',
        occurrenceId: 'occ_alpha',
        outcome: 'ended_early',
        serviceOperational: true,
      );

      await auditService.recordEvent(distinctEvent);
      events = await auditService.getRecentEvents();
      expect(events.length, equals(2));
    });

    test('b) 50-event bounded FIFO ring buffer retains newest events and evicts oldest', () async {
      final baseTime = DateTime.utc(2026, 10, 20, 12, 0);

      // Record 60 events sequentially spaced by 2 seconds each
      for (int i = 1; i <= 60; i++) {
        await auditService.recordEvent(
          EnforcementAuditEvent(
            id: 'event_sequence_$i',
            eventCategory: EnforcementAuditCategories.restrictionReconciled,
            timestamp: baseTime.add(Duration(seconds: i * 2)),
            outcome: 'step_$i',
            serviceOperational: true,
          ),
        );
      }

      final events = await auditService.getRecentEvents();
      expect(
        events.length,
        equals(50),
        reason: 'Bounded ring buffer must strictly enforce ceiling of 50',
      );

      // Newest event should be event_sequence_60 (head of the list)
      expect(events.first.id, equals('event_sequence_60'));

      // Oldest retained event should be event_sequence_11 (50 items retained: 11..60)
      expect(events.last.id, equals('event_sequence_11'));

      // Events 1 through 10 must have been pruned FIFO
      final allIds = events.map((e) => e.id).toSet();
      for (int i = 1; i <= 10; i++) {
        expect(allIds.contains('event_sequence_$i'), isFalse);
      }
    });
  });

  group('Phase 10 — Task 7: Task Outcome Independence & Decoupling', () {
    test('a) Active overrides and emergency access suspend enforcement to EnforcementStatus.overridden without completing or altering schedule occurrence status', () async {
      // 1. Seed a scheduled application task into SQLite
      const taskId = 'task_independent_study';
      const templateId = 'template_study_1';
      const occurrenceId = 'occ_study_oct20';

      await database
          .into(database.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: taskId,
              title: 'Linear Algebra Study',
              taskType: const Value('application'),
              restrictedApps: const Value('["com.instagram.android"]'),
              permittedApps: const Value('[]'),
              createdAt: currentTime,
              updatedAt: currentTime,
            ),
          );

      await database
          .into(database.localScheduleTemplates)
          .insert(
            LocalScheduleTemplatesCompanion.insert(
              id: templateId,
              taskId: const Value(taskId),
              startTime: '09:00',
              endTime: '11:00',
              recurrenceRules: jsonEncode([currentTime.weekday]),
              timezonePolicy: 'floating',
            ),
          );

      await database
          .into(database.localScheduleOccurrences)
          .insert(
            LocalScheduleOccurrencesCompanion.insert(
              id: occurrenceId,
              templateId: templateId,
              scheduledDate: DateTime.utc(
                currentTime.year,
                currentTime.month,
                currentTime.day,
              ),
              actualStartTime: Value(
                currentTime.subtract(const Duration(hours: 1)),
              ),
              actualEndTime: Value(currentTime.add(const Duration(hours: 1))),
              status: const Value('scheduled'),
            ),
          );

      final container = createContainer();

      try {
        // 2. Initial enforcement evaluation: status is active, restricting instagram
        final initialResult = await container.read(
          enforcementControllerProvider.future,
        );

        expect(initialResult.status, equals(EnforcementStatus.active));
        expect(initialResult.restrictedApps, contains('com.instagram.android'));

        // Verify occurrence status in SQLite is still 'scheduled'
        var occurrenceRow = await (database.select(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(occurrenceId))).getSingle();
        expect(occurrenceRow.status, equals('scheduled'));

        // 3. User requests temporary override
        await container
            .read(overrideUiControllerProvider.notifier)
            .requestOverride(reason: 'Checking lecture slides');

        // Enforcement evaluates: status transitions to overridden and restrictions suspended
        final overriddenResult = await container.read(
          enforcementControllerProvider.future,
        );
        expect(overriddenResult.status, equals(EnforcementStatus.overridden));
        expect(overriddenResult.restrictedApps, isEmpty);

        // CRITICAL REQUIREMENT: Schedule occurrence MUST NOT be marked completed or failed
        occurrenceRow = await (database.select(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(occurrenceId))).getSingle();
        expect(
          occurrenceRow.status,
          equals('scheduled'),
          reason: 'Overrides must only suspend app blocking, never mutate task completion state',
        );

        // Verify NO completion record was created
        final completionRecords = await database
            .select(database.localCompletionRecords)
            .get();
        expect(completionRecords, isEmpty);

        // 4. Cancel active override early
        await container
            .read(overrideUiControllerProvider.notifier)
            .cancelActiveOverride();

        // Restrictions immediately re-engage
        final reEngagedResult = await container.read(
          enforcementControllerProvider.future,
        );
        expect(reEngagedResult.status, equals(EnforcementStatus.active));
        expect(
          reEngagedResult.restrictedApps,
          contains('com.instagram.android'),
        );

        // Occurrence status remains 'scheduled'
        occurrenceRow = await (database.select(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(occurrenceId))).getSingle();
        expect(occurrenceRow.status, equals('scheduled'));

        // 5. Activate emergency access
        await container
            .read(emergencyControllerProvider.notifier)
            .activateEmergencyAccess(reason: 'Family emergency');

        final emergencyResult = await container.read(
          enforcementControllerProvider.future,
        );
        expect(emergencyResult.status, equals(EnforcementStatus.overridden));
        expect(emergencyResult.restrictedApps, isEmpty);

        // Occurrence status still remains 'scheduled'
        occurrenceRow = await (database.select(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(occurrenceId))).getSingle();
        expect(occurrenceRow.status, equals('scheduled'));

        // 6. Independent completion: Task outcome is verified only when explicitly executed
        // (Simulating explicit task execution or step-target completion)
        await (database.update(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(occurrenceId))).write(
          const LocalScheduleOccurrencesCompanion(status: Value('completed')),
        );

        await database
            .into(database.localCompletionRecords)
            .insert(
              LocalCompletionRecordsCompanion.insert(
                id: 'completion_record_1',
                occurrenceId: occurrenceId,
                status: 'completed',
                isVerifiedBySystem: const Value(true),
                recordedAt: currentTime,
              ),
            );

        occurrenceRow = await (database.select(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(occurrenceId))).getSingle();
        expect(occurrenceRow.status, equals('completed'));

        final finalCompletionRecords = await database
            .select(database.localCompletionRecords)
            .get();
        expect(finalCompletionRecords.length, equals(1));
        expect(finalCompletionRecords.first.status, equals('completed'));
      } finally {
        container.dispose();
      }
    });
  });
}
