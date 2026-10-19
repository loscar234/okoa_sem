# Phase 7: Daily Planning & Planning Lock Readiness Audit

## Executive Summary

Phase 7 introduces the **Daily Planning Deadline** and **Planning Lock** to OKOA SEM. Prior to implementation, this audit inspects the scheduling foundations constructed in Phase 6, verifying database readiness, query capabilities, state management structures, and architectural boundaries.

The core objective is to prevent model duplication: the daily planning system must leverage the existing `ScheduleOccurrenceEntity`, `ScheduleTemplateEntity`, and `TaskEntity` models rather than introducing a parallel scheduling abstraction.

---

## 1. Database & Schema Readiness

### Existing Schema Overview (Schema Version 3)
The Drift SQLite database (`AppDatabase`) currently defines the following relational tables:
1. `AppPreferences`: Key-value storage (`key` TEXT PK, `value` TEXT).
2. `LocalTasks`: Student tasks (`id` TEXT PK, `title`, `description`, `taskType`, `isArchived`, `synced`, `createdAt`, `updatedAt`).
3. `LocalOverrides`: Manual exemptions and override events (`id` TEXT PK, `taskId` FK, `reason`, `createdAt`).
4. `LocalScheduleTemplates`: Scheduling rules (`id` TEXT PK, `taskId` FK, `startTime`, `endTime`, `recurrenceRules`, `timezonePolicy`).
5. `LocalScheduleOccurrences`: Date-specific materialized sessions (`id` TEXT PK, `templateId` FK, `scheduledDate`, `actualStartTime`, `actualEndTime`, `status`).
6. `LocalCompletionRecords`: Verification logs for occurrences (`id` TEXT PK, `occurrenceId` FK, `status`, `isVerifiedBySystem`, `recordedAt`).

### Preferences Capability
The `AppPreferences` table and [`PreferencesRepository`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/preferences_repository.dart) utilize `insertOnConflictUpdate` on string key-value pairs. This natively accommodates:
- `daily_planning_deadline`: Wall-clock deadline string (e.g. `"21:00"`). Default: `"21:00"` (9:00 PM local time).
- `daily_planning_last_evaluated_date`: ISO-8601 date string tracking the last calendar day evaluated (e.g. `"2026-10-19"`).
- `daily_planning_lock_state`: Boolean string (`"true"` / `"false"`) indicating if planning modifications are currently locked for the upcoming day.

### Migration Assessment
> [!NOTE]
> **No database schema migration (no bump to schemaVersion 4) is required for Phase 7.**
> The existing schema version 3 tables (`LocalScheduleOccurrences`, `LocalScheduleTemplates`, and `AppPreferences`) completely satisfy all data persistence requirements for the Daily Planning Deadline and Planning Lock.

---

## 2. Query Readiness & Gap Identification

### Current Query Implementations
In [`LocalScheduleRepositoryImpl`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/data/repositories/local_schedule_repository_impl.dart):
- `getOccurrencesForDateRange(start, end)`:
  - Filters: `tbl.scheduledDate >= start & tbl.scheduledDate <= end & tbl.status != 'cancelled'`.
  - Orders: Chronologically by `scheduledDate ASC, actualStartTime ASC`.
- `getOccurrencesForDate(date)`:
  - Filters: `tbl.scheduledDate == targetDate`.
  - **Identified Gap 1 (Cancelled Occurrences)**: `getOccurrencesForDate` does **not** filter out `status == 'cancelled'`. Cancelled occurrences would inadvertently appear in the daily plan.
  - **Identified Gap 2 (Archived Tasks)**: It queries `localScheduleOccurrences` directly without joining `LocalScheduleTemplates` and `LocalTasks`. If a parent task was archived (`isArchived == true`), any remaining occurrences for that task would still be returned.
  - **Identified Gap 3 (Chronological Ordering)**: `getOccurrencesForDate` does not enforce an `orderBy` clause on `actualStartTime`, meaning items could be returned in arbitrary insertion order.

### Required Query Enhancements for Phase 7
To support the daily planning screen and lock evaluation:
1. Update or extend `getOccurrencesForDate(DateTime date)` in `LocalScheduleRepositoryImpl` to:
   - Exclude cancelled occurrences (`tbl.status != 'cancelled'`).
   - Order results chronologically by `actualStartTime ASC` (or template `startTime`).
2. Provide a helper/method to retrieve **valid active occurrences for a specific date** that cross-checks parent task archive status (`isArchived == false`), ensuring students only plan and lock active, legitimate commitments.

---

## 3. State Management Readiness

### Existing Controllers
- `TaskListController`: Manages task creation, editing, and archiving.
- `ScheduleFormController`: Validates and submits one-time and recurring schedule forms.
- `AgendaController`: Manages the multi-day sliding 7-day upcoming overview.

### Needed Architecture for Phase 7: `DailyPlanController`
Phase 7 requires a specialized, dedicated state controller (`DailyPlanController`):
1. **Target Day Scope**:
   Focused specifically on the target planning window:
   - "Tomorrow's Plan" (primary focus prior to evening deadline).
   - "Today's Plan" (current day active execution view).
2. **Deadline & Lock State Machine**:
   - Evaluates current device wall-clock time against the configured deadline (e.g. 21:00).
   - Calculates time remaining until lock engagement.
   - Transitions state: `unlocked` -> `warning` (e.g. 1 hour before deadline) -> `locked` (after deadline).
3. **Plan Confirmation & Mutation Guard**:
   - Allows students to review, adjust, and explicitly confirm their plan before the deadline.
   - Prevents adding or removing sessions for the target day once the lock state is `locked` (unless an explicit override is authorized).

---

## 4. Native Boundary Check & Architectural Separation

It is essential to maintain a strict architectural separation between Phase 7 and Phase 8:

| Domain Layer | Phase 7 Scope (Business Logic & App UI) | Phase 8 Scope (Platform Enforcement & Shielding) |
| :--- | :--- | :--- |
| **Deadlines & Lock** | Evaluates wall-clock deadline; maintains `DailyPlanState`; blocks schedule edits inside OKOA SEM. | Listens to lock state changes; enforces OS-level restrictions. |
| **UI Presentation** | Displays "Planning Locked" badges, countdown banners, and read-only plan views. | Displays native system overlay / blocking window when restricted apps are launched. |
| **Platform Channels** | None. Pure Dart domain and presentation logic backed by SQLite. | MethodChannels to Android `AccessibilityService` and `UsageStatsManager`. |
| **Testing** | 100% testable in pure Flutter widget and unit test suites without Android emulators. | Requires Android device / integration test environment for native service testing. |

---

## 5. Summary & Action Plan for Phase 7

| Area | Current State | Required Phase 7 Action |
| :--- | :--- | :--- |
| **Database Schema** | Schema v3 contains all needed tables (`AppPreferences`, `LocalScheduleOccurrences`). | No migrations required. Use `AppPreferences` for deadline and lock state. |
| **Occurrence Queries** | `getOccurrencesForDate` lacks cancelled/archived filtering. | Refactor `getOccurrencesForDate` to filter out cancelled sessions and sort chronologically. |
| **State Management** | Multi-day `AgendaController` exists; daily lock controller does not. | Create `DailyPlanController` with deadline countdown and lock enforcement. |
| **UI Layer** | General Agenda screen exists. | Build dedicated Daily Planning UI with visual lock state indicators. |
| **Native Integration** | Platform capability checks exist in Phase 3. | Keep Phase 7 strictly within Flutter business logic; defer OS shielding to Phase 8. |
