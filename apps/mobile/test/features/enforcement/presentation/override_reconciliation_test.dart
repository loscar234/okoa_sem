import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_audit_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_audit_event.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/entities/override_session_entity.dart';
import 'package:mobile/features/enforcement/domain/repositories/override_repository.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockTimeService extends Mock implements TimeService {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockOverrideRepository extends Mock implements OverrideRepository {}

class FakeEnforcementAuditService implements EnforcementAuditService {
  @override
  Future<void> recordEvent(EnforcementAuditEvent event) async {}

  @override
  Future<List<EnforcementAuditEvent>> getRecentEvents() async => [];

  @override
  Future<void> clearLogs() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Phase 10 — Task 4: Override Expiration & Enforcement Reconciliation Tests',
    () {
      late MockScheduleRepository mockScheduleRepo;
      late MockTaskRepository mockTaskRepo;
      late MockTimeService mockTimeService;
      late MockEnforcementPlatformService mockPlatformService;
      late MockOverrideRepository mockOverrideRepo;
      late FakeEnforcementAuditService fakeAuditService;
      late ProviderContainer container;

      final fixedNow = DateTime.utc(2026, 10, 20, 14, 0);

      final testTask1 = TaskEntity(
        id: 'task_app_1',
        title: 'Distraction-free Coding',
        description: 'Deep work block',
        taskType: TaskType.application,
        restrictedApps: ['com.instagram.android', 'com.tiktok.android'],
        permittedApps: [],
        createdAt: fixedNow.subtract(const Duration(days: 1)),
        updatedAt: fixedNow.subtract(const Duration(days: 1)),
      );

      final testTask2 = TaskEntity(
        id: 'task_app_2',
        title: 'Second Study Block',
        description: 'Algorithms study',
        taskType: TaskType.application,
        restrictedApps: ['com.twitter.android'],
        permittedApps: [],
        createdAt: fixedNow.subtract(const Duration(days: 1)),
        updatedAt: fixedNow.subtract(const Duration(days: 1)),
      );

      const testTemplate1 = ScheduleTemplateEntity(
        id: 'tpl_1',
        taskId: 'task_app_1',
        startTime: '14:00',
        endTime: '15:00',
        recurrenceRules: [DateTime.tuesday],
        timezonePolicy: 'Africa/Nairobi',
      );

      const testTemplate2 = ScheduleTemplateEntity(
        id: 'tpl_2',
        taskId: 'task_app_2',
        startTime: '15:00',
        endTime: '16:00',
        recurrenceRules: [DateTime.tuesday],
        timezonePolicy: 'Africa/Nairobi',
      );

      final testOccurrence1 = ScheduleOccurrenceEntity(
        id: 'occ_1',
        templateId: 'tpl_1',
        scheduledDate: fixedNow,
        actualStartTime: fixedNow,
        actualEndTime: fixedNow.add(const Duration(hours: 1)),
        status: 'pending',
      );

      final testOccurrence2 = ScheduleOccurrenceEntity(
        id: 'occ_2',
        templateId: 'tpl_2',
        scheduledDate: fixedNow.add(const Duration(hours: 1)),
        actualStartTime: fixedNow.add(const Duration(hours: 1)),
        actualEndTime: fixedNow.add(const Duration(hours: 2)),
        status: 'pending',
      );

      setUp(() {
        mockScheduleRepo = MockScheduleRepository();
        mockTaskRepo = MockTaskRepository();
        mockTimeService = MockTimeService();
        mockPlatformService = MockEnforcementPlatformService();
        mockOverrideRepo = MockOverrideRepository();

        when(() => mockTimeService.now()).thenReturn(fixedNow);
        when(() => mockTimeService.currentTimeZone())
            .thenReturn('Africa/Nairobi');

        when(() => mockPlatformService.updateRestrictedPackages(any()))
            .thenAnswer((_) async {});
        when(() => mockPlatformService.setEnforcementActive(any()))
            .thenAnswer((_) async => true);

        when(() => mockScheduleRepo.getTemplateById('tpl_1'))
            .thenAnswer((_) async => testTemplate1);
        when(() => mockScheduleRepo.getTemplateById('tpl_2'))
            .thenAnswer((_) async => testTemplate2);
        when(() => mockTaskRepo.getTaskById('task_app_1'))
            .thenAnswer((_) async => testTask1);
        when(() => mockTaskRepo.getTaskById('task_app_2'))
            .thenAnswer((_) async => testTask2);

        when(() => mockOverrideRepo.expireOverride(any()))
            .thenAnswer((_) async {});
        when(() => mockOverrideRepo.expireActiveOverrides(any()))
            .thenAnswer((_) async {});
        when(() => mockOverrideRepo.cancelOverride(any()))
            .thenAnswer((_) async {});

        fakeAuditService = FakeEnforcementAuditService();
      });

      tearDown(() {
        container.dispose();
      });

      ProviderContainer createContainer() {
        return ProviderContainer(
          overrides: [
            timeServiceProvider.overrideWithValue(mockTimeService),
            scheduleRepositoryProvider.overrideWithValue(mockScheduleRepo),
            taskRepositoryProvider.overrideWithValue(mockTaskRepo),
            enforcementPlatformServiceProvider.overrideWithValue(
              mockPlatformService,
            ),
            overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
            enforcementAuditServiceProvider.overrideWithValue(fakeAuditService),
          ],
        );
      }

      test('a) An active unexpired override successfully suspends app restrictions (EnforcementStatus.overridden)', () async {
        when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
            .thenAnswer((_) async => [testOccurrence1]);

        final activeOverride = OverrideSessionEntity(
          id: 'ov_active',
          createdAt: fixedNow.subtract(const Duration(minutes: 5)),
          expiresAt: fixedNow.add(const Duration(minutes: 25)),
          occurrenceId: 'occ_1',
          reason: 'Temporary study break',
        );

        when(
          () => mockOverrideRepo.getActiveOverride(
            currentTime: any(named: 'currentTime'),
          ),
        ).thenAnswer((_) async => activeOverride);

        container = createContainer();

        final result = await container.read(
          enforcementControllerProvider.future,
        );
        final controller = container.read(
          enforcementControllerProvider.notifier,
        );

        expect(result.status, equals(EnforcementStatus.overridden));
        expect(result.restrictedApps, isEmpty);
        expect(result.permittedApps, isEmpty);
        expect(controller.currentActiveOverride?.id, equals('ov_active'));
        expect(controller.currentActiveOccurrence?.id, equals('occ_1'));

        // Verify native layer received empty restrictions and enforcement disabled
        verify(() => mockPlatformService.updateRestrictedPackages([]))
            .called(1);
        verify(() => mockPlatformService.setEnforcementActive(false)).called(1);
        verifyNever(() => mockOverrideRepo.expireOverride(any()));
      });

      test('b) An expired override is automatically reconciled, restoring app restrictions if schedule is active', () async {
        when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
            .thenAnswer((_) async => [testOccurrence1]);

        // Override expired 1 minute ago
        final expiredOverride = OverrideSessionEntity(
          id: 'ov_expired',
          createdAt: fixedNow.subtract(const Duration(minutes: 31)),
          expiresAt: fixedNow.subtract(const Duration(minutes: 1)),
          occurrenceId: 'occ_1',
          reason: 'Past break',
        );

        when(
          () => mockOverrideRepo.getActiveOverride(
            currentTime: any(named: 'currentTime'),
          ),
        ).thenAnswer((_) async => expiredOverride);

        container = createContainer();

        final result = await container.read(
          enforcementControllerProvider.future,
        );
        final controller = container.read(
          enforcementControllerProvider.notifier,
        );

        // Verify override was expired in repository
        verify(() => mockOverrideRepo.expireOverride('ov_expired')).called(1);

        // Normal restrictions re-engaged
        expect(result.status, equals(EnforcementStatus.active));
        expect(
          result.restrictedApps,
          containsAll(['com.instagram.android', 'com.tiktok.android']),
        );
        expect(controller.currentActiveOverride, isNull);

        // Verify native layer receives active restrictions
        verify(
          () => mockPlatformService.updateRestrictedPackages(
            any(
              that: containsAll([
                'com.instagram.android',
                'com.tiktok.android',
              ]),
            ),
          ),
        ).called(1);
        verify(() => mockPlatformService.setEnforcementActive(true)).called(1);
      });

      test('c1) An override cannot bleed into non-scheduled times when occurrence has ended', () async {
        // No active occurrences at current time
        when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
            .thenAnswer((_) async => []);

        final lingeringOverride = OverrideSessionEntity(
          id: 'ov_lingering',
          createdAt: fixedNow.subtract(const Duration(minutes: 10)),
          expiresAt: fixedNow.add(const Duration(minutes: 20)),
          occurrenceId: 'occ_1', // occ_1 has ended
          reason: 'Break during ended task',
        );

        when(
          () => mockOverrideRepo.getActiveOverride(
            currentTime: any(named: 'currentTime'),
          ),
        ).thenAnswer((_) async => lingeringOverride);

        container = createContainer();

        final result = await container.read(
          enforcementControllerProvider.future,
        );
        final controller = container.read(
          enforcementControllerProvider.notifier,
        );

        // Verify override is expired early because schedule ended
        verify(() => mockOverrideRepo.expireOverride('ov_lingering')).called(1);

        expect(result.status, equals(EnforcementStatus.idle));
        expect(result.restrictedApps, isEmpty);
        expect(controller.currentActiveOverride, isNull);
        expect(controller.currentActiveOccurrence, isNull);

        verify(() => mockPlatformService.updateRestrictedPackages([]))
            .called(1);
        verify(() => mockPlatformService.setEnforcementActive(false)).called(1);
      });

      test('c2) An override tied to occurrence A cannot bleed into a newly active occurrence B', () async {
        // occ_2 is active now, but override was for occ_1
        final activeOcc2 = testOccurrence2.copyWith(
          scheduledDate: fixedNow,
          actualStartTime: fixedNow,
          actualEndTime: fixedNow.add(const Duration(hours: 1)),
        );
        when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
            .thenAnswer((_) async => [activeOcc2]);

        final overrideForOcc1 = OverrideSessionEntity(
          id: 'ov_for_occ1',
          createdAt: fixedNow.subtract(const Duration(minutes: 10)),
          expiresAt: fixedNow.add(const Duration(minutes: 20)),
          occurrenceId: 'occ_1',
          reason: 'Override for previous block',
        );

        when(
          () => mockOverrideRepo.getActiveOverride(
            currentTime: any(named: 'currentTime'),
          ),
        ).thenAnswer((_) async => overrideForOcc1);

        container = createContainer();

        final result = await container.read(
          enforcementControllerProvider.future,
        );
        final controller = container.read(
          enforcementControllerProvider.notifier,
        );

        // Verify override for occ_1 was expired early
        verify(() => mockOverrideRepo.expireOverride('ov_for_occ1')).called(1);

        // occ_2 restrictions are strictly enforced!
        expect(result.status, equals(EnforcementStatus.active));
        expect(result.restrictedApps, contains('com.twitter.android'));
        expect(result.restrictedApps, isNot(contains('com.instagram.android')));
        expect(controller.currentActiveOverride, isNull);
        expect(controller.currentActiveOccurrence?.id, equals('occ_2'));
      });

      test('d) Idempotency: Repeated re-evaluations produce consistent, safe enforcement outcomes', () async {
        when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
            .thenAnswer((_) async => [testOccurrence1]);

        final activeOverride = OverrideSessionEntity(
          id: 'ov_idempotent',
          createdAt: fixedNow.subtract(const Duration(minutes: 10)),
          expiresAt: fixedNow.add(const Duration(minutes: 20)),
          occurrenceId: 'occ_1',
          reason: 'Idempotency test',
        );

        when(
          () => mockOverrideRepo.getActiveOverride(
            currentTime: any(named: 'currentTime'),
          ),
        ).thenAnswer((_) async => activeOverride);

        container = createContainer();

        // First evaluation
        final result1 = await container.read(
          enforcementControllerProvider.future,
        );
        expect(result1.status, equals(EnforcementStatus.overridden));

        // Second evaluation via refreshEnforcement
        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();
        final result2 = await container.read(
          enforcementControllerProvider.future,
        );

        expect(result2.status, equals(EnforcementStatus.overridden));
        expect(result1, equals(result2));

        // Third evaluation via refreshEnforcement
        await container
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();
        final result3 = await container.read(
          enforcementControllerProvider.future,
        );

        expect(result3.status, equals(EnforcementStatus.overridden));
        expect(result1, equals(result3));
      });

      test('e) Lifecycle recovery: app resume triggers reconciliation when override expires in background', () async {
        when(() => mockScheduleRepo.getActiveOccurrencesAt(any()))
            .thenAnswer((_) async => [testOccurrence1]);

        final override = OverrideSessionEntity(
          id: 'ov_bg',
          createdAt: fixedNow.subtract(const Duration(minutes: 20)),
          expiresAt: fixedNow.add(const Duration(minutes: 10)),
          occurrenceId: 'occ_1',
          reason: 'Background test',
        );

        // Initially active
        when(
          () => mockOverrideRepo.getActiveOverride(
            currentTime: any(named: 'currentTime'),
          ),
        ).thenAnswer((_) async => override);

        container = createContainer();

        final initialResult = await container.read(
          enforcementControllerProvider.future,
        );
        expect(initialResult.status, equals(EnforcementStatus.overridden));

        // Simulate 15 minutes passing while app was backgrounded (now past expiresAt)
        final resumedTime = fixedNow.add(const Duration(minutes: 15));
        when(() => mockTimeService.now()).thenReturn(resumedTime);

        // Simulate app resuming
        container
            .read(enforcementControllerProvider.notifier)
            .didChangeAppLifecycleState(AppLifecycleState.resumed);

        // Await async state update
        await pumpEventQueue();
        final resumedResult = await container.read(
          enforcementControllerProvider.future,
        );

        // Verify expired and restrictions re-engaged
        verify(() => mockOverrideRepo.expireOverride('ov_bg')).called(1);
        expect(resumedResult.status, equals(EnforcementStatus.active));
        expect(resumedResult.restrictedApps, isNotEmpty);
      });

      test('f) Emergency override with null occurrenceId suspends restrictions across active tasks', () async {
        when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
            .thenAnswer((_) async => [testOccurrence1]);

        final emergencyOverride = OverrideSessionEntity(
          id: 'emergency_session_1',
          createdAt: fixedNow.subtract(const Duration(minutes: 2)),
          expiresAt: fixedNow.add(const Duration(minutes: 28)),
          occurrenceId: null, // Global / emergency access
          isEmergency: true,
          reason: 'Family urgent call',
        );

        when(
          () => mockOverrideRepo.getActiveOverride(
            currentTime: any(named: 'currentTime'),
          ),
        ).thenAnswer((_) async => emergencyOverride);

        container = createContainer();

        final result = await container.read(
          enforcementControllerProvider.future,
        );
        final controller = container.read(
          enforcementControllerProvider.notifier,
        );

        expect(result.status, equals(EnforcementStatus.overridden));
        expect(result.restrictedApps, isEmpty);
        expect(controller.currentActiveOverride?.isEmergency, isTrue);

        verify(() => mockPlatformService.updateRestrictedPackages([]))
            .called(1);
        verify(() => mockPlatformService.setEnforcementActive(false)).called(1);
      });
    },
  );
}
