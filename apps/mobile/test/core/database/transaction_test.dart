import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/errors/exceptions.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';

import '../../fixtures/task_fixtures.dart';

void main() {
  late AppDatabase db;
  late LocalTaskRepositoryImpl repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = LocalTaskRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Database Transaction Boundaries & Rollback Tests', () {
    test('Successful transaction atomically persists both task and override records', () async {
      final task = TaskFixtures.standardTask(id: 'tx-task-success-1');
      const reason = 'Legitimate Study Break';

      await repository.createTaskWithOverride(task, reason);

      // Verify task exists in localTasks table
      final persistedTask = await repository.getTaskById('tx-task-success-1');
      expect(persistedTask.id, equals('tx-task-success-1'));
      expect(persistedTask.title, equals(task.title));

      // Verify override exists in localOverrides table
      final overrides = await (db.select(
        db.localOverrides,
      )..where((tbl) => tbl.taskId.equals('tx-task-success-1'))).get();
      expect(overrides.length, equals(1));
      expect(overrides.first.reason, equals(reason));
      expect(overrides.first.taskId, equals('tx-task-success-1'));
    });

    test('Failed transaction rolls back completely without leaving partial data', () async {
      final task = TaskFixtures.standardTask(id: 'tx-task-fail-1');
      const reason = 'Temporary Emergency';

      // Execute transaction configured to simulate failure after task insertion
      expect(
        () => repository.createTaskWithOverride(
          task,
          reason,
          simulateFailure: true,
        ),
        throwsA(isA<DatabaseException>()),
      );

      // Verify that the task insertion was rolled back
      expect(
        () => repository.getTaskById('tx-task-fail-1'),
        throwsA(isA<TaskNotFoundException>()),
      );

      final allTasks = await db.select(db.localTasks).get();
      expect(allTasks, isEmpty);

      // Verify that no orphan override record exists
      final allOverrides = await db.select(db.localOverrides).get();
      expect(allOverrides, isEmpty);
    });
  });

  group('Data Integrity & SQLite Constraint Enforcement Tests', () {
    test(
      'Database rejects empty task title via repository and check constraints',
      () async {
        final invalidTask = TaskFixtures.standardTask(
          id: 'invalid-empty-title',
          title: '   ',
        );

        expect(
          () => repository.createTask(invalidTask),
          throwsA(isA<DatabaseException>()),
        );

        // Direct raw SQLite insert with empty string triggers CHECK (length(title) > 0)
        expect(
          () => db.customStatement(
            'INSERT INTO local_tasks (id, title, description, task_type, is_archived, synced, created_at, updated_at) '
            "VALUES ('raw-empty', '', 'empty title test', 'time', 0, 0, 1600000000, 1600000000);",
          ),
          throwsA(isA<SqliteException>()),
        );
      },
    );

    test(
      'Foreign key constraint rejects override for nonexistent task',
      () async {
        // AppDatabase beforeOpen executes PRAGMA foreign_keys = ON;
        // Triggering database opening:
        await db.select(db.localTasks).get();

        expect(
          () => db
              .into(db.localOverrides)
              .insert(
                LocalOverridesCompanion.insert(
                  id: 'orphan-override',
                  taskId: 'non-existent-task-id',
                  reason: 'Orphan Reason',
                  createdAt: DateTime.now().toUtc(),
                ),
              ),
          throwsA(isA<SqliteException>()),
        );
      },
    );
  });
}
