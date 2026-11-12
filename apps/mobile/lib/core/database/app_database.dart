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

  // Bumping schema to version 12 for offline sync queue resilience and restriction events
  @override
  int get schemaVersion => 12;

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
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
