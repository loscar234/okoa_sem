# Phase 6: Scheduling Foundations Architectural Audit

## Executive Summary

This document performs an exhaustive audit of the existing codebase to catalog all scheduling-related foundations implemented during Phases 1–5, identify database and architectural gaps, and define the prerequisite roadmap for **Phase 6: Task Scheduling, Recurrence, and Calendar Views**.

---

## 1. Audit Methodology & Scope

The audit inspected the actual state of the repository on branch `main` at commit `dd6eab3`:
- **Domain Layer**: Inspected `apps/mobile/lib/features/tasks/domain/entities/` and `apps/mobile/lib/features/schedules/domain/entities/`.
- **Data & Storage Layer**: Inspected `apps/mobile/lib/core/database/app_database.dart`, migration strategies, and existing repositories.
- **State Management & Providers**: Inspected `apps/mobile/lib/core/providers/` and `apps/mobile/lib/features/tasks/presentation/controllers/`.
- **Presentation Layer**: Inspected `apps/mobile/lib/main.dart`, `apps/mobile/lib/app/router/app_router.dart`, and shared design system widgets (`apps/mobile/lib/shared/`).

---

## 2. Existing Foundations (Phases 1–5 Assets)

The project possesses a robust, Clean Architecture foundation upon which the scheduling engine will be constructed.

### 2.1 Domain Layer: 3-Tier Entity Model
Implemented during Phase 3 and verified with 100% test coverage in `test/domain_models_test.dart`:

1. **`TaskEntity`** ([`apps/mobile/lib/features/tasks/domain/entities/task_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/task_entity.dart)):
   - Represents the high-level schedulable item or subject.
   - Fields: `id` (UUID), `title` (non-empty string), `description`, `taskType` (`TaskType`: `time`, `application`, `movement`), `isArchived` (boolean), `createdAt` (UTC), `updatedAt` (UTC).
   - Features: Value equality, immutable `copyWith()`, `toMap()`, `fromMap()`.

2. **`ScheduleTemplateEntity`** ([`apps/mobile/lib/features/schedules/domain/entities/schedule_template_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_template_entity.dart)):
   - Defines recurring scheduling rules attached to a parent `TaskEntity`.
   - Fields:
     - `id` (UUID): Unique identifier of the template.
     - `taskId` (UUID): Reference to parent `TaskEntity.id`.
     - `startTime` (`String`, e.g. `'08:00'`): 24-hour format start time.
     - `endTime` (`String`, e.g. `'10:00'`): 24-hour format end time.
     - `recurrenceRules` (`List<int>`): Standard ISO-8601 day-of-week indices (1 = Monday, ..., 7 = Sunday).
     - `timezonePolicy` (`String`, e.g. `'Africa/Nairobi'`): IANA timezone identifier.
   - Features: Deep list comparison helper (`_listEquals`), immutable `copyWith()`, serialization with preserved types.

3. **`ScheduleOccurrenceEntity`** ([`apps/mobile/lib/features/schedules/domain/entities/schedule_occurrence_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_occurrence_entity.dart)):
   - Represents a concrete, date-specific instance generated from a template.
   - Fields:
     - `id` (UUID): Unique occurrence identifier.
     - `templateId` (UUID): Reference to parent `ScheduleTemplateEntity.id`.
     - `scheduledDate` (`DateTime`, UTC midnight): The calendar date of the occurrence.
     - `actualStartTime` (`DateTime?`, nullable UTC): Recorded start time when the user enters the session.
     - `actualEndTime` (`DateTime?`, nullable UTC): Recorded end time when the session finishes.
   - Features: UTC serialization, nullable timestamp handling, immutable `copyWith()`.

4. **`CompletionRecordEntity`** ([`apps/mobile/lib/features/tasks/domain/entities/completion_record_entity.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/completion_record_entity.dart)):
   - Records final verification and resolution of a completed or missed occurrence.
   - Fields: `id`, `occurrenceId`, `status` (`CompletionStatus`: `completed`, `missed`, `skipped`, `cancelled`), `isVerifiedBySystem`, `recordedAt`.

