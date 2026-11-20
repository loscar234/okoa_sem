import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Key-value storage table for persisted application configurations and states.
class AppPreferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// NEW: Parent schedule for a specific day enforcing daily planning.
@TableIndex(name: 'daily_schedules_date_key', columns: {#dateKey})
class LocalDailySchedules extends Table {
  TextColumn get id => text()();
  IntColumn get scheduleNum => integer()();
  TextColumn get title => text()();
  TextColumn get dateKey => text()(); // e.g. '2026-10-26'
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Persistent local task entities supporting offline-first scheduling and tracking.
@TableIndex(name: 'tasks_template_id', columns: {#templateId})
@TableIndex(name: 'tasks_daily_schedule_id', columns: {#dailyScheduleId})
class LocalTasks extends Table {
  TextColumn get id => text()();

  // Foreign key linking a task to its parent schedule template (Folder)
  TextColumn get templateId =>
      text().nullable().references(LocalScheduleTemplates, #id)();

  // NEW: Foreign key linking a task to its daily parent schedule
  TextColumn get dailyScheduleId =>
      text().nullable().references(LocalDailySchedules, #id)();

  TextColumn get title => text().withLength(min: 1, max: 255)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get taskType => text().withDefault(const Constant('time'))();
  TextColumn get restrictedApps => text().withDefault(const Constant('[]'))();
  TextColumn get permittedApps => text().withDefault(const Constant('[]'))();
  TextColumn get movementConfig => text().nullable()();
  TextColumn get startTime => text().nullable()();
  IntColumn get durationMinutes => integer().nullable()();
  IntColumn get targetSteps => integer().nullable()();
  BoolColumn get enforceWithTime =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  IntColumn get overrideCount => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('PENDING'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK (length(title) > 0)'];
}

/// Tracks manual overrides or exemptions applied to scheduled tasks.
class LocalOverrides extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().references(LocalTasks, #id)();
  TextColumn get reason => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Recurring schedule templates defining recurrence rules and active time windows for tasks.
@TableIndex(name: 'schedule_templates_date_key', columns: {#dateKey})
@TableIndex(name: 'schedule_templates_task_id', columns: {#taskId})
class LocalScheduleTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get dateKey => text().nullable()();
  TextColumn get taskId => text().nullable()();
  TextColumn get startTime => text()();
  TextColumn get endTime => text()();
  TextColumn get recurrenceRules => text()(); // JSON array of ints
  TextColumn get timezonePolicy => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Concrete date-specific scheduled task occurrences generated from templates.
@TableIndex(
  name: 'schedule_occurrences_scheduled_date_start',
  columns: {#scheduledDate, #actualStartTime},
)
@TableIndex(
  name: 'schedule_occurrences_template_date_status',
  columns: {#templateId, #scheduledDate, #status},
)
class LocalScheduleOccurrences extends Table {
  TextColumn get id => text()();
  TextColumn get templateId => text().references(LocalScheduleTemplates, #id)();
  DateTimeColumn get scheduledDate => dateTime()();
  DateTimeColumn get actualStartTime => dateTime().nullable()();
  DateTimeColumn get actualEndTime => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('pending'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Final resolution and verification records for scheduled occurrences.
@TableIndex(
  name: 'completion_records_occurrence_recorded',
  columns: {#occurrenceId, #recordedAt},
)
class LocalCompletionRecords extends Table {
  TextColumn get id => text()();
  TextColumn get occurrenceId =>
      text().references(LocalScheduleOccurrences, #id)();
  TextColumn get status => text()();
  BoolColumn get isVerifiedBySystem =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get recordedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Tracks active, expired, and historical temporary enforcement overrides and emergency break-glass sessions.
@TableIndex(
  name: 'override_records_day_created',
  columns: {#localDayKey, #createdAt},
)
@TableIndex(
  name: 'override_records_status_expiry',
  columns: {#status, #expiresAt},
)
class LocalOverrideRecords extends Table {
  TextColumn get id => text()();
  TextColumn get occurrenceId => text().nullable()();
  TextColumn get taskId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime()();
  TextColumn get localDayKey => text()(); // e.g. '2026-10-20'
  TextColumn get status => text().withDefault(
    const Constant('active'),
  )(); // 'active', 'expired', 'cancelled'
  BoolColumn get isEmergency => boolean().withDefault(const Constant(false))();
  TextColumn get reason => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Tracks mutations queued for synchronization with the cloud backend.
@TableIndex(name: 'sync_queue_status_created', columns: {#status, #createdAt})
@TableIndex(
  name: 'sync_queue_status_entity_created',
  columns: {#status, #entityId, #createdAt},
)
class LocalSyncQueue extends Table {
  TextColumn get id => text()(); // UUID PK
  TextColumn get entityId => text()();
  TextColumn get entityType => text()();
  TextColumn get action => text()(); // 'UPSERT' or 'DELETE'
  IntColumn get baseVersion => integer().withDefault(const Constant(0))();
  TextColumn get payload => text()(); // JSON payload
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastAttemptAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  TextColumn get status => text().withDefault(
    const Constant('PENDING'),
  )(); // 'PENDING', 'SYNCING', 'FAILED'
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Anonymized focus & restriction events logged locally for audit & sync.
class LocalRestrictionEvents extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().nullable()();
  TextColumn get occurrenceId => text().nullable()();
  TextColumn get eventType =>
      text()(); // 'TASK_BLOCK', 'MOVEMENT_GATE', 'UNPLANNED_LOCKDOWN'
  TextColumn get outcome =>
      text()(); // 'ACTIVATED', 'RELEASED', 'OVERRIDDEN', 'EXPIRED'
  TextColumn get reason => text()();
  IntColumn get restrictedCount => integer().withDefault(const Constant(0))();
  TextColumn get localDayKey => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'okoa_sem.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

@DriftDatabase(
  tables: [
    AppPreferences,
    LocalDailySchedules, // NEW
    LocalTasks,
    LocalOverrides,
    LocalScheduleTemplates,
    LocalScheduleOccurrences,
    LocalCompletionRecords,
    LocalOverrideRecords,
    LocalSyncQueue,
    LocalRestrictionEvents,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  // Bumping schema to version 13 for evidence-backed query indexes.
  @override
  int get schemaVersion => 13;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.addColumn(localTasks, localTasks.synced);
        await m.createTable(localOverrides);
      }
      if (from < 3) {
        await m.createTable(localScheduleTemplates);
        await m.createTable(localScheduleOccurrences);
        await m.createTable(localCompletionRecords);
      }
      if (from < 4) {
        await m.addColumn(localTasks, localTasks.restrictedApps);
        await m.addColumn(localTasks, localTasks.permittedApps);
      }
      if (from < 5) {
        await m.addColumn(localTasks, localTasks.movementConfig);
      }
      if (from < 6) {
        await m.createTable(localOverrideRecords);
      }
      if (from < 7) {
        await m.createTable(localSyncQueue);
      }
      if (from < 8) {
        await m.addColumn(localTasks, localTasks.startTime);
        await m.addColumn(localTasks, localTasks.durationMinutes);
        await m.addColumn(localTasks, localTasks.targetSteps);
        await m.addColumn(localTasks, localTasks.enforceWithTime);
      }
      // NEW MIGRATION FOR V9
      if (from < 9) {
        await m.createTable(localDailySchedules);
        await m.addColumn(localTasks, localTasks.dailyScheduleId);
      }
      if (from < 10) {
        await m.addColumn(localTasks, localTasks.templateId);
      }
      if (from < 11) {
        await m.addColumn(localTasks, localTasks.overrideCount);
        await m.addColumn(localTasks, localTasks.status);
      }
      if (from < 12) {
        if (from >= 7) {
          await m.addColumn(localSyncQueue, localSyncQueue.retryCount);
          await m.addColumn(localSyncQueue, localSyncQueue.lastAttemptAt);
          await m.addColumn(localSyncQueue, localSyncQueue.lastError);
          await m.addColumn(localSyncQueue, localSyncQueue.status);
        }
        await m.createTable(localRestrictionEvents);
      }
      if (from < 13) {
        final existingTables = (await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get()).map((row) => row.read<String>('name')).toSet();

        Future<void> createIndexIfTableExists(
          String table,
          String statement,
        ) async {
          if (existingTables.contains(table)) {
            await customStatement(statement);
          }
        }

        await createIndexIfTableExists(
          'local_daily_schedules',
          'CREATE INDEX IF NOT EXISTS daily_schedules_date_key '
              'ON local_daily_schedules (date_key)',
        );
        await createIndexIfTableExists(
          'local_tasks',
          'CREATE INDEX IF NOT EXISTS tasks_template_id '
              'ON local_tasks (template_id)',
        );
        await createIndexIfTableExists(
          'local_tasks',
          'CREATE INDEX IF NOT EXISTS tasks_daily_schedule_id '
              'ON local_tasks (daily_schedule_id)',
        );
        await createIndexIfTableExists(
          'local_schedule_templates',
          'CREATE INDEX IF NOT EXISTS schedule_templates_date_key '
              'ON local_schedule_templates (date_key)',
        );
        await createIndexIfTableExists(
          'local_schedule_templates',
          'CREATE INDEX IF NOT EXISTS schedule_templates_task_id '
              'ON local_schedule_templates (task_id)',
        );
        await createIndexIfTableExists(
          'local_schedule_occurrences',
          'CREATE INDEX IF NOT EXISTS schedule_occurrences_scheduled_date_start '
              'ON local_schedule_occurrences (scheduled_date, actual_start_time)',
        );
        await createIndexIfTableExists(
          'local_schedule_occurrences',
          'CREATE INDEX IF NOT EXISTS schedule_occurrences_template_date_status '
              'ON local_schedule_occurrences (template_id, scheduled_date, status)',
        );
        await createIndexIfTableExists(
          'local_completion_records',
          'CREATE INDEX IF NOT EXISTS completion_records_occurrence_recorded '
              'ON local_completion_records (occurrence_id, recorded_at)',
        );
        await createIndexIfTableExists(
          'local_override_records',
          'CREATE INDEX IF NOT EXISTS override_records_day_created '
              'ON local_override_records (local_day_key, created_at)',
        );
        await createIndexIfTableExists(
          'local_override_records',
          'CREATE INDEX IF NOT EXISTS override_records_status_expiry '
              'ON local_override_records (status, expires_at)',
        );
        await createIndexIfTableExists(
          'local_sync_queue',
          'CREATE INDEX IF NOT EXISTS sync_queue_status_created '
              'ON local_sync_queue (status, created_at)',
        );
        await createIndexIfTableExists(
          'local_sync_queue',
          'CREATE INDEX IF NOT EXISTS sync_queue_status_entity_created '
              'ON local_sync_queue (status, entity_id, created_at)',
        );
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
