import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/features/enforcement/data/repositories/local_override_repository_impl.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('Phase 2 database optimization', () {
    test(
      'opens a fresh schema with version 13 and all targeted indexes',
      () async {
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 13);

        final rows = await db.customSelect('''
        SELECT name FROM sqlite_master
        WHERE type = 'index' AND name NOT LIKE 'sqlite_autoindex_%'
        ORDER BY name
      ''').get();
        final names = rows.map((row) => row.read<String>('name')).toSet();

        expect(
          names,
          containsAll(<String>{
            'daily_schedules_date_key',
            'tasks_template_id',
            'tasks_daily_schedule_id',
            'schedule_templates_date_key',
            'schedule_templates_task_id',
            'schedule_occurrences_scheduled_date_start',
            'schedule_occurrences_template_date_status',
            'completion_records_occurrence_recorded',
            'override_records_day_created',
            'override_records_status_expiry',
            'sync_queue_status_created',
            'sync_queue_status_entity_created',
          }),
        );
      },
    );

    test('upgrades a version 12 database without losing records', () async {
      final directory = await Directory.systemTemp.createTemp('okoa-phase2-');
      final databaseFile = File('${directory.path}/upgrade.sqlite');
      final legacyDb = AppDatabase(NativeDatabase(databaseFile));
      final now = DateTime.utc(2026, 11, 20, 12);

      await legacyDb
          .into(legacyDb.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: 'preserved-task',
              title: 'Preserved task',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await legacyDb
          .into(legacyDb.localSyncQueue)
          .insert(
            LocalSyncQueueCompanion.insert(
              id: 'preserved-mutation',
              entityId: 'preserved-task',
              entityType: 'task',
              action: 'UPSERT',
              payload: '{}',
              createdAt: now,
            ),
          );

      const indexNames = [
        'daily_schedules_date_key',
        'tasks_template_id',
        'tasks_daily_schedule_id',
        'schedule_templates_date_key',
        'schedule_templates_task_id',
        'schedule_occurrences_scheduled_date_start',
        'schedule_occurrences_template_date_status',
        'completion_records_occurrence_recorded',
        'override_records_day_created',
        'override_records_status_expiry',
        'sync_queue_status_created',
        'sync_queue_status_entity_created',
      ];
      for (final indexName in indexNames) {
        await legacyDb.customStatement('DROP INDEX $indexName');
      }
      await legacyDb.customStatement('PRAGMA user_version = 12');
      await legacyDb.close();

      final upgradedDb = AppDatabase(NativeDatabase(databaseFile));
      addTearDown(() async {
        await upgradedDb.close();
        await directory.delete(recursive: true);
      });

      final version = await upgradedDb
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data['user_version'], 13);
      final preservedTask = await (upgradedDb.select(
        upgradedDb.localTasks,
      )..where((table) => table.id.equals('preserved-task'))).getSingle();
      expect(preservedTask.title, 'Preserved task');
      final preservedMutation = await (upgradedDb.select(
        upgradedDb.localSyncQueue,
      )..where((table) => table.id.equals('preserved-mutation'))).getSingle();
      expect(preservedMutation.entityId, 'preserved-task');
      final indexes = await upgradedDb.customSelect('''
        SELECT name FROM sqlite_master
        WHERE type = 'index' AND name = 'sync_queue_status_created'
      ''').get();
      expect(indexes, hasLength(1));
    });

    test('schedule count uses the legacy fallback semantics without row materialization', () async {
      final repository = LocalScheduleRepositoryImpl(db);
      expect(await repository.getAllTimeScheduleCount(), 0);

      final now = DateTime.utc(2026, 11, 20, 12);
      await db
          .into(db.localScheduleTemplates)
          .insert(
            LocalScheduleTemplatesCompanion.insert(
              id: 'template-1',
              dateKey: const Value(null),
              startTime: '08:00',
              endTime: '09:00',
              recurrenceRules: '[]',
              timezonePolicy: 'UTC',
            ),
          );
      expect(await repository.getAllTimeScheduleCount(), 1);

      await db
          .into(db.localScheduleTemplates)
          .insert(
            LocalScheduleTemplatesCompanion.insert(
              id: 'template-2',
              dateKey: const Value(null),
              startTime: '10:00',
              endTime: '11:00',
              recurrenceRules: '[]',
              timezonePolicy: 'UTC',
            ),
          );
      expect(await repository.getAllTimeScheduleCount(), 2);

      await (db.update(
        db.localScheduleTemplates,
      )..where((table) => table.id.equals('template-1'))).write(
        const LocalScheduleTemplatesCompanion(dateKey: Value('2026-11-20')),
      );
      expect(await repository.getAllTimeScheduleCount(), 1);

      await db
          .into(db.localDailySchedules)
          .insert(
            LocalDailySchedulesCompanion.insert(
              id: 'daily-1',
              scheduleNum: 1,
              title: 'Schedule 1',
              dateKey: '2026-11-20',
              createdAt: now,
              updatedAt: now,
            ),
          );
      expect(await repository.getAllTimeScheduleCount(), 1);

      await (db.delete(
        db.localDailySchedules,
      )..where((table) => table.id.equals('daily-1'))).go();
      expect(await repository.getAllTimeScheduleCount(), 1);
    });

    test(
      'override quota count filters emergency records and reflects deletion',
      () async {
        final now = DateTime.utc(2026, 11, 20, 12);
        for (final record in [
          ('ordinary-1', false),
          ('ordinary-2', false),
          ('emergency-1', true),
        ]) {
          await db
              .into(db.localOverrideRecords)
              .insert(
                LocalOverrideRecordsCompanion.insert(
                  id: record.$1,
                  createdAt: now.subtract(const Duration(hours: 1)),
                  expiresAt: now.subtract(const Duration(minutes: 1)),
                  localDayKey: '2026-11-20',
                  status: const Value('expired'),
                  isEmergency: Value(record.$2),
                ),
              );
        }

        final repository = LocalOverrideRepositoryImpl(db);
        await expectLater(
          repository.createOverride(
            localDayKey: '2026-11-20',
            reason: 'third ordinary attempt',
            currentTime: now,
          ),
          throwsA(isA<ValidationFailure>()),
        );

        await (db.delete(
          db.localOverrideRecords,
        )..where((table) => table.id.equals('ordinary-1'))).go();
        final created = await repository.createOverride(
          localDayKey: '2026-11-20',
          reason: 'replacement ordinary attempt',
          currentTime: now,
        );
        expect(created.isEmergency, isFalse);
      },
    );
  });
}
