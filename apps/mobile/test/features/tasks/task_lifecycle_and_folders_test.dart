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
    test(
      'Task 2 hours in the future is upcoming and canEdit/canDelete are true',
      () {
        final now = DateTime.now();
        final futureHour = (now.hour + 2) % 24;
        final timeStr = '${futureHour.toString().padLeft(2, '0')}:00';

        final task = TaskEntity(
          id: 'upcoming-task-1',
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
      },
    );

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
      final timeStr =
          '${pastStart.hour.toString().padLeft(2, '0')}:${pastStart.minute.toString().padLeft(2, '0')}';

      final runningTask = TaskEntity(
        id: 'running-task-id',
        title: 'Running Task',
        description: 'Executing now',
        taskType: TaskType.application,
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
      final timeStr =
          '${pastStart.hour.toString().padLeft(2, '0')}:${pastStart.minute.toString().padLeft(2, '0')}';

      final runningTask = TaskEntity(
        id: 'running-task-id',
        title: 'Running Task',
        description: 'Executing now',
        taskType: TaskType.application,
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
  });
}
