# OKOA SEM — Phase 3: Local Relational Database Setup (Drift & SQLite)

**Date:** October 18, 2026  
**Status:** Approved & Configured  
**Engine:** Drift (v2.35+) with SQLite (`sqlite3_flutter_libs`)  
**Target:** Flutter 3.47+ / Android 15 (API 35)  

---

## 1. Engine Selection: Drift & SQLite

Based on the architectural findings in Phase 3 Task 1 and Task 2, **Drift** was selected as the local persistence engine for OKOA SEM over alternatives (such as raw `sqflite`, `hive`, or `isar`) for the following reasons:

1. **Type Safety & Compile-Time Checks:** Drift statically generates Dart query classes, companion builders, and result mappers directly from table definitions. SQL syntax and column mapping errors are caught at compile time.
2. **ACID Transactions for Commitment Contracts:** OKOA SEM handles critical state transitions (such as active enforcement locks, scheduled time blocks, and peer-to-peer contract penalties). SQLite's ACID transaction guarantees protect against corrupt or partial state writes during unexpected app termination or device battery death.
3. **Reactive Query Streams:** Drift natively provides auto-updating Dart streams (`watch()`) over SQL queries, enabling the presentation layer to reactively re-render whenever underlying tasks or preferences are updated.
4. **Android 15 & Background Engine Support:** Paired with `sqlite3_flutter_libs`, Drift bundles modern SQLite binaries that execute reliably across all Android architectures (ARM64, x86_64) and operate cleanly inside background Kotlin isolates and workers.

---

## 2. Initial Schema Architecture (Version 1)

The initial schema definition is located at [`apps/mobile/lib/core/database/app_database.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart). It defines two foundational tables for Phase 3:

### 2.1 `AppPreferences` Table
A persistent key-value configuration store in SQLite, utilized for global application settings, hardware permission states, and active enforcement flags.

```dart
class AppPreferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
```

* **Columns:**
  - `key` (Text, Primary Key): Unique preference identifier (e.g., `'enforcement_mode'`, `'step_goal_daily'`).
  - `value` (Text): Serialized preference value or JSON string.

### 2.2 `LocalTasks` Table
Stores persisted task records supporting offline-first scheduling, execution, and verification.

```dart
class LocalTasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 255)();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
```

* **Columns:**
  - `id` (Integer, Primary Key, Auto-increment): Unique local task identifier.
  - `title` (Text, min 1, max 255 characters): Task description or name.
  - `isActive` (Boolean, default `false`): Tracks whether the task is actively being enforced or executed.
  - `createdAt` (DateTime, default current timestamp): Timestamp of task registration.

---

## 3. Database Initialization & Platform Connection

Cross-platform database initialization utilizes `path_provider` to locate the application documents directory on the target device:

```dart
LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'okoa_sem.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
```

* **Background Threading:** `NativeDatabase.createInBackground(file)` executes SQLite I/O on a dedicated background isolate, ensuring database operations never block the Flutter UI thread.
* **In-Memory Testing Support:** The constructor accepts an optional `QueryExecutor? e`, enabling pure in-memory test databases via `NativeDatabase.memory()`.

---

## 4. Schema Migration Strategy

The database maintains a formal `schemaVersion` starting at `1`. Future version migrations will follow incremental, forward-only schema upgrades managed via Drift's `MigrationStrategy`:

```dart
@override
int get schemaVersion => 1;

@override
MigrationStrategy get migration => MigrationStrategy(
  onCreate: (Migrator m) async {
    await m.createAll();
  },
  onUpgrade: (Migrator m, int from, int to) async {
    // Incremental step-by-step schema migrations:
    // if (from < 2) {
    //   await m.addColumn(localTasks, localTasks.dueDate);
    //   await m.createTable(scheduleBlocks);
    // }
  },
);
```

### Migration Guidelines:
1. **Never alter existing columns destructively** without writing migration transformations.
2. **Always increment `schemaVersion` by 1** when altering tables, adding indexes, or introducing new entities.
3. **Verify with Drift schema tests** prior to releasing database changes to production.

---

## 5. Repository Abstraction (`LocalTaskRepository`)

Located at [`apps/mobile/lib/features/tasks/data/local_task_repository.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/data/local_task_repository.dart), the repository wraps Drift database operations with explicit error handling:

* **Create (`createTask`):** Inserts a new task and returns the auto-generated `id`. Validates that `title` is not empty.
* **Read (`getTaskById` & `getAllTasks`):** Fetches single tasks or ordered collections. Throws `TaskNotFoundException` if an ID does not exist.
* **Update (`updateTask`):** Validates existence and updates mutable fields.
* **Delete (`deleteTask`):** Removes the record; throws `TaskNotFoundException` if the record was already absent.
* **Error Handling:** Errors are captured and rethrown as domain exceptions (`DatabaseException`, `TaskNotFoundException`), preventing unhandled raw SQLite crashes.

---

## 6. Code Generation Instructions

Whenever table schemas in `app_database.dart` are created or modified, execute the Drift code generator:

```bash
cd apps/mobile
dart run build_runner build --delete-conflicting-outputs
```

To continuously watch for schema edits during active development:
```bash
cd apps/mobile
dart run build_runner watch --delete-conflicting-outputs
```

---

## 7. Verification & Automated Tests

Automated tests are located in [`apps/mobile/test/database_test.dart`](file:///c:/Project/okoa_sem/apps/mobile/test/database_test.dart) and verify:
1. Successful database initialization and table availability in memory.
2. Full CRUD cycle (Create, Read, Update, Delete) against `LocalTasks`.
3. Error handling: Empty task creation, queries for non-existent IDs, and invalid updates correctly throw `DatabaseException` or `TaskNotFoundException`.

Execute tests via:
```bash
cd apps/mobile
flutter test test/database_test.dart
```
