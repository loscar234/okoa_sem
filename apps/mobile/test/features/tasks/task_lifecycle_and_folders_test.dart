import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/tasks/presentation/controllers/schedule_folder_controller.dart';
import 'package:mobile/features/tasks/presentation/controllers/task_list_controller.dart';

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockTaskRepository mockTaskRepository;
  late MockScheduleRepository mockScheduleRepository;

  setUpAll(() {
    registerFallbackValue(
      TaskEntity(
        id: 'fallback-id',
        title: 'fallback',
        description: 'fallback',
        taskType: TaskType.time,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
  });

  setUp(() {
    mockTaskRepository = MockTaskRepository();
    mockScheduleRepository = MockScheduleRepository();
  });

  group('1. TaskLifecycleState & Editing/Deletion Guard Tests', () {
    test('Task 2 hours in the future is upcoming and canEdit/canDelete are true', () {
      final now = DateTime.now();
      final futureTime = now.add(const Duration(hours: 2));
      final dateKeyStr =
          '${futureTime.year.toString().padLeft(4, '0')}-${futureTime.month.toString().padLeft(2, '0')}-${futureTime.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${futureTime.hour.toString().padLeft(2, '0')}:${futureTime.minute.toString().padLeft(2, '0')}';

      final task = TaskEntity(
        id: 'upcoming-task-1',
        dateKey: dateKeyStr,
        title: 'Future Chemistry Study',
        description: 'Read notes',
        taskType: TaskType.time,
        startTime: timeStr,
        durationMinutes: 60,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      expect(task.lifecycleState, equals(TaskLifecycleState.upcoming));
      expect(task.isUpcoming, isTrue);
      expect(task.isRunning, isFalse);
      expect(task.isCompleted, isFalse);
      expect(task.isLockedForEditing, isFalse);
      expect(task.canEdit, isTrue);
      expect(task.canDelete, isTrue);
    });

    test('Task 10 minutes in the future is locked for editing (within 30-min window)', () {
      final now = DateTime.now();
      // Calculate a time 10 minutes from now today
      final futureTime = now.add(const Duration(minutes: 10));
      // Only test if futureTime is on the same day
      if (futureTime.day == now.day) {
        final timeStr =
            '${futureTime.hour.toString().padLeft(2, '0')}:${futureTime.minute.toString().padLeft(2, '0')}';

        final task = TaskEntity(
          id: 'locked-soon-task',
          title: 'Starting In 10 Mins',
          description: 'Lock test',
          taskType: TaskType.application,
          startTime: timeStr,
          durationMinutes: 60,
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        );

        expect(task.lifecycleState, equals(TaskLifecycleState.upcoming));
        expect(task.isLockedForEditing, isTrue);
        expect(task.canEdit, isFalse);
        expect(task.canDelete, isFalse);
      }
    });

    test('Task currently within its execution window is running and cannot be edited/deleted', () {
      final now = DateTime.now();
      // Start time 15 minutes ago, duration 60 minutes
      final pastStart = now.subtract(const Duration(minutes: 15));
      if (pastStart.day == now.day) {
        final timeStr =
            '${pastStart.hour.toString().padLeft(2, '0')}:${pastStart.minute.toString().padLeft(2, '0')}';

        final task = TaskEntity(
          id: 'active-task',
          title: 'Actively Running Task',
          description: 'Currently enforcing',
          taskType: TaskType.application,
          startTime: timeStr,
          durationMinutes: 60,
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        );

        expect(task.lifecycleState, equals(TaskLifecycleState.running));
        expect(task.isRunning, isTrue);
        expect(task.canEdit, isFalse);
        expect(task.canDelete, isFalse);
      }
    });

    test('Task that finished 10 minutes ago is completed and in read-only mode', () {
      final now = DateTime.now();
      // Start time 70 minutes ago, duration 30 minutes (ended 40 mins ago)
      final pastStart = now.subtract(const Duration(minutes: 70));
      if (pastStart.day == now.day) {
        final timeStr =
            '${pastStart.hour.toString().padLeft(2, '0')}:${pastStart.minute.toString().padLeft(2, '0')}';

        final task = TaskEntity(
          id: 'completed-task',
          title: 'Completed Task',
          description: 'Past duration',
          taskType: TaskType.time,
          startTime: timeStr,
          durationMinutes: 30,
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        );

        expect(task.lifecycleState, equals(TaskLifecycleState.completed));
        expect(task.isCompleted, isTrue);
        expect(task.canEdit, isFalse);
        expect(task.canDelete, isFalse);
      }
    });
  });

  group('2. TaskListController Lifecycle Enforcement Tests', () {
    test('updateTask on an actively running task throws ValidationFailure', () async {
      final now = DateTime.now();
      final pastStart = now.subtract(const Duration(minutes: 10));
      final pastStartDateKey =
          '${pastStart.year.toString().padLeft(4, '0')}-${pastStart.month.toString().padLeft(2, '0')}-${pastStart.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${pastStart.hour.toString().padLeft(2, '0')}:${pastStart.minute.toString().padLeft(2, '0')}';

      final runningTask = TaskEntity(
        id: 'running-task-id',
        dateKey: pastStartDateKey,
        title: 'Running Task',
        description: 'Executing now',
        taskType: TaskType.application,
        restrictedApps: const ['com.whatsapp'],
        startTime: timeStr,
        durationMinutes: 60,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      when(() => mockTaskRepository.getTaskById('running-task-id'))
          .thenAnswer((_) async => runningTask);
      when(() => mockTaskRepository.getAllTasks())
          .thenAnswer((_) async => [runningTask]);

      final container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(taskListControllerProvider.notifier);

      expect(
        () =>
            controller.updateTask(runningTask.copyWith(title: 'Renamed Title')),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('actively running'),
          ),
        ),
      );
    });

    test('archiveTask on an actively running task throws ValidationFailure', () async {
      final now = DateTime.now();
      final pastStart = now.subtract(const Duration(minutes: 10));
      final pastStartDateKey =
          '${pastStart.year.toString().padLeft(4, '0')}-${pastStart.month.toString().padLeft(2, '0')}-${pastStart.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${pastStart.hour.toString().padLeft(2, '0')}:${pastStart.minute.toString().padLeft(2, '0')}';

      final runningTask = TaskEntity(
        id: 'running-task-id',
        dateKey: pastStartDateKey,
        title: 'Running Task',
        description: 'Executing now',
        taskType: TaskType.application,
        restrictedApps: const ['com.whatsapp'],
        startTime: timeStr,
        durationMinutes: 60,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      when(() => mockTaskRepository.getTaskById('running-task-id'))
          .thenAnswer((_) async => runningTask);

      final container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(taskListControllerProvider.notifier);

      expect(
        () => controller.archiveTask('running-task-id'),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('actively running'),
          ),
        ),
      );
    });
  });

  group('3. Parent-Child Folder Provider Tests', () {
    test('scheduleFoldersWithTasksProvider groups child tasks under parent schedule folders', () async {
      const folderTemplate = ScheduleTemplateEntity(
        id: 'folder-today-id',
        name: 'Schedule #1 - Nov 5, 2026',
        dateKey: '2026-11-05',
        startTime: '07:00',
        endTime: '22:00',
        recurrenceRules: [],
        timezonePolicy: 'UTC',
      );

      final childTask1 = TaskEntity(
        id: 'child-1',
        templateId: 'folder-today-id',
        title: 'Physics Revision',
        description: 'Chapter 2',
        taskType: TaskType.time,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      final childTask2 = TaskEntity(
        id: 'child-2',
        templateId: 'folder-today-id',
        title: 'Coding Exercise',
        description: 'Binary trees',
        taskType: TaskType.application,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      final unassignedTask = TaskEntity(
        id: 'unassigned-1',
        title: 'Standalone Quick Task',
        description: 'No folder',
        taskType: TaskType.time,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      when(() => mockScheduleRepository.getAllTemplates())
          .thenAnswer((_) async => [folderTemplate]);
      when(() => mockTaskRepository.getAllTasks())
          .thenAnswer((_) async => [childTask1, childTask2, unassignedTask]);

      final container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );
      addTearDown(container.dispose);

      // Trigger load of task list controller
      await container.read(taskListControllerProvider.future);

      final folders = await container.read(
        scheduleFoldersWithTasksProvider.future,
      );

      expect(folders.length, equals(1));
      final folder = folders.first;
      expect(folder.id, equals('folder-today-id'));
      expect(folder.displayName, equals('Schedule #1 - Nov 5, 2026'));
      expect(folder.taskCount, equals(2));
      expect(
        folder.tasks.map((t) => t.id),
        containsAll(['child-1', 'child-2']),
      );

      final unassigned = container.read(unassignedTasksProvider);
      expect(unassigned.length, equals(1));
      expect(unassigned.first.id, equals('unassigned-1'));
    });

    test('assignment precedence preserves templateId, dateKey, and legacy task links', () async {
      const primary = ScheduleTemplateEntity(
        id: 'primary-template',
        name: 'Schedule #1',
        dateKey: '2026-11-05',
        startTime: '07:00',
        endTime: '22:00',
        recurrenceRules: [],
        timezonePolicy: 'UTC',
      );
      const duplicate = ScheduleTemplateEntity(
        id: 'duplicate-template',
        name: 'Other title',
        dateKey: '2026-11-05',
        startTime: '07:00',
        endTime: '22:00',
        recurrenceRules: [],
        timezonePolicy: 'UTC',
      );
      const legacy = ScheduleTemplateEntity(
        id: 'legacy-template',
        name: 'Legacy schedule',
        taskId: 'legacy-task',
        startTime: '07:00',
        endTime: '22:00',
        recurrenceRules: [],
        timezonePolicy: 'UTC',
      );

      TaskEntity task(String id, {String? templateId, String? dateKey}) {
        return TaskEntity(
          id: id,
          templateId: templateId,
          dateKey: dateKey,
          title: id,
          description: '',
          taskType: TaskType.time,
          createdAt: DateTime.utc(2026, 11, 5),
          updatedAt: DateTime.utc(2026, 11, 5),
        );
      }

      final templateIdTask = task(
        'template-id-task',
        templateId: 'primary-template',
        dateKey: '2026-12-01',
      );
      final dateKeyTask = task('date-key-task', dateKey: '2026-11-05');
      final legacyTask = task('legacy-task');
      final missingMetadataTask = task('missing-metadata-task');
      final archivedTask = task(
        'archived-task',
        templateId: 'primary-template',
      ).copyWith(isArchived: true);

      when(() => mockScheduleRepository.getAllTemplates())
          .thenAnswer((_) async => [primary, duplicate, legacy]);
      when(() => mockTaskRepository.getAllTasks()).thenAnswer(
        (_) async => [
          templateIdTask,
          dateKeyTask,
          legacyTask,
          missingMetadataTask,
          archivedTask,
        ],
      );

      final container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );
      addTearDown(container.dispose);

      await container.read(taskListControllerProvider.future);
      final folders = await container.read(
        scheduleFoldersWithTasksProvider.future,
      );

      expect(folders.map((folder) => folder.id), contains('primary-template'));
      expect(folders.map((folder) => folder.id), contains('legacy-template'));
      expect(
        folders.map((folder) => folder.id),
        isNot(contains('duplicate-template')),
      );

      final primaryFolder = folders.firstWhere(
        (folder) => folder.id == 'primary-template',
      );
      expect(
        primaryFolder.tasks.map((task) => task.id),
        containsAll(['template-id-task', 'date-key-task']),
      );
      expect(
        primaryFolder.tasks.map((task) => task.id),
        isNot(contains('archived-task')),
      );

      final legacyFolder = folders.firstWhere(
        (folder) => folder.id == 'legacy-template',
      );
      expect(
        legacyFolder.tasks.map((task) => task.id),
        contains('legacy-task'),
      );

      final unassigned = container.read(unassignedTasksProvider);
      expect(
        unassigned.map((task) => task.id),
        contains('missing-metadata-task'),
      );
      expect(
        unassigned.map((task) => task.id),
        isNot(contains('template-id-task')),
      );
      expect(
        unassigned.map((task) => task.id),
        isNot(contains('date-key-task')),
      );
      expect(unassigned.map((task) => task.id), isNot(contains('legacy-task')));
      expect(
        unassigned.map((task) => task.id),
        isNot(contains('archived-task')),
      );
    });

    test(
      'folder and unassigned consumers share one assignment projection',
      () async {
        const folderTemplate = ScheduleTemplateEntity(
          id: 'shared-folder',
          name: 'Shared folder',
          dateKey: '2026-11-05',
          startTime: '07:00',
          endTime: '22:00',
          recurrenceRules: [],
          timezonePolicy: 'UTC',
        );
        final assignedTask = TaskEntity(
          id: 'shared-assigned',
          templateId: 'shared-folder',
          title: 'Assigned task',
          description: '',
          taskType: TaskType.time,
          createdAt: DateTime.utc(2026, 11, 5),
          updatedAt: DateTime.utc(2026, 11, 5),
        );
        final unassignedTask = TaskEntity(
          id: 'shared-unassigned',
          title: 'Unassigned task',
          description: '',
          taskType: TaskType.time,
          createdAt: DateTime.utc(2026, 11, 5),
          updatedAt: DateTime.utc(2026, 11, 5),
        );

        when(() => mockScheduleRepository.getAllTemplates())
            .thenAnswer((_) async => [folderTemplate]);
        when(() => mockTaskRepository.getAllTasks())
            .thenAnswer((_) async => [assignedTask, unassignedTask]);

        final container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockTaskRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(taskListControllerProvider.future);
        container.listen(
          scheduleFoldersWithTasksProvider,
          (_, _) {},
          fireImmediately: true,
        );
        container.listen(
          unassignedTasksProvider,
          (_, _) {},
          fireImmediately: true,
        );

        final folders = await container.read(
          scheduleFoldersWithTasksProvider.future,
        );
        final unassigned = container.read(unassignedTasksProvider);

        expect(folders.single.tasks.map((task) => task.id), [
          'shared-assigned',
        ]);
        expect(unassigned.map((task) => task.id), ['shared-unassigned']);
        verify(() => mockScheduleRepository.getAllTemplates()).called(1);
      },
    );

    test(
      'task-list changes invalidate both folder and unassigned projections',
      () async {
        const folderTemplate = ScheduleTemplateEntity(
          id: 'invalidation-folder',
          name: 'Invalidation folder',
          dateKey: '2026-11-05',
          startTime: '07:00',
          endTime: '22:00',
          recurrenceRules: [],
          timezonePolicy: 'UTC',
        );
        final initialAssigned = TaskEntity(
          id: 'initial-assigned',
          templateId: 'invalidation-folder',
          title: 'Initial assigned',
          description: '',
          taskType: TaskType.time,
          createdAt: DateTime.utc(2026, 11, 5),
          updatedAt: DateTime.utc(2026, 11, 5),
        );
        final initialUnassigned = TaskEntity(
          id: 'initial-unassigned',
          title: 'Initial unassigned',
          description: '',
          taskType: TaskType.time,
          createdAt: DateTime.utc(2026, 11, 5),
          updatedAt: DateTime.utc(2026, 11, 5),
        );
        final updatedAssigned = TaskEntity(
          id: 'updated-assigned',
          templateId: 'invalidation-folder',
          title: 'Updated assigned',
          description: '',
          taskType: TaskType.time,
          createdAt: DateTime.utc(2026, 11, 5),
          updatedAt: DateTime.utc(2026, 11, 5),
        );
        final updatedUnassigned = TaskEntity(
          id: 'updated-unassigned',
          title: 'Updated unassigned',
          description: '',
          taskType: TaskType.time,
          createdAt: DateTime.utc(2026, 11, 5),
          updatedAt: DateTime.utc(2026, 11, 5),
        );

        when(() => mockScheduleRepository.getAllTemplates())
            .thenAnswer((_) async => [folderTemplate]);
        when(() => mockTaskRepository.getAllTasks())
            .thenAnswer((_) async => [initialAssigned, initialUnassigned]);

        final container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockTaskRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(taskListControllerProvider.future);
        container.listen(
          scheduleFoldersWithTasksProvider,
          (_, _) {},
          fireImmediately: true,
        );
        container.listen(
          unassignedTasksProvider,
          (_, _) {},
          fireImmediately: true,
        );

        final initialFolders = await container.read(
          scheduleFoldersWithTasksProvider.future,
        );
        expect(initialFolders.single.tasks.map((task) => task.id), [
          'initial-assigned',
        ]);
        expect(container.read(unassignedTasksProvider).map((task) => task.id), [
          'initial-unassigned',
        ]);

        when(() => mockTaskRepository.getAllTasks())
            .thenAnswer((_) async => [updatedAssigned, updatedUnassigned]);
        await container.read(taskListControllerProvider.notifier).loadTasks();

        final updatedFolders = await container.read(
          scheduleFoldersWithTasksProvider.future,
        );
        expect(updatedFolders.single.tasks.map((task) => task.id), [
          'updated-assigned',
        ]);
        expect(container.read(unassignedTasksProvider).map((task) => task.id), [
          'updated-unassigned',
        ]);
        verify(() => mockScheduleRepository.getAllTemplates()).called(1);
      },
    );

    test(
      'explicit template-provider invalidation refetches templates',
      () async {
        const initialTemplate = ScheduleTemplateEntity(
          id: 'initial-template',
          name: 'Initial template',
          dateKey: '2026-11-05',
          startTime: '07:00',
          endTime: '22:00',
          recurrenceRules: [],
          timezonePolicy: 'UTC',
        );
        const refreshedTemplate = ScheduleTemplateEntity(
          id: 'refreshed-template',
          name: 'Refreshed template',
          dateKey: '2026-11-06',
          startTime: '07:00',
          endTime: '22:00',
          recurrenceRules: [],
          timezonePolicy: 'UTC',
        );
        var templates = <ScheduleTemplateEntity>[initialTemplate];

        when(() => mockScheduleRepository.getAllTemplates())
            .thenAnswer((_) async => templates);
        when(() => mockTaskRepository.getAllTasks())
            .thenAnswer((_) async => []);

        final container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockTaskRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(taskListControllerProvider.future);
        container.listen(
          scheduleFoldersWithTasksProvider,
          (_, _) {},
          fireImmediately: true,
        );

        final initialFolders = await container.read(
          scheduleFoldersWithTasksProvider.future,
        );
        expect(initialFolders.single.id, 'initial-template');
        verify(() => mockScheduleRepository.getAllTemplates()).called(1);

        templates = [refreshedTemplate];
        container.invalidate(scheduleTemplatesProvider);

        final refreshedFolders = await container.read(
          scheduleFoldersWithTasksProvider.future,
        );
        expect(refreshedFolders.single.id, 'refreshed-template');
        verify(() => mockScheduleRepository.getAllTemplates()).called(1);
      },
    );
  });

  group('4. Dynamic Timestamp-based State Resolution for Tasks and Schedules', () {
    test('Task scheduled for a future dateKey is UPCOMING, not defaulted to COMPLETED', () {
      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));
      final tomorrowKey =
          '${tomorrow.year.toString().padLeft(4, '0')}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

      final futureTask = TaskEntity(
        id: 'future-task-1',
        title: 'Tomorrow Morning Study',
        description: 'Math calculus',
        taskType: TaskType.time,
        dateKey: tomorrowKey,
        startTime: '08:00',
        durationMinutes: 60,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      );

      expect(futureTask.lifecycleState, equals(TaskLifecycleState.upcoming));
      expect(futureTask.isUpcoming, isTrue);
      expect(futureTask.isRunning, isFalse);
      expect(futureTask.isCompleted, isFalse);
    });

    test(
      'Untimed task is UPCOMING by default and never defaults to COMPLETED',
      () {
        final now = DateTime.now();
        final untimedTask = TaskEntity(
          id: 'untimed-task',
          title: 'Read Article',
          description: 'Untimed task',
          taskType: TaskType.time,
          createdAt: now.toUtc(),
          updatedAt: now.toUtc(),
        );

        expect(untimedTask.lifecycleState, equals(TaskLifecycleState.upcoming));
        expect(untimedTask.isUpcoming, isTrue);
        expect(untimedTask.isCompleted, isFalse);
      },
    );

    test('ScheduleFolderEntity dynamic state resolution evaluates UPCOMING, RUNNING, COMPLETED accurately', () {
      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));
      final tomorrowKey =
          '${tomorrow.year.toString().padLeft(4, '0')}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';
      final yesterday = now.subtract(const Duration(days: 1));
      final yesterdayKey =
          '${yesterday.year.toString().padLeft(4, '0')}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

      // 1. Tomorrow's folder
      final tomorrowTemplate = ScheduleTemplateEntity(
        id: 'tmpl-tomorrow',
        name: 'Schedule #2 - Tomorrow',
        dateKey: tomorrowKey,
        startTime: '08:00',
        endTime: '12:00',
        recurrenceRules: const [],
        timezonePolicy: 'UTC',
      );
      final tomorrowFolder = ScheduleFolderEntity(
        template: tomorrowTemplate,
        tasks: const [],
        isToday: false,
      );
      expect(
        tomorrowFolder.lifecycleState,
        equals(ScheduleLifecycleState.upcoming),
      );
      expect(tomorrowFolder.isUpcoming, isTrue);
      expect(tomorrowFolder.isRunning, isFalse);
      expect(tomorrowFolder.isCompleted, isFalse);

      // 2. Yesterday's folder
      final yesterdayTemplate = ScheduleTemplateEntity(
        id: 'tmpl-yesterday',
        name: 'Schedule #0 - Yesterday',
        dateKey: yesterdayKey,
        startTime: '08:00',
        endTime: '12:00',
        recurrenceRules: const [],
        timezonePolicy: 'UTC',
      );
      final yesterdayFolder = ScheduleFolderEntity(
        template: yesterdayTemplate,
        tasks: const [],
        isToday: false,
      );
      expect(
        yesterdayFolder.lifecycleState,
        equals(ScheduleLifecycleState.completed),
      );
      expect(yesterdayFolder.isCompleted, isTrue);
      expect(yesterdayFolder.isRunning, isFalse);
      expect(yesterdayFolder.isUpcoming, isFalse);

      // 3. Today's folder with an actively running child task
      final pastStart = now.subtract(const Duration(minutes: 10));
      final pastStartDateKey =
          '${pastStart.year.toString().padLeft(4, '0')}-${pastStart.month.toString().padLeft(2, '0')}-${pastStart.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${pastStart.hour.toString().padLeft(2, '0')}:${pastStart.minute.toString().padLeft(2, '0')}';
      final activeChildTask = TaskEntity(
        id: 'running-child',
        dateKey: pastStartDateKey,
        title: 'Running Task',
        description: 'In progress',
        taskType: TaskType.application,
        startTime: timeStr,
        durationMinutes: 60,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      );

      final todayTemplate = ScheduleTemplateEntity(
        id: 'tmpl-today',
        name: 'Schedule #1 - Today',
        dateKey:
            '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        startTime: '07:00',
        endTime: '22:00',
        recurrenceRules: const [],
        timezonePolicy: 'UTC',
      );
      final runningTodayFolder = ScheduleFolderEntity(
        template: todayTemplate,
        tasks: [activeChildTask],
        isToday: true,
      );
      expect(
        runningTodayFolder.lifecycleState,
        equals(ScheduleLifecycleState.running),
      );
      expect(runningTodayFolder.isRunning, isTrue);
      expect(runningTodayFolder.hasActiveTask, isTrue);
    });
  });

  group('5. 1-to-Many Auto-Creation & Auto-Grouping Logic Tests', () {
    test('addTask automatically attaches tasks to single daily schedule folder for that date', () async {
      final now = DateTime.now();
      final todayKey =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final dailyFolderTemplate = ScheduleTemplateEntity(
        id: 'daily-folder-123',
        name: 'Schedule #1 - Nov 5, 2026',
        dateKey: todayKey,
        startTime: '07:00',
        endTime: '22:00',
        recurrenceRules: const [],
        timezonePolicy: 'UTC',
      );

      when(() => mockScheduleRepository.getOrCreateDailyScheduleTemplate(any()))
          .thenAnswer((_) async => dailyFolderTemplate);
      when(() => mockScheduleRepository.batchInsertOccurrences(any()))
          .thenAnswer((_) async {});
      when(() => mockTaskRepository.createTask(any())).thenAnswer((_) async {});
      when(() => mockTaskRepository.getAllTasks()).thenAnswer((_) async => []);

      final container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(taskListControllerProvider.notifier);

      // Create first task for today
      await controller.addTask(
        'First Task for Today',
        'Desc 1',
        TaskType.time,
        restrictedApps: const ['com.whatsapp'],
      );

      // Verify that createTask was called with templateId set to the daily folder
      final captured = verify(() => mockTaskRepository.createTask(captureAny()))
          .captured;
      expect(captured.isNotEmpty, isTrue);
      final createdTask = captured.first as TaskEntity;
      expect(createdTask.templateId, equals('daily-folder-123'));
      expect(createdTask.dateKey, equals(todayKey));

      // Create second task for today
      await controller.addTask(
        'Second Task for Today',
        'Desc 2',
        TaskType.application,
        restrictedApps: const ['com.instagram.android'],
      );

      final capturedSecond = verify(
        () => mockTaskRepository.createTask(captureAny()),
      ).captured;
      final secondTask = capturedSecond.last as TaskEntity;
      // Both tasks are attached to the same daily folder template!
      expect(secondTask.templateId, equals('daily-folder-123'));
      expect(secondTask.dateKey, equals(todayKey));
    });
  });
}
