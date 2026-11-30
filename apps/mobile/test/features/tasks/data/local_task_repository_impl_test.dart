import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/errors/exceptions.dart';
import 'package:mobile/features/tasks/data/mappers/task_mapper.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';

void main() {
  late AppDatabase db;
  late TaskRepository repository;

  final testDate1 = DateTime.utc(2026, 10, 18, 8, 0, 0);
  final testDate2 = DateTime.utc(2026, 10, 18, 9, 0, 0);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = LocalTaskRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('TaskEntityMapper and LocalTaskMapper Unit Tests', () {
    test('converts TaskEntity to LocalTasksCompanion properly', () {
      final entity = TaskEntity(
        id: 'task-map-1',
        title: '  Read Chapter 4  ',
        description: '  Database indexing chapter  ',
        taskType: TaskType.application,
        isArchived: false,
        createdAt: testDate1,
        updatedAt: testDate1,
      );

      final companion = entity.toCompanion();
      expect(companion.id.value, equals('task-map-1'));
      expect(companion.title.value, equals('Read Chapter 4'));
      expect(companion.description.value, equals('Database indexing chapter'));
      expect(companion.taskType.value, equals('application'));
      expect(companion.isArchived.value, isFalse);
      expect(companion.enforceWithTime.value, isFalse);
      expect(companion.createdAt.value, equals(testDate1));
      expect(companion.updatedAt.value, equals(testDate1));
    });

    test('converts LocalTask row to pure domain TaskEntity', () {
      final row = LocalTask(
        id: 'task-row-1',
        title: 'Complete Lab Report',
        description: 'Network forensics report',
        taskType: 'movement',
        restrictedApps: '["com.test.restricted"]',
        permittedApps: '["com.test.permitted"]',
        targetSteps: 3000,
        enforceWithTime: true,
        startTime: '08:30',
        durationMinutes: 45,
        isArchived: true,
        synced: false,
        overrideCount: 0,
        status: 'PENDING',
        createdAt: testDate1,
        updatedAt: testDate2,
      );

      final entity = row.toDomain();
      expect(entity.id, equals('task-row-1'));
      expect(entity.title, equals('Complete Lab Report'));
      expect(entity.description, equals('Network forensics report'));
      expect(entity.taskType, equals(TaskType.movement));
      expect(entity.restrictedApps, equals(['com.test.restricted']));
      expect(entity.permittedApps, equals(['com.test.permitted']));
      expect(entity.targetSteps, equals(3000));
      expect(entity.enforceWithTime, isTrue);
      expect(entity.startTime, equals('08:30'));
      expect(entity.durationMinutes, equals(45));
      expect(entity.isArchived, isTrue);
      expect(entity.createdAt, equals(testDate1));
      expect(entity.updatedAt, equals(testDate2));
    });
  });

  group('LocalTaskRepositoryImpl CRUD Operations', () {
    test('createTask persists entity and getTaskById retrieves it', () async {
      final task = TaskEntity(
        id: 'uuid-1',
        title: 'Operating Systems Revision',
        description: 'Virtual Memory & Page Tables',
        taskType: TaskType.time,
        durationMinutes: 30,
        isArchived: false,
        createdAt: testDate1,
        updatedAt: testDate1,
      );

      await repository.createTask(task);

      final retrieved = await repository.getTaskById('uuid-1');
      expect(retrieved.id, equals('uuid-1'));
      expect(retrieved.title, equals('Operating Systems Revision'));
      expect(retrieved.description, equals('Virtual Memory & Page Tables'));
      expect(retrieved.taskType, equals(TaskType.time));
      expect(retrieved.isArchived, isFalse);
      expect(retrieved.createdAt, equals(testDate1));
      expect(retrieved.updatedAt, equals(testDate1));
    });

    test(
      'getAllTasks returns all persisted tasks ordered by createdAt DESC',
      () async {
        final task1 = TaskEntity(
          id: 'task-first',
          title: 'First Created Task',
          description: 'Early task',
          taskType: TaskType.time,
          durationMinutes: 30,
          isArchived: false,
          createdAt: testDate1,
          updatedAt: testDate1,
        );

        final task2 = TaskEntity(
          id: 'task-second',
          title: 'Second Created Task',
          description: 'Later task',
          taskType: TaskType.application,
          durationMinutes: 30,
          isArchived: false,
          createdAt: testDate2,
          updatedAt: testDate2,
        );

        await repository.createTask(task1);
        await repository.createTask(task2);

        final allTasks = await repository.getAllTasks();
        expect(allTasks.length, equals(2));
        expect(allTasks[0].id, equals('task-second'));
        expect(allTasks[1].id, equals('task-first'));
      },
    );

    test(
      'updateTask updates existing task fields and persistence reflects it',
      () async {
        final original = TaskEntity(
          id: 'update-target',
          title: 'Original Title',
          description: 'Initial description',
          taskType: TaskType.time,
          durationMinutes: 30,
          isArchived: false,
          createdAt: testDate1,
          updatedAt: testDate1,
        );

        await repository.createTask(original);

        final updated = original.copyWith(
          title: 'Updated Title',
          description: 'Updated description',
          taskType: TaskType.movement,
          isArchived: true,
          updatedAt: testDate2,
        );

        await repository.updateTask(updated);

        final reloaded = await repository.getTaskById('update-target');
        expect(reloaded.title, equals('Updated Title'));
        expect(reloaded.description, equals('Updated description'));
        expect(reloaded.taskType, equals(TaskType.movement));
        expect(reloaded.isArchived, isTrue);
        expect(reloaded.updatedAt, equals(testDate2));
      },
    );

    test('deleteTask removes task from SQLite database', () async {
      final task = TaskEntity(
        id: 'delete-target',
        title: 'Task to be deleted',
        description: '',
        taskType: TaskType.time,
        durationMinutes: 30,
        isArchived: false,
        createdAt: testDate1,
        updatedAt: testDate1,
      );

      await repository.createTask(task);
      expect((await repository.getAllTasks()).length, equals(1));

      await repository.deleteTask('delete-target');

      final remaining = await repository.getAllTasks();
      expect(remaining, isEmpty);

      expect(
        () async => repository.getTaskById('delete-target'),
        throwsA(isA<TaskNotFoundException>()),
      );
    });
  });

  group('LocalTaskRepositoryImpl Error Handling and Validation', () {
    test('createTask with blank title throws DatabaseException', () async {
      final task = TaskEntity(
        id: 'blank-title-task',
        title: '   ',
        description: 'Some desc',
        taskType: TaskType.time,
        durationMinutes: 30,
        isArchived: false,
        createdAt: testDate1,
        updatedAt: testDate1,
      );

      expect(
        () async => repository.createTask(task),
        throwsA(isA<DatabaseException>()),
      );
    });

    test(
      'getTaskById with non-existent id throws TaskNotFoundException',
      () async {
        expect(
          () async => repository.getTaskById('non-existent-uuid'),
          throwsA(isA<TaskNotFoundException>()),
        );
      },
    );

    test(
      'updateTask with non-existent id throws TaskNotFoundException',
      () async {
        final ghostTask = TaskEntity(
          id: 'ghost-task-uuid',
          title: 'Ghost Task',
          description: '',
          taskType: TaskType.time,
          durationMinutes: 30,
          isArchived: false,
          createdAt: testDate1,
          updatedAt: testDate1,
        );

        expect(
          () async => repository.updateTask(ghostTask),
          throwsA(isA<TaskNotFoundException>()),
        );
      },
    );

    test('updateTask with blank title throws DatabaseException', () async {
      final task = TaskEntity(
        id: 'valid-task-uuid',
        title: 'Legitimate Title',
        description: '',
        taskType: TaskType.time,
        durationMinutes: 30,
        isArchived: false,
        createdAt: testDate1,
        updatedAt: testDate1,
      );

      await repository.createTask(task);

      final invalidUpdate = task.copyWith(title: '    ');
      expect(
        () async => repository.updateTask(invalidUpdate),
        throwsA(isA<DatabaseException>()),
      );
    });

    test(
      'deleteTask with non-existent id throws TaskNotFoundException',
      () async {
        expect(
          () async => repository.deleteTask('unknown-uuid-to-delete'),
          throwsA(isA<TaskNotFoundException>()),
        );
      },
    );
  });
}
