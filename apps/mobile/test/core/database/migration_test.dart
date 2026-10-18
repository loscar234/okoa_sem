import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';

import '../../fixtures/task_fixtures.dart';

void main() {
  group('Database Schema Migration Tests (v1 -> v2)', () {
    test('Database upgrades from v1 to v2 adding columns and tables without data loss', () async {
      final epochSeconds =
          TaskFixtures.staticUtcDate.millisecondsSinceEpoch ~/ 1000;

      // Initialize NativeDatabase.memory with a setup callback that populates
      // schema v1 tables, sets user_version = 1, and inserts pre-existing data.
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            // Create schema v1 tables
            rawDb.execute(
              'CREATE TABLE app_preferences ("key" TEXT NOT NULL PRIMARY KEY, "value" TEXT NOT NULL);',
            );
            rawDb.execute(
              'CREATE TABLE local_tasks ('
              '"id" TEXT NOT NULL PRIMARY KEY, '
              '"title" TEXT NOT NULL, '
              '"description" TEXT NOT NULL DEFAULT \'\', '
              '"task_type" TEXT NOT NULL DEFAULT \'time\', '
              '"is_archived" INTEGER NOT NULL DEFAULT 0, '
              '"created_at" INTEGER NOT NULL, '
              '"updated_at" INTEGER NOT NULL);',
            );

            // Set database to schema version 1
            rawDb.execute('PRAGMA user_version = 1;');

            // Insert pre-existing record under v1
            rawDb.execute(
              'INSERT INTO local_tasks (id, title, description, task_type, is_archived, created_at, updated_at) '
              "VALUES ('v1-task-1', 'Pre-existing Task', 'Created before migration', 'time', 0, $epochSeconds, $epochSeconds);",
            );
            rawDb.execute(
              "INSERT INTO app_preferences (\"key\", \"value\") VALUES ('streak_count', '7');",
            );
          },
        ),
      );

      // When AppDatabase opens, it detects user_version == 1 and triggers onUpgrade(m, 1, 2).

      // Step 1: Verify pre-existing data was preserved
      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      final task = tasks.first;
      expect(task.id, equals('v1-task-1'));
      expect(task.title, equals('Pre-existing Task'));
      expect(task.description, equals('Created before migration'));
      expect(task.isArchived, isFalse);

      // Verify newly added column 'synced' exists and has default value (false)
      expect(task.synced, isFalse);

      // Verify preferences table retained data
      final pref = await (db.select(
        db.appPreferences,
      )..where((tbl) => tbl.key.equals('streak_count'))).getSingle();
      expect(pref.value, equals('7'));

      // Step 2: Verify newly added table 'local_overrides' exists and accepts rows
      await db
          .into(db.localOverrides)
          .insert(
            LocalOverridesCompanion.insert(
              id: 'override-v2-1',
              taskId: 'v1-task-1',
              reason: 'Medical Exemption',
              createdAt: DateTime.now().toUtc(),
            ),
          );

      final overrides = await db.select(db.localOverrides).get();
      expect(overrides.length, equals(1));
      expect(overrides.first.id, equals('override-v2-1'));
      expect(overrides.first.taskId, equals('v1-task-1'));
      expect(overrides.first.reason, equals('Medical Exemption'));

      // Step 3: Verify PRAGMA user_version is now updated to 2
      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(2));

      await db.close();
    });
  });
}