### 2.2 Data Layer & Database Infrastructure
- **Drift SQLite Engine** ([`apps/mobile/lib/core/database/app_database.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart)):
  - Built with `NativeDatabase.createInBackground` for asynchronous background thread I/O.
  - Foreign key constraints strictly enforced via `PRAGMA foreign_keys = ON;` in `beforeOpen`.
  - Deterministic migration strategy framework (`MigrationStrategy(onCreate: ..., onUpgrade: ...)`).
  - Current schema version: `2`.
  - Active tables:
    - `LocalTasks`: Primary task definitions.
    - `AppPreferences`: Key-value configuration storage.
    - `LocalOverrides`: Manual exemptions referencing `LocalTasks.id`.
- **Existing Repositories**:
  - `TaskRepository` & `LocalTaskRepositoryImpl`: Full CRUD support, ordering, and transaction guarantees (`createTaskWithOverride`).
  - `PreferencesRepository` & `PreferencesRepositoryImpl`: Supports application preferences and onboarding flags.

### 2.3 State Management & UI Component Foundation
- **Riverpod State Management**:
  - `TaskListController` (`AsyncNotifier<List<TaskEntity>>`) demonstrates proper `AsyncValue` lifecycle handling (Loading, Data, Error).
  - Centralized dependency injection via `repository_providers.dart`.
- **Spatial Dark Design System (Phase 4)**:
  - Theme architecture: `AppColors`, `AppTypography`, `AppSpacing`, `AppTheme.darkTheme()`.
  - Reusable components: `AppButton`, `AppCard`, `AppTextField`, `StatusIndicator`, `SectionHeading`, `AppStateViews` (`AppLoadingState`, `AppErrorState`, `AppEmptyState`), `ResponsiveLayout`, `KeyboardDismissWrapper`.
- **Declarative Router (Phase 5)**:
  - `GoRouter` setup in `app_router.dart` with reactive guards for onboarding and authentication.

---

## 3. Database Gaps

While the domain entities were defined in Phase 3, the underlying database tables and data mappers for schedules **do not yet exist** in Drift.

| Component | Current State | Required Phase 6 Implementation |
| :--- | :--- | :--- |
| **`LocalScheduleTemplates` Table** | **Missing** | Create Drift table with columns: `id`, `taskId` (FK -> `LocalTasks.id` with CASCADE), `startTime`, `endTime`, `recurrenceRules` (Text/JSON), `timezonePolicy`, `createdAt`, `updatedAt`. |
| **`LocalScheduleOccurrences` Table** | **Missing** | Create Drift table with columns: `id`, `templateId` (FK -> `LocalScheduleTemplates.id` with CASCADE), `scheduledDate` (DateTime), `actualStartTime` (DateTime, nullable), `actualEndTime` (DateTime, nullable), `createdAt`. |
| **`LocalCompletionRecords` Table** | **Missing** | Create Drift table with columns: `id`, `occurrenceId` (FK -> `LocalScheduleOccurrences.id`), `status`, `isVerifiedBySystem`, `recordedAt`. |
| **Drift Schema Migration** | **Version 2** | Increment `schemaVersion` to `3`. Implement `onUpgrade: (Migrator m, int from, int to)` to execute `m.createTable()` for new tables. Update migration tests. |
| **Data Mappers** | **Missing** | Implement `ScheduleTemplateMapper` and `ScheduleOccurrenceMapper` to bridge Drift data classes/companions to `ScheduleTemplateEntity` and `ScheduleOccurrenceEntity`. |

---

## 4. Repository & Domain Logic Gaps

The `apps/mobile/lib/features/schedules/` directory currently contains only domain entities; no repository interfaces, implementations, or recurrence business logic exist.

### 4.1 Missing Repository Contract & Implementation
- **`ScheduleRepository` (`domain/repositories/schedule_repository.dart`)**:
  - Needs abstract methods:
    - `Future<void> createTemplate(ScheduleTemplateEntity template);`
    - `Future<ScheduleTemplateEntity> getTemplateById(String id);`
    - `Future<List<ScheduleTemplateEntity>> getTemplatesForTask(String taskId);`
    - `Future<List<ScheduleTemplateEntity>> getAllTemplates();`
    - `Future<void> updateTemplate(ScheduleTemplateEntity template);`
    - `Future<void> deleteTemplate(String id);`
    - `Future<void> insertOccurrences(List<ScheduleOccurrenceEntity> occurrences);`
    - `Future<List<ScheduleOccurrenceEntity>> getOccurrencesForDateRange(DateTime start, DateTime end);`
    - `Future<List<ScheduleOccurrenceEntity>> getOccurrencesForDate(DateTime date);`
    - `Future<void> updateOccurrence(ScheduleOccurrenceEntity occurrence);`
- **`LocalScheduleRepositoryImpl` (`data/repositories/local_schedule_repository_impl.dart`)**:
  - Drift implementation executing queries with joins between `LocalScheduleTemplates`, `LocalTasks`, and `LocalScheduleOccurrences`.

### 4.2 Recurrence Engine & Schedule Expansion Service
- **Missing Recurrence Generator**:
  - Need a domain service (e.g. `RecurrenceExpander` or `ScheduleGenerationService`) that accepts a `ScheduleTemplateEntity` and a target date window (e.g., today, next 7 days, next 30 days) and generates the corresponding `ScheduleOccurrenceEntity` records.
  - Must account for:
    - ISO-8601 day-of-week matching (`DateTime.weekday`).
    - Date normalization (midnight UTC alignment).
    - Idempotent generation (avoid inserting duplicate occurrences for the same template and date).

### 4.3 Riverpod Provider Infrastructure
- Need `scheduleRepositoryProvider` in `core/providers/repository_providers.dart`.
- Need state controllers:
  - `ScheduleTemplateController`: Handles creating and editing recurring templates.
  - `DailyAgendaController` / `CalendarController`: Provides reactive streams of occurrences filtered by selected date or week.

---

## 5. UI & Presentation Gaps

Currently, tasks are displayed strictly through a monolithic test widget list in `Phase3IntegrationScreen` (`apps/mobile/lib/main.dart`). There is no scheduling or calendar UI.

### 5.1 Recurrence & Template Creation Form
- **Day-of-Week Selector**:
  - Multi-select toggle chips for Mon through Sun (`[1, 2, 3, 4, 5, 6, 7]`) adhering to Spatial Dark styling (`AppColors.surfaceHighlight`, active accent border).
- **Time Window Pickers**:
  - Accessible time selection for `startTime` and `endTime` with validation ensuring `endTime > startTime`.
- **Schedule Attachment Modal / Screen**:
  - Ability to associate recurring templates with a selected `TaskEntity`.

### 5.2 Calendar & Agenda Views
- **Day / Week Calendar View**:
  - Horizontal date strip or weekly calendar selector allowing users to jump across days.
- **Daily Occurrence Timeline**:
  - Chronological timeline displaying today's scheduled occurrences.
  - Status visualization via `StatusIndicator`:
    - `Upcoming`: Scheduled in the future.
    - `Active`: Current time falls within `startTime` and `endTime`.
    - `Completed`: Verified session with positive completion record.
    - `Missed / Skipped`: Window elapsed without session start.
- **Dedicated Route**:
  - Move scheduling and task management out of `Phase3IntegrationScreen` into dedicated feature screens (`ScheduleScreen`, `CalendarScreen`) registered in `GoRouter`.

---

## 6. Phase 6 Strategic Roadmap

```
+-------------------------------------------------------------------------+
|                  Phase 6: Scheduling & Recurrence Roadmap                |
+-------------------------------------------------------------------------+
|  Task 1: Audit existing scheduling foundations (Completed)              |
|  Task 2: Define recurrence and schedule data contracts                  |
|  Task 3: Drift SQLite schema migration (v2 -> v3) for schedule tables    |
|  Task 4: Implement ScheduleRepository & Drift Data Mappers              |
|  Task 5: Build RecurrenceExpander domain service (date projection)      |
|  Task 6: Build Riverpod controllers for templates & daily agenda        |
|  Task 7: Build Spatial Dark recurrence selector & schedule form widgets |
|  Task 8: Build Daily Agenda & Calendar Timeline presentation views      |
|  Task 9: End-to-end integration & verification of Phase 6               |
+-------------------------------------------------------------------------+
```

---

## 7. Conclusion

The core domain abstractions (`TaskEntity`, `ScheduleTemplateEntity`, `ScheduleOccurrenceEntity`) and the foundational Drift SQLite engine are already fully verified. Phase 6 will complete the data layer migration, implement the recurrence projection engine, and build the dedicated Spatial Dark calendar and agenda interfaces.
