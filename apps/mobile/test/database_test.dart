import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('Drift SQLite AppDatabase Core Engine Tests', () {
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
      'b) Direct CRUD operations on AppPreferences work as expected',
      () async {
        // Create
        await db
            .into(db.appPreferences)
            .insert(
              AppPreferencesCompanion.insert(key: 'theme_mode', value: 'dark'),
            );

        var pref = await (db.select(
          db.appPreferences,
        )..where((tbl) => tbl.key.equals('theme_mode'))).getSingle();
        expect(pref.value, equals('dark'));

        // Update
        await (db.update(db.appPreferences)
              ..where((tbl) => tbl.key.equals('theme_mode')))
            .write(const AppPreferencesCompanion(value: Value('light')));

        pref = await (db.select(
          db.appPreferences,
        )..where((tbl) => tbl.key.equals('theme_mode'))).getSingle();
        expect(pref.value, equals('light'));

        // Delete
        final deletedCount = await (db.delete(
          db.appPreferences,
        )..where((tbl) => tbl.key.equals('theme_mode'))).go();
        expect(deletedCount, equals(1));

        final allPrefs = await db.select(db.appPreferences).get();
        expect(allPrefs, isEmpty);
      },
    );

    test('c) Direct CRUD operations on LocalTasks work as expected', () async {
      final now = DateTime.now().toUtc();
      const taskId = 'task-raw-123';

      // Insert
      await db
          .into(db.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: taskId,
              title: 'Direct DB Task',
              description: const Value('Direct DB description'),
              taskType: const Value('time'),
              isArchived: const Value(false),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Select
      final task = await (db.select(
        db.localTasks,
      )..where((tbl) => tbl.id.equals(taskId))).getSingle();
      expect(task.id, equals(taskId));
      expect(task.title, equals('Direct DB Task'));
      expect(task.description, equals('Direct DB description'));
      expect(task.taskType, equals('time'));
      expect(task.isArchived, isFalse);

      // Update
      final updatedTime = now.add(const Duration(hours: 1));
      final rowsUpdated =
          await (db.update(
            db.localTasks,
          )..where((tbl) => tbl.id.equals(taskId))).write(
            LocalTasksCompanion(
              title: const Value('Direct DB Task Updated'),
              isArchived: const Value(true),
              updatedAt: Value(updatedTime),
            ),
          );
      expect(rowsUpdated, equals(1));

      final updatedTask = await (db.select(
        db.localTasks,
      )..where((tbl) => tbl.id.equals(taskId))).getSingle();
      expect(updatedTask.title, equals('Direct DB Task Updated'));
      expect(updatedTask.isArchived, isTrue);

      // Delete
      final rowsDeleted = await (db.delete(
        db.localTasks,
      )..where((tbl) => tbl.id.equals(taskId))).go();
      expect(rowsDeleted, equals(1));

      final remaining = await db.select(db.localTasks).get();
      expect(remaining, isEmpty);
    });
  });
}
