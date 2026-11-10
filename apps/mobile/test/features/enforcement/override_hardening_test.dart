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
import 'package:mobile/features/enforcement/domain/entities/enforcement_health.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/services/override_policy_engine.dart';
import 'package:mobile/features/enforcement/presentation/controllers/emergency_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late PreferencesRepository preferencesRepository;
  late EnforcementAuditService auditService;
  late LocalOverrideRepositoryImpl overrideRepository;
  late MockEnforcementPlatformService mockPlatformService;
  late MockPlatformCapabilityService mockCapabilityService;
  late MockScheduleRepository mockScheduleRepository;
  late MockTaskRepository mockTaskRepository;
  late MockTimeService mockTimeService;

  DateTime currentTime = DateTime.utc(2026, 10, 20, 10, 0);
  final dayKey = OverridePolicyEngine.formatCalendarDayKey(currentTime);

  final testTask1 = TaskEntity(
    id: 'task_app_1',
    title: 'Focus Coding',
    description: 'Work block',
    taskType: TaskType.application,
    restrictedApps: ['com.instagram.android', 'com.tiktok.android'],
    permittedApps: [],
    createdAt: currentTime.subtract(const Duration(days: 1)),
    updatedAt: currentTime.subtract(const Duration(days: 1)),
  );

  final testTask2 = TaskEntity(
    id: 'task_app_2',
    title: 'Reading',
    description: 'Literature study',
    taskType: TaskType.application,
    restrictedApps: ['com.twitter.android'],
    permittedApps: [],
    createdAt: currentTime.subtract(const Duration(days: 1)),
    updatedAt: currentTime.subtract(const Duration(days: 1)),
  );

  const testTemplate1 = ScheduleTemplateEntity(
    id: 'tpl_1',
    taskId: 'task_app_1',
    startTime: '10:00',
    endTime: '11:00',
    recurrenceRules: [DateTime.tuesday],
    timezonePolicy: 'Africa/Nairobi',
  );

  const testTemplate2 = ScheduleTemplateEntity(
    id: 'tpl_2',
    taskId: 'task_app_2',
    startTime: '11:00',
    endTime: '12:00',
    recurrenceRules: [DateTime.tuesday],
    timezonePolicy: 'Africa/Nairobi',
  );

  final testOccurrence1 = ScheduleOccurrenceEntity(
    id: 'occ_1',
    templateId: 'tpl_1',
    scheduledDate: currentTime,
    actualStartTime: currentTime,
    actualEndTime: currentTime.add(const Duration(hours: 1)),
    status: 'pending',
  );

  final testOccurrence2 = ScheduleOccurrenceEntity(
    id: 'occ_2',
    templateId: 'tpl_2',
    scheduledDate: currentTime.add(const Duration(hours: 1)),
    actualStartTime: currentTime.add(const Duration(hours: 1)),
    actualEndTime: currentTime.add(const Duration(hours: 2)),
    status: 'pending',
  );

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    preferencesRepository = PreferencesRepositoryImpl(database);
    auditService = LocalEnforcementAuditServiceImpl(preferencesRepository);
    overrideRepository = LocalOverrideRepositoryImpl(database);

    mockPlatformService = MockEnforcementPlatformService();
    mockCapabilityService = MockPlatformCapabilityService();
    mockScheduleRepository = MockScheduleRepository();
    mockTaskRepository = MockTaskRepository();
    mockTimeService = MockTimeService();

    currentTime = DateTime.utc(2026, 10, 20, 10, 0);

    when(() => mockTimeService.now()).thenReturn(currentTime);
    when(() => mockTimeService.currentTimeZone()).thenReturn('Africa/Nairobi');

    when(() => mockPlatformService.updateRestrictedPackages(any()))
        .thenAnswer((_) async {});
    when(() => mockPlatformService.setEnforcementActive(any()))
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isAccessibilityServiceEnabled())
        .thenAnswer((_) async => true);
    when(() => mockPlatformService.isAccessibilityServiceActive())
        .thenAnswer((_) async => true);

    when(() => mockCapabilityService.checkCapabilityAvailability(any()))
        .thenAnswer((_) async => CapabilityStatus.supported);

    when(() => mockScheduleRepository.getActiveOccurrencesAt(any()))
        .thenAnswer((_) async => [testOccurrence1]);
    when(() => mockScheduleRepository.getTemplateById('tpl_1'))
        .thenAnswer((_) async => testTemplate1);
    when(() => mockScheduleRepository.getTemplateById('tpl_2'))
        .thenAnswer((_) async => testTemplate2);
    when(() => mockTaskRepository.getTaskById('task_app_1'))
        .thenAnswer((_) async => testTask1);
    when(() => mockTaskRepository.getTaskById('task_app_2'))
        .thenAnswer((_) async => testTask2);
  });

  tearDown(() async {
    await database.close();
  });

  ProviderContainer createContainer({EnforcementHealth? healthOverride}) {
    return ProviderContainer(
      overrides: [
        overrideRepositoryProvider.overrideWithValue(overrideRepository),
        preferencesRepositoryProvider.overrideWithValue(preferencesRepository),
        enforcementAuditServiceProvider.overrideWithValue(auditService),
        enforcementPlatformServiceProvider.overrideWithValue(
          mockPlatformService,
        ),
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
        timeServiceProvider.overrideWithValue(mockTimeService),
        if (healthOverride != null)
          enforcementHealthControllerProvider.overrideWith(
            () => _FakeEnforcementHealthController(healthOverride),
          ),
      ],
    );
  }

  group('Phase 10 — Task 8: Recovery & Edge-Case Handling Hardening Tests', () {
    group('1. Concurrent & Simultaneous Override Requests', () {
      test('a) Two simultaneous createOverride requests allow exactly 1 and reject the other with ValidationFailure', () async {
        final results = await Future.wait<dynamic>([
          overrideRepository
              .createOverride(
                localDayKey: dayKey,
                reason: 'Concurrent request 1',
                currentTime: currentTime,
              )
              .then<dynamic>((res) => res)
              .catchError((Object err) => err),
          overrideRepository
              .createOverride(
                localDayKey: dayKey,
                reason: 'Concurrent request 2',
                currentTime: currentTime,
              )
              .then<dynamic>((res) => res)
              .catchError((Object err) => err),
        ]);

        final successful = results
            .whereType<dynamic>()
            .where((r) => r is! Exception)
            .toList();
        final failures = results.whereType<ValidationFailure>().toList();

        expect(successful.length, equals(1));
        expect(failures.length, equals(1));
        expect(
          failures.first.message,
          contains('An active override session is already in progress'),
        );

        // Exactly 1 active row exists in SQLite
        final active = await overrideRepository.getActiveOverride(
          currentTime: currentTime,
        );
        expect(active, isNotNull);

        final dayRecords = await overrideRepository.getOverridesForDay(dayKey);
        expect(dayRecords.length, equals(1));
      });

      test('b) When 1 override is used and expired, two simultaneous requests for the last slot allow exactly 1 and reject the other', () async {
        // First override used 2 hours ago and expired
        final earlierTime = currentTime.subtract(const Duration(hours: 2));
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'First override (expired)',
          currentTime: earlierTime,
        );

        // Verify active is null (expired)
        expect(
          await overrideRepository.getActiveOverride(currentTime: currentTime),
          isNull,
        );

        // Two simultaneous requests attempt to claim the 2nd slot
        final results = await Future.wait<dynamic>([
          overrideRepository
              .createOverride(
                localDayKey: dayKey,
                reason: 'Slot 2 Racer A',
                currentTime: currentTime,
              )
              .then<dynamic>((res) => res)
              .catchError((Object err) => err),
          overrideRepository
              .createOverride(
                localDayKey: dayKey,
                reason: 'Slot 2 Racer B',
                currentTime: currentTime,
              )
              .then<dynamic>((res) => res)
              .catchError((Object err) => err),
        ]);

        final successes = results.where((r) => r is! Exception).toList();
        final failures = results.whereType<ValidationFailure>().toList();

        expect(successes.length, equals(1));
        expect(failures.length, equals(1));

        // Exactly 2 ordinary records exist in SQLite for today (cap strictly preserved)
        final dayRecords = await overrideRepository.getOverridesForDay(dayKey);
        expect(dayRecords.length, equals(2));
      });

      test('c) When daily quota is exhausted (2 used), concurrent requests are both rejected with ValidationFailure', () async {
        // Use slot 1
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Slot 1',
          currentTime: currentTime.subtract(const Duration(hours: 3)),
        );
        // Use slot 2
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Slot 2',
          currentTime: currentTime.subtract(const Duration(hours: 2)),
        );

        // Expire them
        await overrideRepository.expireActiveOverrides(currentTime);

        // Concurrent attempts to create 3rd override
        final results = await Future.wait<dynamic>([
          overrideRepository
              .createOverride(
                localDayKey: dayKey,
                reason: 'Slot 3 Attempt 1',
                currentTime: currentTime,
              )
              .then<dynamic>((res) => res)
              .catchError((Object err) => err),
          overrideRepository
              .createOverride(
                localDayKey: dayKey,
                reason: 'Slot 3 Attempt 2',
                currentTime: currentTime,
              )
              .then<dynamic>((res) => res)
              .catchError((Object err) => err),
        ]);

        final failures = results.whereType<ValidationFailure>().toList();
        expect(failures.length, equals(2));
        for (final f in failures) {
          expect(f.message, contains('Daily override allowance exhausted'));
        }
      });
    });

    group('2. Stale Record Self-Healing & Idempotent Cleanup', () {
      test('a) Stale active record in SQLite with expiresAt in past is automatically marked expired when getActiveOverride is called', () async {
        // Directly insert an un-expired 'active' record into SQLite whose expiresAt has actually passed
        final staleCreated = currentTime.subtract(const Duration(minutes: 40));
        final staleExpires = currentTime.subtract(const Duration(minutes: 10));

        await database
            .into(database.localOverrideRecords)
            .insert(
              LocalOverrideRecordsCompanion.insert(
                id: 'stale_record_1',
                createdAt: staleCreated,
                expiresAt: staleExpires,
                localDayKey: dayKey,
                status: const Value('active'),
                isEmergency: const Value(false),
                reason: const Value('Stale active session'),
              ),
            );

        // Verify it was inserted as 'active'
        final rawBefore = await (database.select(
          database.localOverrideRecords,
        )..where((t) => t.id.equals('stale_record_1'))).getSingle();
        expect(rawBefore.status, equals('active'));

        // Calling getActiveOverride triggers self-healing
        final active = await overrideRepository.getActiveOverride(
          currentTime: currentTime,
        );
        expect(active, isNull);

        // In SQLite, the status has self-healed to 'expired'
        final rawAfter = await (database.select(
          database.localOverrideRecords,
        )..where((t) => t.id.equals('stale_record_1'))).getSingle();
        expect(rawAfter.status, equals('expired'));
      });

      test('b) Stale active record in SQLite with expiresAt in past is automatically marked expired when getOverridesForDay is called', () async {
        final staleCreated = currentTime.subtract(const Duration(minutes: 50));
        final staleExpires = currentTime.subtract(const Duration(minutes: 20));

        await database
            .into(database.localOverrideRecords)
            .insert(
              LocalOverrideRecordsCompanion.insert(
                id: 'stale_record_2',
                createdAt: staleCreated,
                expiresAt: staleExpires,
                localDayKey: dayKey,
                status: const Value('active'),
                isEmergency: const Value(false),
                reason: const Value('Stale record 2'),
              ),
            );

        // Calling getOverridesForDay triggers self-healing
        final dayRecords = await overrideRepository.getOverridesForDay(
          dayKey,
          currentTime: currentTime,
        );
        expect(dayRecords.length, equals(1));
        expect(dayRecords.first.id, equals('stale_record_2'));

        // In SQLite, the status has self-healed to 'expired'
        final raw = await (database.select(
          database.localOverrideRecords,
        )..where((t) => t.id.equals('stale_record_2'))).getSingle();
        expect(raw.status, equals('expired'));
      });

      test('c) Multiple stale active records across days are idempotently cleaned up on any query', () async {
        const pastDayKey = '2026-10-18';
        final pastCreated = currentTime.subtract(const Duration(days: 2));

        // Insert stale record from 2 days ago
        await database
            .into(database.localOverrideRecords)
            .insert(
              LocalOverrideRecordsCompanion.insert(
                id: 'stale_past_day',
                createdAt: pastCreated,
                expiresAt: pastCreated.add(const Duration(minutes: 30)),
                localDayKey: pastDayKey,
                status: const Value('active'),
                isEmergency: const Value(false),
                reason: const Value('Forgotten record from 2 days ago'),
              ),
            );

        // Insert stale record from today
        await database
            .into(database.localOverrideRecords)
            .insert(
              LocalOverrideRecordsCompanion.insert(
                id: 'stale_today',
                createdAt: currentTime.subtract(const Duration(hours: 1)),
                expiresAt: currentTime.subtract(const Duration(minutes: 30)),
                localDayKey: dayKey,
                status: const Value('active'),
                isEmergency: const Value(false),
                reason: const Value('Forgotten record from 1 hour ago'),
              ),
            );

        // Calling expireActiveOverrides cleans up all stale active records
        await overrideRepository.expireActiveOverrides(currentTime);

        final allRecords = await database
            .select(database.localOverrideRecords)
            .get();
        expect(allRecords.length, equals(2));
        expect(allRecords.every((r) => r.status == 'expired'), isTrue);
      });
    });

    group('3. Emergency Access Precedence & Degraded Health States', () {
      test('a) Emergency access supersedes an existing active ordinary override by expiring the ordinary session and establishing emergency access', () async {
        // Create an ordinary override that has 20 minutes remaining
        final ordinarySession = await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Ordinary study override',
          currentTime: currentTime,
        );
        expect(ordinarySession.isEmergency, isFalse);

        // Emergency break-glass is invoked while ordinary override is active
        final emergencySession = await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Emergency Call',
          isEmergency: true,
          currentTime: currentTime,
        );

        expect(emergencySession.isEmergency, isTrue);
        expect(emergencySession.reason, equals('Emergency Call'));

        // Verify the ordinary override was updated to 'expired'
        final ordinaryRaw = await (database.select(
          database.localOverrideRecords,
        )..where((t) => t.id.equals(ordinarySession.id))).getSingle();
        expect(ordinaryRaw.status, equals('expired'));

        // Current active override is now the emergency session
        final currentActive = await overrideRepository.getActiveOverride(
          currentTime: currentTime,
        );
        expect(currentActive?.id, equals(emergencySession.id));
        expect(currentActive?.isEmergency, isTrue);
      });

      test('b) Duplicate emergency access requests while an emergency session is active are rejected with ValidationFailure', () async {
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'First Emergency',
          isEmergency: true,
          currentTime: currentTime,
        );

        // Second emergency request while first is active must fail
        expect(
          () => overrideRepository.createOverride(
            localDayKey: dayKey,
            reason: 'Second Emergency',
            isEmergency: true,
            currentTime: currentTime,
          ),
          throwsA(isA<ValidationFailure>()),
        );
      });

      test('c) Emergency access activated during degraded service health (disabled/disconnected) records audit event with serviceOperational: false and forces suspension', () async {
        final container = createContainer(
          healthOverride: EnforcementHealth.disabled,
        );

        // Activate emergency access via EmergencyController
        final session = await container
            .read(emergencyControllerProvider.notifier)
            .activateEmergencyAccess(reason: 'Critical medical transport');

        expect(session.isEmergency, isTrue);

        // Audit log recorded with serviceOperational: false
        final events = await auditService.getRecentEvents();
        final emergencyEvent = events.firstWhere(
          (e) => e.eventCategory == 'emergency_activated',
        );
        expect(emergencyEvent.serviceOperational, isFalse);

        // Native platform was instructed to clear restrictions and suspend
        verify(() => mockPlatformService.updateRestrictedPackages([]))
            .called(1);
        verify(() => mockPlatformService.setEnforcementActive(false)).called(1);

        container.dispose();
      });
    });

    group('4. Schedule Expiration Mid-Override & Occurrence Transition', () {
      test('a) When schedule occurrence ends mid-override, override is expired early so it does not bleed into non-scheduled times', () async {
        // Occurrence is active from 10:00 to 11:00
        final override = await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Break for occ_1',
          occurrenceId: 'occ_1',
          currentTime: currentTime,
        );

        final container = createContainer();

        // 10:00 - initial check: overridden
        final initialResult = await container.read(
          enforcementControllerProvider.future,
        );
        expect(initialResult.status, equals(EnforcementStatus.overridden));

        // Advance time to 10:15 (occurrence ended early, activeOccurrences is empty, while override expiresAt is 10:30)
        final afterEndTime = currentTime.add(const Duration(minutes: 15));
        when(() => mockTimeService.now()).thenReturn(afterEndTime);
        when(() => mockScheduleRepository.getActiveOccurrencesAt(afterEndTime))
            .thenAnswer((_) async => []);

        // Refresh enforcement
        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();

        final afterResult = await container.read(
          enforcementControllerProvider.future,
        );

        // Policy is now idle (no restrictions)
        expect(afterResult.status, equals(EnforcementStatus.idle));

        // Override was expired in SQLite
        final raw = await (database.select(
          database.localOverrideRecords,
        )..where((t) => t.id.equals(override.id))).getSingle();
        expect(raw.status, equals('expired'));

        // Audit event recorded overrideExpired
        final events = await auditService.getRecentEvents();
        expect(
          events.any((e) => e.eventCategory == 'override_expired'),
          isTrue,
        );

        container.dispose();
      });

      test('b) When occurrence A ends and occurrence B starts, override tied to A expires and restrictions for B are actively enforced', () async {
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Break for occ_1',
          occurrenceId: 'occ_1',
          currentTime: currentTime,
        );

        final container = createContainer();

        final initial = await container.read(
          enforcementControllerProvider.future,
        );
        expect(initial.status, equals(EnforcementStatus.overridden));

        // Advance time to 10:15: occurrence 1 ended, occurrence 2 is now active
        final occ2Time = currentTime.add(const Duration(minutes: 15));
        final activeOcc2 = testOccurrence2.copyWith(
          scheduledDate: occ2Time,
          actualStartTime: occ2Time,
          actualEndTime: occ2Time.add(const Duration(hours: 1)),
        );
        when(() => mockTimeService.now()).thenReturn(occ2Time);
        when(() => mockScheduleRepository.getActiveOccurrencesAt(occ2Time))
            .thenAnswer((_) async => [activeOcc2]);

        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();

        final occ2Result = await container.read(
          enforcementControllerProvider.future,
        );

        // Enforcement is ACTIVE for occurrence 2 (com.twitter.android restricted)!
        expect(occ2Result.status, equals(EnforcementStatus.active));
        expect(occ2Result.restrictedApps, contains('com.twitter.android'));
        expect(
          occ2Result.restrictedApps,
          isNot(contains('com.instagram.android')),
        );

        container.dispose();
      });

      test('c) Emergency access does NOT expire when an occurrence ends; it stays active across schedule boundaries', () async {
        // Emergency override created
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Emergency Break Glass',
          isEmergency: true,
          occurrenceId: 'occ_1',
          currentTime: currentTime,
        );

        final container = createContainer();

        final initial = await container.read(
          enforcementControllerProvider.future,
        );
        expect(initial.status, equals(EnforcementStatus.overridden));

        // Advance time to 10:15 (occ_1 has ended, no active occurrences, but emergency is valid until 10:30)
        final afterTime = currentTime.add(const Duration(minutes: 15));
        when(() => mockTimeService.now()).thenReturn(afterTime);
        when(() => mockScheduleRepository.getActiveOccurrencesAt(afterTime))
            .thenAnswer((_) async => []);

        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();

        final afterResult = await container.read(
          enforcementControllerProvider.future,
        );

        // Emergency override is STILL overridden (not expired early)!
        expect(afterResult.status, equals(EnforcementStatus.overridden));
        expect(afterResult.restrictedApps, isEmpty);

        final active = await overrideRepository.getActiveOverride(
          currentTime: afterTime,
        );
        expect(active, isNotNull);
        expect(active?.isEmergency, isTrue);

        container.dispose();
      });
    });

    group('5. App Kill & Restart Recovery (Cold Boot Lifecycle)', () {
      test('a) Active unexpired override in SQLite survives app reboot and immediately restores EnforcementStatus.overridden on cold launch', () async {
        // App session 1: Create active override
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Pre-reboot override',
          occurrenceId: 'occ_1',
          currentTime: currentTime,
        );

        // App session 2: Simulate complete app termination & fresh reboot
        // Brand new ProviderContainer pointing to the same persisted SQLite database
        final restartedContainer = createContainer();

        final coldBootResult = await restartedContainer.read(
          enforcementControllerProvider.future,
        );

        expect(coldBootResult.status, equals(EnforcementStatus.overridden));
        expect(coldBootResult.restrictedApps, isEmpty);

        // Native platform received empty restrictions and enforcement inactive
        verify(() => mockPlatformService.updateRestrictedPackages([]))
            .called(1);
        verify(() => mockPlatformService.setEnforcementActive(false)).called(1);

        restartedContainer.dispose();
      });

      test('b) Unexpired override on cold boot restores restrictions when time advances past expiration', () async {
        await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Override before reboot',
          occurrenceId: 'occ_1',
          duration: const Duration(minutes: 20),
          currentTime: currentTime,
        );

        // Cold boot 10 minutes into override (still 10 min left)
        final bootTime = currentTime.add(const Duration(minutes: 10));
        when(() => mockTimeService.now()).thenReturn(bootTime);

        final container = createContainer();

        final bootResult = await container.read(
          enforcementControllerProvider.future,
        );
        expect(bootResult.status, equals(EnforcementStatus.overridden));

        // Advance time past 20 minutes (now expired)
        final expiredTime = currentTime.add(const Duration(minutes: 25));
        when(() => mockTimeService.now()).thenReturn(expiredTime);

        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();

        final restoredResult = await container.read(
          enforcementControllerProvider.future,
        );

        // Active restrictions restored
        expect(restoredResult.status, equals(EnforcementStatus.active));
        expect(
          restoredResult.restrictedApps,
          contains('com.instagram.android'),
        );

        container.dispose();
      });
    });

    group('6. Clock Tampering & UTC Anomaly Defense', () {
      test('a) Rolling system clock backwards before session createdAt returns null for getActiveOverride (no indefinite override)', () async {
        final session = await overrideRepository.createOverride(
          localDayKey: dayKey,
          reason: 'Session with fixed createdAt',
          currentTime: currentTime,
        );
        expect(session.createdAt, equals(currentTime));

        // Normal query at 10:10 -> active
        final normalQuery = await overrideRepository.getActiveOverride(
          currentTime: currentTime.add(const Duration(minutes: 10)),
        );
        expect(normalQuery, isNotNull);

        // Manipulated query: system time set to 09:30 (before session was created)
        final manipulatedTime = currentTime.subtract(
          const Duration(minutes: 30),
        );
        final anomalyQuery = await overrideRepository.getActiveOverride(
          currentTime: manipulatedTime,
        );

        // Must return null — override cannot be claimed before its creation instant
        expect(anomalyQuery, isNull);
      });
    });
  });
}

class _FakeEnforcementHealthController extends AsyncNotifier<EnforcementHealth>
    implements EnforcementHealthController {
  final EnforcementHealth _health;

  _FakeEnforcementHealthController(this._health);

  @override
  Future<EnforcementHealth> build() async => _health;

  @override
  Future<void> checkHealth() async {
    state = AsyncValue.data(_health);
  }

  @override
  Future<void> requestAccessibilitySettings() async {}
}
