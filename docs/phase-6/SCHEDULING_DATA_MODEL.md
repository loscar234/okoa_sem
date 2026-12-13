# Phase 6: Task and Schedule Relational Data Model

## Overview

This specification establishes the relational schema, domain mappings, and persistence design rules for OKOA SEM's task scheduling, recurrence, and session tracking engine.

The architecture enforces strict separation between high-level task definitions, recurring template rules, concrete date-specific occurrences, and final completion resolutions.

---

## 1. Entity-Relationship Architecture

```
+-----------------------------------+
|            LocalTasks             |
|-----------------------------------|
| id: TEXT [PK]                     |
| title: TEXT                       |
| description: TEXT                 |
| taskType: TEXT                    |
| isArchived: BOOL (soft-delete)    |
| synced: BOOL                      |
| createdAt: DATETIME (UTC)         |
| updatedAt: DATETIME (UTC)         |
+-----------------+-----------------+
                  |
                  | 1:N (Foreign Key: taskId)
                  v
+-----------------------------------+
|      LocalScheduleTemplates       |
|-----------------------------------|
| id: TEXT [PK]                     |
| taskId: TEXT [FK -> LocalTasks]   |
| startTime: TEXT (HH:mm)           |
| endTime: TEXT (HH:mm)             |
| recurrenceRules: TEXT (JSON ints) |
| timezonePolicy: TEXT (IANA TZ)    |
+-----------------+-----------------+
                  |
                  | 1:N (Foreign Key: templateId)
                  v
+-----------------------------------+
|     LocalScheduleOccurrences      |
|-----------------------------------|
| id: TEXT [PK]                     |
| templateId: TEXT [FK -> Template] |
| scheduledDate: DATETIME (UTC)     |
| actualStartTime: DATETIME? (UTC)  |
| actualEndTime: DATETIME? (UTC)    |
| status: TEXT ('pending', etc.)    |
+-----------------+-----------------+
                  |
                  | 1:N (Foreign Key: occurrenceId)
                  v
+-----------------------------------+
|      LocalCompletionRecords       |
|-----------------------------------|
| id: TEXT [PK]                     |
| occurrenceId: TEXT [FK -> Occ.]   |
| status: TEXT ('completed', etc.)  |
| isVerifiedBySystem: BOOL          |
| recordedAt: DATETIME (UTC)        |
+-----------------------------------+
```

---

## 2. Core Entities & Tables

### 2.1 Task Entity (`LocalTasks`)
Represents the parent subject or objective (e.g., "Operating Systems Revision", "Mathematics Focus Session").
- **Pure Domain Model**: `TaskEntity` ([`apps/mobile/lib/features/tasks/domain/entities/task_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/task_entity.dart))
- **Drift Table**: `LocalTasks` in `AppDatabase` (schema version 3)
- **Soft Deletion (`isArchived`)**:
  Destructive deletion (`DELETE FROM local_tasks`) is strictly avoided in favor of the `isArchived = true` flag. This preserves historical analytics, past completion records, and audit logs without breaking foreign key referential integrity.

### 2.2 Schedule Template Entity (`LocalScheduleTemplates`)
Encapsulates abstract recurrence definitions and time windows.
- **Pure Domain Model**: `ScheduleTemplateEntity` ([`apps/mobile/lib/features/schedules/domain/entities/schedule_template_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_template_entity.dart))
- **Drift Table**: `LocalScheduleTemplates`
- **Fields**:
  - `id`: Stable UUIDv4 identifier.
  - `taskId`: References `LocalTasks.id`.
  - `startTime`: 24-hour start time string (e.g. `'08:00'`).
  - `endTime`: 24-hour end time string (e.g. `'10:00'`).
  - `recurrenceRules`: Serialized JSON array of ISO-8601 day-of-week integers (e.g. `[1, 2, 3, 4, 5]` for Monday–Friday).
  - `timezonePolicy`: Standard IANA timezone string (e.g. `'Africa/Nairobi'` or `'UTC'`) used for localizing time calculations.

### 2.3 Schedule Occurrence Entity (`LocalScheduleOccurrences`)
Represents a concrete, materialized event instance on a specific calendar date generated from a `ScheduleTemplateEntity`.
- **Pure Domain Model**: `ScheduleOccurrenceEntity` ([`apps/mobile/lib/features/schedules/domain/entities/schedule_occurrence_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_occurrence_entity.dart))
- **Drift Table**: `LocalScheduleOccurrences`
- **Fields**:
  - `id`: Stable UUIDv4 identifier.
  - `templateId`: References `LocalScheduleTemplates.id`.
  - `scheduledDate`: Midnight UTC timestamp representing the calendar date.
  - `actualStartTime`: Nullable UTC timestamp recorded when the user starts the session.
  - `actualEndTime`: Nullable UTC timestamp recorded when the session ends.
  - `status`: String state indicator (`'pending'`, `'active'`, `'completed'`, `'missed'`, `'skipped'`).

### 2.4 Completion Record Entity (`LocalCompletionRecords`)
Captures the final outcome and verification metrics for a specific occurrence.
- **Pure Domain Model**: `CompletionRecordEntity` ([`apps/mobile/lib/features/tasks/domain/entities/completion_record_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/completion_record_entity.dart))
- **Drift Table**: `LocalCompletionRecords`
- **Fields**:
  - `id`: Stable UUIDv4 identifier.
  - `occurrenceId`: References `LocalScheduleOccurrences.id`.
  - `status`: Final resolution (`'completed'`, `'missed'`, `'skipped'`, `'cancelled'`).
  - `isVerifiedBySystem`: Boolean flag indicating whether background telemetry verified compliance.
  - `recordedAt`: UTC timestamp of when resolution occurred.

