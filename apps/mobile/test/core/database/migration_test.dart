import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';

import '../../fixtures/task_fixtures.dart';

void main() {
  group('Database Schema Migration Tests (v1 -> v4, v2 -> v4, v3 -> v4)', () {
    test(
      'Database upgrades from v1 to v4 adding all intermediate columns and tables without data loss',
      () async {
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

        // When AppDatabase opens, it detects user_version == 1 and triggers onUpgrade(m, 1, 4).

        // Step 1: Verify pre-existing data was preserved
        final tasks = await db.select(db.localTasks).get();
        expect(tasks.length, equals(1));
        final task = tasks.first;
        expect(task.id, equals('v1-task-1'));
        expect(task.title, equals('Pre-existing Task'));
        expect(task.description, equals('Created before migration'));
        expect(task.isArchived, isFalse);

        // Verify column 'synced' added in v2 exists and has default value (false)
        expect(task.synced, isFalse);

        // Verify columns added in v4 exist and have default value ('[]')
        expect(task.restrictedApps, equals('[]'));
        expect(task.permittedApps, equals('[]'));

        // Verify preferences table retained data
        final pref = await (db.select(
          db.appPreferences,
        )..where((tbl) => tbl.key.equals('streak_count'))).getSingle();
        expect(pref.value, equals('7'));

        // Step 2: Verify v2 table 'local_overrides' exists and accepts rows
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

        // Step 3: Verify v3 tables exist and accept rows
        await db
            .into(db.localScheduleTemplates)
            .insert(
              LocalScheduleTemplatesCompanion.insert(
                id: 'template-v3-1',
                taskId: 'v1-task-1',
                startTime: '08:00',
                endTime: '10:00',
                recurrenceRules: '[1,2,3,4,5]',
                timezonePolicy: 'Africa/Nairobi',
              ),
            );

        await db
            .into(db.localScheduleOccurrences)
            .insert(
              LocalScheduleOccurrencesCompanion.insert(
                id: 'occurrence-v3-1',
                templateId: 'template-v3-1',
                scheduledDate: DateTime.utc(2026, 10, 20),
              ),
            );

        await db
            .into(db.localCompletionRecords)
            .insert(
              LocalCompletionRecordsCompanion.insert(
                id: 'completion-v3-1',
                occurrenceId: 'occurrence-v3-1',
                status: 'completed',
                recordedAt: DateTime.utc(2026, 10, 20, 10, 0),
              ),
            );

        final templates = await db.select(db.localScheduleTemplates).get();
        expect(templates.length, equals(1));
        expect(templates.first.id, equals('template-v3-1'));

        final occurrences = await db.select(db.localScheduleOccurrences).get();
        expect(occurrences.length, equals(1));
        expect(occurrences.first.status, equals('pending'));

        final completions = await db.select(db.localCompletionRecords).get();
        expect(completions.length, equals(1));
        expect(completions.first.status, equals('completed'));

        // Step 4: Verify PRAGMA user_version is now updated to 4
        final userVersionRow = await db
            .customSelect('PRAGMA user_version;')
            .getSingle();
        expect(userVersionRow.read<int>('user_version'), equals(4));

        await db.close();
      },
    );

    test(
      'Database upgrades from v2 to v4 adding schedule tables and task app columns without data loss',
      () async {
        final epochSeconds =
            TaskFixtures.staticUtcDate.millisecondsSinceEpoch ~/ 1000;

        final db = AppDatabase(
          NativeDatabase.memory(
            setup: (rawDb) {
              // Create schema v2 tables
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
                '"synced" INTEGER NOT NULL DEFAULT 0, '
                '"created_at" INTEGER NOT NULL, '
                '"updated_at" INTEGER NOT NULL);',
              );
              rawDb.execute(
                'CREATE TABLE local_overrides ('
                '"id" TEXT NOT NULL PRIMARY KEY, '
                '"task_id" TEXT NOT NULL REFERENCES local_tasks ("id"), '
                '"reason" TEXT NOT NULL, '
                '"created_at" INTEGER NOT NULL);',
              );

              // Set database to schema version 2
              rawDb.execute('PRAGMA user_version = 2;');

              // Insert pre-existing records under v2
              rawDb.execute(
                'INSERT INTO local_tasks (id, title, description, task_type, is_archived, synced, created_at, updated_at) '
                "VALUES ('v2-task-1', 'Existing V2 Task', 'Preserved across v4', 'time', 0, 1, $epochSeconds, $epochSeconds);",
              );
              rawDb.execute(
                "INSERT INTO local_overrides (id, task_id, reason, created_at) "
                "VALUES ('v2-override-1', 'v2-task-1', 'Existing override', $epochSeconds);",
              );
            },
          ),
        );

        // On open, detects user_version == 2 and runs onUpgrade(m, 2, 4)
        final tasks = await db.select(db.localTasks).get();
        expect(tasks.length, equals(1));
        expect(tasks.first.id, equals('v2-task-1'));
        expect(tasks.first.synced, isTrue);
        expect(tasks.first.restrictedApps, equals('[]'));
        expect(tasks.first.permittedApps, equals('[]'));

        final overrides = await db.select(db.localOverrides).get();
        expect(overrides.length, equals(1));
        expect(overrides.first.id, equals('v2-override-1'));

        // Insert new v3 records
        await db
            .into(db.localScheduleTemplates)
            .insert(
              LocalScheduleTemplatesCompanion.insert(
                id: 'template-v3-from-v2',
                taskId: 'v2-task-1',
                startTime: '09:00',
                endTime: '11:00',
                recurrenceRules: '[2,4]',
                timezonePolicy: 'UTC',
              ),
            );

        final templates = await db.select(db.localScheduleTemplates).get();
        expect(templates.length, equals(1));
        expect(templates.first.startTime, equals('09:00'));

        // Verify PRAGMA user_version is 4
        final userVersionRow = await db
            .customSelect('PRAGMA user_version;')
            .getSingle();
        expect(userVersionRow.read<int>('user_version'), equals(4));

        await db.close();
      },
    );

    test(
      'Database upgrades from v3 to v4 adding restrictedApps and permittedApps columns',
      () async {
        final epochSeconds =
            TaskFixtures.staticUtcDate.millisecondsSinceEpoch ~/ 1000;

        final db = AppDatabase(
          NativeDatabase.memory(
            setup: (rawDb) {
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
                '"synced" INTEGER NOT NULL DEFAULT 0, '
                '"created_at" INTEGER NOT NULL, '
                '"updated_at" INTEGER NOT NULL);',
              );
              rawDb.execute('PRAGMA user_version = 3;');
              rawDb.execute(
                'INSERT INTO local_tasks (id, title, description, task_type, is_archived, synced, created_at, updated_at) '
                "VALUES ('v3-task-1', 'Existing V3 Task', 'Upgrading to v4', 'application', 0, 1, $epochSeconds, $epochSeconds);",
              );
            },
          ),
        );

        final tasks = await db.select(db.localTasks).get();
        expect(tasks.length, equals(1));
        expect(tasks.first.id, equals('v3-task-1'));
        expect(tasks.first.restrictedApps, equals('[]'));
        expect(tasks.first.permittedApps, equals('[]'));

        final userVersionRow = await db
            .customSelect('PRAGMA user_version;')
            .getSingle();
        expect(userVersionRow.read<int>('user_version'), equals(4));

        await db.close();
      },
    );
  });
}
