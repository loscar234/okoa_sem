import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/enforcement/domain/repositories/override_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockTimeService extends Mock implements TimeService {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockOverrideRepository extends Mock implements OverrideRepository {}

void main() {
  group('EnforcementController Unit Tests', () {
    late MockScheduleRepository mockScheduleRepo;
    late MockTaskRepository mockTaskRepo;
    late MockTimeService mockTimeService;
    late MockEnforcementPlatformService mockPlatformService;
    late MockOverrideRepository mockOverrideRepo;
    late ProviderContainer container;

    final fixedNow = DateTime(2026, 10, 19, 14, 30);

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
      when(
        () => mockOverrideRepo.getActiveOverride(
          currentTime: any(named: 'currentTime'),
        ),
      ).thenAnswer((_) async => null);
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
        ],
      );
    }

    test('1. Initial build with no active occurrences sets status to idle and pushes empty restriction snapshot', () async {
      when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
          .thenAnswer((_) async => []);

      container = createContainer();

      final result = await container.read(enforcementControllerProvider.future);

      expect(result.status, equals(EnforcementStatus.idle));
      expect(result.restrictedApps, isEmpty);
      expect(result.permittedApps, isEmpty);

      verify(() => mockPlatformService.updateRestrictedPackages([])).called(1);
      verify(() => mockPlatformService.setEnforcementActive(false)).called(1);
      expect(
        container
            .read(enforcementControllerProvider.notifier)
            .currentActiveTask,
        isNull,
      );
    });

    test('2. Initial build with active application occurrence evaluates to active and synchronizes restricted packages', () async {
      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ_1',
        templateId: 'tpl_1',
        scheduledDate: fixedNow,
        actualStartTime: fixedNow.subtract(const Duration(minutes: 15)),
        actualEndTime: fixedNow.add(const Duration(minutes: 45)),
        status: 'pending',
      );

      const template = ScheduleTemplateEntity(
        id: 'tpl_1',
        taskId: 'task_app_1',
        startTime: '14:15',
        endTime: '15:15',
        recurrenceRules: [1],
        timezonePolicy: 'Africa/Nairobi',
      );

      final task = TaskEntity(
        id: 'task_app_1',
        title: 'Deep Focus Coding',
        description: 'Focus session without social media distractions',
        taskType: TaskType.application,
        restrictedApps: ['com.instagram.android', 'com.tiktok'],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      );

      when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
          .thenAnswer((_) async => [occurrence]);
      when(() => mockScheduleRepo.getTemplateById('tpl_1'))
          .thenAnswer((_) async => template);
      when(() => mockTaskRepo.getTaskById('task_app_1'))
          .thenAnswer((_) async => task);

      container = createContainer();

      final result = await container.read(enforcementControllerProvider.future);

      expect(result.status, equals(EnforcementStatus.active));
      expect(
        result.restrictedApps,
        containsAll(['com.instagram.android', 'com.tiktok']),
      );

      verify(
        () => mockPlatformService.updateRestrictedPackages(
          any(
            that: containsAllInOrder(['com.instagram.android', 'com.tiktok']),
          ),
        ),
      ).called(1);
      verify(() => mockPlatformService.setEnforcementActive(true)).called(1);

      final activeTask = container
          .read(enforcementControllerProvider.notifier)
          .currentActiveTask;
      expect(activeTask, isNotNull);
      expect(activeTask?.id, equals('task_app_1'));
      expect(activeTask?.title, equals('Deep Focus Coding'));
    });

    test('3. Safely strips system whitelisted packages (OKOA SEM, settings, launchers) from restriction snapshot', () async {
      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ_2',
        templateId: 'tpl_2',
        scheduledDate: fixedNow,
        actualStartTime: fixedNow.subtract(const Duration(minutes: 10)),
        actualEndTime: fixedNow.add(const Duration(minutes: 50)),
        status: 'pending',
      );

      const template = ScheduleTemplateEntity(
        id: 'tpl_2',
        taskId: 'task_app_2',
        startTime: '14:20',
        endTime: '15:20',
        recurrenceRules: [1],
        timezonePolicy: 'Africa/Nairobi',
      );

      // Include system packages in task restricted list
      final task = TaskEntity(
        id: 'task_app_2',
        title: 'Math Revision',
        description: 'Study session',
        taskType: TaskType.application,
        restrictedApps: [
          'com.okoasem.mobile',
          'com.android.settings',
          'com.android.launcher',
          'com.facebook.katana',
        ],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      );

      when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
          .thenAnswer((_) async => [occurrence]);
      when(() => mockScheduleRepo.getTemplateById('tpl_2'))
          .thenAnswer((_) async => template);
      when(() => mockTaskRepo.getTaskById('task_app_2'))
          .thenAnswer((_) async => task);

      container = createContainer();

      final result = await container.read(enforcementControllerProvider.future);

      // Whitelisted packages must NOT be in restrictedApps
      expect(result.restrictedApps, isNot(contains('com.okoasem.mobile')));
      expect(result.restrictedApps, isNot(contains('com.android.settings')));
      expect(result.restrictedApps, isNot(contains('com.android.launcher')));
      expect(result.restrictedApps, contains('com.facebook.katana'));
      expect(result.restrictedApps.length, equals(1));

      verify(
        () => mockPlatformService.updateRestrictedPackages([
          'com.facebook.katana',
        ]),
      ).called(1);
      verify(() => mockPlatformService.setEnforcementActive(true)).called(1);
    });

    test('4. Active occurrence with a non-application task (time task) evaluates to idle and disables enforcement', () async {
      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ_3',
        templateId: 'tpl_3',
        scheduledDate: fixedNow,
        actualStartTime: fixedNow.subtract(const Duration(minutes: 5)),
        actualEndTime: fixedNow.add(const Duration(minutes: 55)),
        status: 'pending',
      );

      const template = ScheduleTemplateEntity(
        id: 'tpl_3',
        taskId: 'task_time_1',
        startTime: '14:25',
        endTime: '15:25',
        recurrenceRules: [1],
        timezonePolicy: 'Africa/Nairobi',
      );

      final task = TaskEntity(
        id: 'task_time_1',
        title: 'Reading Textbook',
        description: 'Physical book reading session',
        taskType: TaskType.time,
        restrictedApps: [],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      );

      when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
          .thenAnswer((_) async => [occurrence]);
      when(() => mockScheduleRepo.getTemplateById('tpl_3'))
          .thenAnswer((_) async => template);
      when(() => mockTaskRepo.getTaskById('task_time_1'))
          .thenAnswer((_) async => task);

      container = createContainer();

      final result = await container.read(enforcementControllerProvider.future);

      expect(result.status, equals(EnforcementStatus.idle));
      expect(result.restrictedApps, isEmpty);

      verify(() => mockPlatformService.updateRestrictedPackages([])).called(1);
      verify(() => mockPlatformService.setEnforcementActive(false)).called(1);
      expect(
        container
            .read(enforcementControllerProvider.notifier)
            .currentActiveTask,
        isNull,
      );
    });

    test('5. refreshEnforcement triggers re-evaluation and updates state with new schedule snapshot', () async {
      when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
          .thenAnswer((_) async => []);

      container = createContainer();

      final initialResult = await container.read(
        enforcementControllerProvider.future,
      );
      expect(initialResult.status, equals(EnforcementStatus.idle));

      // Now simulate a new active occurrence starting
      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ_4',
        templateId: 'tpl_4',
        scheduledDate: fixedNow,
        actualStartTime: fixedNow,
        actualEndTime: fixedNow.add(const Duration(hours: 1)),
        status: 'pending',
      );

      const template = ScheduleTemplateEntity(
        id: 'tpl_4',
        taskId: 'task_app_4',
        startTime: '14:30',
        endTime: '15:30',
        recurrenceRules: [1],
        timezonePolicy: 'Africa/Nairobi',
      );

      final task = TaskEntity(
        id: 'task_app_4',
        title: 'Physics Study',
        description: 'Application session',
        taskType: TaskType.application,
        restrictedApps: ['com.twitter.android'],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      );

      when(() => mockScheduleRepo.getActiveOccurrencesAt(fixedNow))
          .thenAnswer((_) async => [occurrence]);
      when(() => mockScheduleRepo.getTemplateById('tpl_4'))
          .thenAnswer((_) async => template);
      when(() => mockTaskRepo.getTaskById('task_app_4'))
          .thenAnswer((_) async => task);

      await container
          .read(enforcementControllerProvider.notifier)
          .refreshEnforcement();

      final updatedResult = container.read(enforcementControllerProvider).value;
      expect(updatedResult, isNotNull);
      expect(updatedResult?.status, equals(EnforcementStatus.active));
      expect(updatedResult?.restrictedApps, contains('com.twitter.android'));
    });
  });
}