---

## 3. Design Rules & Enforcements

1. **Stable UUIDs as Primary Keys**:
   Every record carries a cryptographically random UUIDv4 string. This guarantees collision-free local generation, enabling offline-first operations without database sequence contention or server round-trips.

2. **Universal UTC Timestamp Storage**:
   All timestamps (`createdAt`, `updatedAt`, `scheduledDate`, `actualStartTime`, `actualEndTime`, `recordedAt`) are stored strictly in UTC. Serialization forces UTC formatting (`.toUtc()`).

3. **Explicit Timezone Policy Preservation**:
   Because recurring events ("Every Monday at 08:00") are tied to local wall-clock time rather than absolute UTC moments, `ScheduleTemplateEntity` persists the user's `timezonePolicy`. The recurrence engine uses this policy when expanding occurrences across daylight saving or timezone shifts.

4. **Decoupling of Templates and Occurrences**:
   Recurrence rules are decoupled from individual instances. Modifying a template alters future occurrence generation without retroactively invalidating historical occurrences or past completion records.

5. **Foreign Key Integrity**:
   Foreign key relationships (`LocalTasks` -> `LocalScheduleTemplates` -> `LocalScheduleOccurrences` -> `LocalCompletionRecords`) are actively enforced by SQLite via `PRAGMA foreign_keys = ON;`.

---

## 4. Drift Schema Evolution & Migrations

The database migration strategy in [`apps/mobile/lib/core/database/app_database.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart) manages schema versioning sequentially:

```dart
@override
int get schemaVersion => 3;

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
  },
  beforeOpen: (OpeningDetails details) async {
    await customStatement('PRAGMA foreign_keys = ON');
  },
);
```

Automated migration tests in [`apps/mobile/test/core/database/migration_test.dart`](file:///c:/Project/okoa_sem/apps/mobile/test/core/database/migration_test.dart) verify non-destructive upgrades from both `v1 -> v3` and `v2 -> v3`.

---

## 5. Bidirectional Data Mappers

The data layer uses type-safe extension methods to map between pure domain entities and Drift tables:

1. **`TaskMapper`** ([`apps/mobile/lib/features/tasks/data/mappers/task_mapper.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/data/mappers/task_mapper.dart))
   - `TaskEntity.toCompanion()`
   - `LocalTask.toDomain()`

2. **`ScheduleTemplateMapper`** ([`apps/mobile/lib/features/schedules/data/mappers/schedule_template_mapper.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/data/mappers/schedule_template_mapper.dart))
   - `ScheduleTemplateEntity.toCompanion()` (encodes `recurrenceRules` to JSON string)
   - `LocalScheduleTemplate.toDomain()` (decodes JSON string to `List<int>`)

3. **`ScheduleOccurrenceMapper`** ([`apps/mobile/lib/features/schedules/data/mappers/schedule_occurrence_mapper.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/data/mappers/schedule_occurrence_mapper.dart))
   - `ScheduleOccurrenceEntity.toCompanion()` (maps nullable timestamps with Drift `Value`)
   - `LocalScheduleOccurrence.toDomain()`

4. **`CompletionRecordMapper`** ([`apps/mobile/lib/features/tasks/data/mappers/completion_record_mapper.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/data/mappers/completion_record_mapper.dart))
   - `CompletionRecordEntity.toCompanion()`
   - `LocalCompletionRecord.toDomain()`

## 6. Safe Legacy Timezone Backfill

The API stores timezone identifiers as nullable values so legacy schedules whose
creation timezone is unknown remain explicitly unknown. Do not populate missing
values from the API host, the current device, a present-day IP/geographic lookup,
or a presumed country, and do not rewrite existing UTC timestamps.

If a future backfill is needed:

1. Prepare a read-only candidate report that lists each NULL template, its
   occurrences, the proposed IANA identifier, and the historical source that
   establishes the schedule's original timezone.
2. Accept only trustworthy, schedule-specific evidence recorded at creation
   (for example, an immutable client event containing a validated IANA ID).
   A current device setting or a timestamp offset alone is not sufficient.
3. Have the candidate report independently reviewed. Leave all ambiguous
   templates and occurrences NULL.
4. Apply an idempotent, NULL-only update in a separately authorized database
   change, recording the evidence/provenance and before/after counts. Never
   update actual timestamps or assign a default.
5. Verify the changed IDs against the approved report and confirm all
   unapproved/ambiguous rows remain NULL.
