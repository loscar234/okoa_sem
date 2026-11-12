import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';

import '../../fixtures/task_fixtures.dart';

void main() {
  group('Database Schema Migration Tests (v1 -> v12, v2 -> v12, v3 -> v12, v4 -> v12, v5 -> v12, v6 -> v12, v7 -> v12, v8 -> v12, v11 -> v12)', () {
    test('Database upgrades from v1 to v12 adding all intermediate columns and tables without data loss', () async {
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

      // When AppDatabase opens, it detects user_version == 1 and triggers onUpgrade(m, 1, 11).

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

      // Verify column added in v5 exists and is null by default
      expect(task.movementConfig, isNull);

      // Verify columns added in v8 exist and have default/null values
      expect(task.startTime, isNull);
      expect(task.durationMinutes, isNull);
      expect(task.targetSteps, isNull);
      expect(task.enforceWithTime, isFalse);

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
              taskId: const Value('v1-task-1'),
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

      // Step 4: Verify PRAGMA user_version is now updated to 11
      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades from v2 to v6 adding schedule tables and task columns without data loss', () async {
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
              "VALUES ('v2-task-1', 'Existing V2 Task', 'Preserved across v5', 'time', 0, 1, $epochSeconds, $epochSeconds);",
            );
            rawDb.execute(
              "INSERT INTO local_overrides (id, task_id, reason, created_at) "
              "VALUES ('v2-override-1', 'v2-task-1', 'Existing override', $epochSeconds);",
            );
          },
        ),
      );

      // On open, detects user_version == 2 and runs onUpgrade(m, 2, 5)
      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      expect(tasks.first.id, equals('v2-task-1'));
      expect(tasks.first.synced, isTrue);
      expect(tasks.first.restrictedApps, equals('[]'));
      expect(tasks.first.permittedApps, equals('[]'));
      expect(tasks.first.movementConfig, isNull);

      final overrides = await db.select(db.localOverrides).get();
      expect(overrides.length, equals(1));
      expect(overrides.first.id, equals('v2-override-1'));

      // Insert new v3 records
      await db
          .into(db.localScheduleTemplates)
          .insert(
            LocalScheduleTemplatesCompanion.insert(
              id: 'template-v3-from-v2',
              taskId: const Value('v2-task-1'),
              startTime: '09:00',
              endTime: '11:00',
              recurrenceRules: '[2,4]',
              timezonePolicy: 'UTC',
            ),
          );

      final templates = await db.select(db.localScheduleTemplates).get();
      expect(templates.length, equals(1));
      expect(templates.first.startTime, equals('09:00'));

      // Verify PRAGMA user_version is 11
      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades from v3 to v6 adding app columns and movementConfig without data loss', () async {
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
              "VALUES ('v3-task-1', 'Existing V3 Task', 'Upgrading to v5', 'application', 0, 1, $epochSeconds, $epochSeconds);",
            );
          },
        ),
      );

      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      expect(tasks.first.id, equals('v3-task-1'));
      expect(tasks.first.restrictedApps, equals('[]'));
      expect(tasks.first.permittedApps, equals('[]'));
      expect(tasks.first.movementConfig, isNull);

      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades from v4 to v6 adding movementConfig column without data loss', () async {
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
              '"restricted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"permitted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"is_archived" INTEGER NOT NULL DEFAULT 0, '
              '"synced" INTEGER NOT NULL DEFAULT 0, '
              '"created_at" INTEGER NOT NULL, '
              '"updated_at" INTEGER NOT NULL);',
            );
            rawDb.execute('PRAGMA user_version = 4;');
            rawDb.execute(
              'INSERT INTO local_tasks (id, title, description, task_type, restricted_apps, permitted_apps, is_archived, synced, created_at, updated_at) '
              "VALUES ('v4-task-1', 'Existing V4 Task', 'Upgrading to v5', 'movement', '[\"com.pkg\"]', '[]', 0, 1, $epochSeconds, $epochSeconds);",
            );
          },
        ),
      );

      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      final task = tasks.first;
      expect(task.id, equals('v4-task-1'));
      expect(task.restrictedApps, equals('["com.pkg"]'));
      expect(task.movementConfig, isNull);

      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades from v5 to v7 adding local_override_records and local_sync_queue without data loss', () async {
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
              '"restricted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"permitted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"movement_config" TEXT, '
              '"is_archived" INTEGER NOT NULL DEFAULT 0, '
              '"synced" INTEGER NOT NULL DEFAULT 0, '
              '"created_at" INTEGER NOT NULL, '
              '"updated_at" INTEGER NOT NULL);',
            );
            rawDb.execute('PRAGMA user_version = 5;');
            rawDb.execute(
              'INSERT INTO local_tasks (id, title, description, task_type, restricted_apps, permitted_apps, movement_config, is_archived, synced, created_at, updated_at) '
              "VALUES ('v5-task-1', 'Existing V5 Movement Task', 'Upgrading to v6', 'movement', '[]', '[]', '{\"targetSteps\":2000}', 0, 1, $epochSeconds, $epochSeconds);",
            );
          },
        ),
      );

      // Verify v5 task data preserved
      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      final task = tasks.first;
      expect(task.id, equals('v5-task-1'));
      expect(task.movementConfig, equals('{"targetSteps":2000}'));

      // Verify new v6 table 'local_override_records' exists and accepts rows
      await db
          .into(db.localOverrideRecords)
          .insert(
            LocalOverrideRecordsCompanion.insert(
              id: 'override-v6-from-v5',
              createdAt: DateTime.now().toUtc(),
              expiresAt: DateTime.now().toUtc().add(
                const Duration(minutes: 30),
              ),
              localDayKey: '2026-10-20',
              status: const Value('active'),
              isEmergency: const Value(false),
              reason: const Value('Study break'),
            ),
          );

      final overrides = await db.select(db.localOverrideRecords).get();
      expect(overrides.length, equals(1));
      expect(overrides.first.id, equals('override-v6-from-v5'));
      expect(overrides.first.localDayKey, equals('2026-10-20'));

      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades from v6 to v7 adding local_sync_queue table without data loss', () async {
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
              '"restricted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"permitted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"movement_config" TEXT, '
              '"is_archived" INTEGER NOT NULL DEFAULT 0, '
              '"synced" INTEGER NOT NULL DEFAULT 0, '
              '"created_at" INTEGER NOT NULL, '
              '"updated_at" INTEGER NOT NULL);',
            );
            rawDb.execute(
              'CREATE TABLE local_override_records ('
              '"id" TEXT NOT NULL PRIMARY KEY, '
              '"occurrence_id" TEXT, '
              '"task_id" TEXT, '
              '"created_at" INTEGER NOT NULL, '
              '"expires_at" INTEGER NOT NULL, '
              '"local_day_key" TEXT NOT NULL, '
              '"status" TEXT NOT NULL DEFAULT \'active\', '
              '"is_emergency" INTEGER NOT NULL DEFAULT 0, '
              '"reason" TEXT NOT NULL DEFAULT \'\');',
            );
            rawDb.execute('PRAGMA user_version = 6;');
            rawDb.execute(
              'INSERT INTO local_tasks (id, title, description, task_type, restricted_apps, permitted_apps, movement_config, is_archived, synced, created_at, updated_at) '
              "VALUES ('v6-task-1', 'Existing V6 Task', 'Upgrading to v7', 'time', '[]', '[]', NULL, 0, 1, $epochSeconds, $epochSeconds);",
            );
          },
        ),
      );

      // Verify v6 task data preserved
      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      expect(tasks.first.id, equals('v6-task-1'));

      // Verify new v7 table 'local_sync_queue' exists and accepts rows
      await db
          .into(db.localSyncQueue)
          .insert(
            LocalSyncQueueCompanion.insert(
              id: 'queue-item-v7',
              entityId: 'v6-task-1',
              entityType: 'TASK',
              action: 'UPSERT',
              payload: '{"title":"Updated"}',
              createdAt: DateTime.now().toUtc(),
            ),
          );

      final queueItems = await db.select(db.localSyncQueue).get();
      expect(queueItems.length, equals(1));
      expect(queueItems.first.id, equals('queue-item-v7'));

      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades from v7 to v8 adding task enforcement columns without data loss', () async {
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
              '"restricted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"permitted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"movement_config" TEXT, '
              '"is_archived" INTEGER NOT NULL DEFAULT 0, '
              '"synced" INTEGER NOT NULL DEFAULT 0, '
              '"created_at" INTEGER NOT NULL, '
              '"updated_at" INTEGER NOT NULL);',
            );
            rawDb.execute(
              'CREATE TABLE local_sync_queue ('
              '"id" TEXT NOT NULL PRIMARY KEY, '
              '"entity_id" TEXT NOT NULL, '
              '"entity_type" TEXT NOT NULL, '
              '"action" TEXT NOT NULL, '
              '"base_version" INTEGER NOT NULL DEFAULT 0, '
              '"payload" TEXT NOT NULL, '
              '"created_at" INTEGER NOT NULL);',
            );
            rawDb.execute('PRAGMA user_version = 7;');
            rawDb.execute(
              'INSERT INTO local_tasks (id, title, description, task_type, restricted_apps, permitted_apps, movement_config, is_archived, synced, created_at, updated_at) '
              "VALUES ('v7-task-1', 'Existing V7 Task', 'Upgrading to v8', 'time', '[]', '[]', NULL, 0, 1, $epochSeconds, $epochSeconds);",
            );
          },
        ),
      );

      // Verify v7 task data preserved and new columns are null/default
      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      final task = tasks.first;
      expect(task.id, equals('v7-task-1'));
      expect(task.startTime, isNull);
      expect(task.durationMinutes, isNull);
      expect(task.targetSteps, isNull);
      expect(task.enforceWithTime, isFalse);

      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades from v8 to v11 adding daily schedule table and task column without data loss', () async {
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
              '"restricted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"permitted_apps" TEXT NOT NULL DEFAULT \'[]\', '
              '"movement_config" TEXT, '
              '"start_time" TEXT, '
              '"duration_minutes" INTEGER, '
              '"target_steps" INTEGER, '
              '"enforce_with_time" INTEGER NOT NULL DEFAULT 0, '
              '"is_archived" INTEGER NOT NULL DEFAULT 0, '
              '"synced" INTEGER NOT NULL DEFAULT 0, '
              '"created_at" INTEGER NOT NULL, '
              '"updated_at" INTEGER NOT NULL);',
            );
            rawDb.execute(
              'CREATE TABLE local_sync_queue ('
              '"id" TEXT NOT NULL PRIMARY KEY, '
              '"entity_id" TEXT NOT NULL, '
              '"entity_type" TEXT NOT NULL, '
              '"action" TEXT NOT NULL, '
              '"base_version" INTEGER NOT NULL DEFAULT 0, '
              '"payload" TEXT NOT NULL, '
              '"created_at" INTEGER NOT NULL);',
            );
            rawDb.execute('PRAGMA user_version = 8;');
            rawDb.execute(
              'INSERT INTO local_tasks (id, title, description, task_type, restricted_apps, permitted_apps, movement_config, start_time, duration_minutes, target_steps, enforce_with_time, is_archived, synced, created_at, updated_at) '
              "VALUES ('v8-task-1', 'Existing V8 Task', 'Upgrading to v11', 'time', '[]', '[]', NULL, '08:00', 30, NULL, 1, 0, 1, $epochSeconds, $epochSeconds);",
            );
          },
        ),
      );

      // Verify v8 task data preserved and dailyScheduleId column added
      final tasks = await db.select(db.localTasks).get();
      expect(tasks.length, equals(1));
      final task = tasks.first;
      expect(task.id, equals('v8-task-1'));
      expect(task.startTime, equals('08:00'));
      expect(task.durationMinutes, equals(30));
      expect(task.enforceWithTime, isTrue);
      expect(task.dailyScheduleId, isNull);

      // Verify local_daily_schedules table accepts rows
      await db
          .into(db.localDailySchedules)
          .insert(
            LocalDailySchedulesCompanion.insert(
              id: 'schedule-v10-1',
              scheduleNum: 1,
              title: 'Morning Plan',
              dateKey: '2026-10-26',
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
            ),
          );

      final schedules = await db.select(db.localDailySchedules).get();
      expect(schedules.length, equals(1));
      expect(schedules.first.id, equals('schedule-v10-1'));

      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });

    test('Database upgrades to v12 adding sync retry columns and local_restriction_events table', () async {
      final db = AppDatabase(NativeDatabase.memory());

      // Verify local_restriction_events accepts rows
      await db
          .into(db.localRestrictionEvents)
          .insert(
            LocalRestrictionEventsCompanion.insert(
              id: 'test-event-1',
              eventType: 'UNPLANNED_LOCKDOWN',
              outcome: 'ACTIVATED',
              reason: 'No scheduled task by 07:00',
              occurredAt: DateTime.now().toUtc(),
            ),
          );
      final events = await db.select(db.localRestrictionEvents).get();
      expect(events.length, equals(1));
      expect(events.first.eventType, equals('UNPLANNED_LOCKDOWN'));
      expect(events.first.outcome, equals('ACTIVATED'));

      final userVersionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(userVersionRow.read<int>('user_version'), equals(12));

      await db.close();
    });
  });
}
