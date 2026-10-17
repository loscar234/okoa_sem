import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/errors/exceptions.dart';
import 'package:mobile/features/tasks/data/local_task_repository.dart';

void main() {
  late AppDatabase db;
  late LocalTaskRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = LocalTaskRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Drift SQLite Database & LocalTaskRepository Tests', () {
    test('a) The database initializes successfully and tables exist', () async {
      final tasks = await db.select(db.localTasks).get();
      expect(tasks, isEmpty);

      // Verify appPreferences table works
      await db
          .into(db.appPreferences)
          .insert(
            AppPreferencesCompanion.insert(
              key: 'test_key',
              value: 'test_value',
            ),
          );
      final pref = await (db.select(
        db.appPreferences,
      )..where((tbl) => tbl.key.equals('test_key'))).getSingle();
      expect(pref.value, equals('test_value'));
    });

    test(
      'b) A test task record can be saved, retrieved, updated, and deleted',
      () async {
        // 1. Create
        final taskId = await repository.createTask(
          title: 'Study Operating Systems',
          isActive: false,
        );
        expect(taskId, isPositive);

        // 2. Read
        final task = await repository.getTaskById(taskId);
        expect(task.id, equals(taskId));
        expect(task.title, equals('Study Operating Systems'));
        expect(task.isActive, isFalse);

        final allTasks = await repository.getAllTasks();
        expect(allTasks.length, equals(1));
        expect(allTasks.first.id, equals(taskId));

        // 3. Update
        final updateSuccess = await repository.updateTask(
          id: taskId,
          title: 'Study Operating Systems & Kernel',
          isActive: true,
        );
        expect(updateSuccess, isTrue);

        final updatedTask = await repository.getTaskById(taskId);
        expect(updatedTask.title, equals('Study Operating Systems & Kernel'));
        expect(updatedTask.isActive, isTrue);

        // 4. Delete
        final deleteSuccess = await repository.deleteTask(taskId);
        expect(deleteSuccess, isTrue);

        expect(
          () async => repository.getTaskById(taskId),
          throwsA(isA<TaskNotFoundException>()),
        );
      },
    );

    test(
      'c) Attempting invalid data or failing operations throws explicit errors',
      () async {
        // Empty title creation throws DatabaseException
        expect(
          () async => repository.createTask(title: '   '),
          throwsA(isA<DatabaseException>()),
        );

        // Retrieving non-existent ID throws TaskNotFoundException
        expect(
          () async => repository.getTaskById(9999),
          throwsA(isA<TaskNotFoundException>()),
        );

        // Updating non-existent ID throws TaskNotFoundException
        expect(
          () async => repository.updateTask(id: 9999, title: 'Non-existent'),
          throwsA(isA<TaskNotFoundException>()),
        );

        // Updating with empty title throws DatabaseException
        final taskId = await repository.createTask(title: 'Valid Task');
        expect(
          () async => repository.updateTask(id: taskId, title: '   '),
          throwsA(isA<DatabaseException>()),
        );

        // Deleting non-existent ID throws TaskNotFoundException
        expect(
          () async => repository.deleteTask(9999),
          throwsA(isA<TaskNotFoundException>()),
        );
      },
    );
  });
}
