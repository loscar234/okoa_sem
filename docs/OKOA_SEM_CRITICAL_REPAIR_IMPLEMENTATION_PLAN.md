# OKOA SEM Critical Repair Implementation Plan

**Status:** Planning only — implementation not started

**Date:** 2026-11-16

**Repository:** `https://github.com/loscar234/okoa_sem`

**Branch:** `feature/admin-portal-offline-sync`

**Baseline HEAD:** `cb185fc fix(mobile): safely dispose uninitialized sync lifecycle`

## Stop-condition and scope

This document is the implementation plan requested by the forensic investigation. It does not implement any repair. No source code, tests, database schemas, migrations, configuration, dependencies, user data, or Git history are changed by this plan. No database migration or reset is authorized by this document.

The implementation must begin only after explicit approval of this plan. Each phase must remain separately reviewable and must stop if its required tests or compatibility checks fail.

---

## Section A — Executive summary

OKOA SEM has two related regressions.

First, mobile task creation initially persists the complete enforcement task locally, including restricted package names and schedule fields. The offline synchronization mutation created by `LocalTaskRepositoryImpl` does not preserve that complete representation. It sends `allowedPackages` from `task.permittedApps` while omitting the distinct `restrictedApps`, start-time, date-key, enforcement-mode, and other enforcement-related fields. The backend `Task` model and synchronization handler also do not represent those omitted fields.

When the server delta returns, `SyncCoordinatorService._applySyncSuccess()` applies the incomplete task representation with an insert-on-conflict update. Missing fields can therefore overwrite richer local values. In particular, `restrictedApps` can be derived from `allowedPackages`, and schedule/template/time values can be cleared or defaulted. Flutter policy evaluation may then fail to identify the active task or publish an empty native policy. The native Android matching code is not the strongest evidence of the regression; it is downstream of the damaged local policy.

Second, the Admin Portal has a contract mismatch. The backend returns Prisma-shaped task fields such as `allowedPackages`, `targetDurationMinutes`, and `targetStepCount`; the frontend expects `restrictedApps`, `durationMinutes`, `targetSteps`, `status`, actual timestamps, and schedule fields that are not present in the response. Tasks can therefore be persisted and countable while displaying incomplete or default values. The user-detail page also presents the length of a recent-task array capped at ten as the total task count. Synchronization telemetry reports protocol activity, not proof that a complete task entity was persisted and rendered.

The repair must preserve the central architecture: local Drift data and native Android enforcement remain authoritative for offline execution. Backend synchronization, PostgreSQL, and the Admin Portal must not be prerequisites for an active restriction and must not be able to weaken a valid local enforcement policy.

---

## Section B — Validated root causes

### B1. Incomplete outbound task mutation

- **File:** `apps/mobile/lib/features/tasks/data/repositories/local_task_repository_impl.dart`
- **Function:** `createTask()` and `updateTask()` synchronization mutation construction.
- **Current behavior:** Sends title, description, task type, target duration, target step count, `allowedPackages: task.permittedApps`, archive state, and template ID. It omits `restrictedApps`, `startTime`, `dateKey`, `enforceWithTime`, status, and other enforcement fields.
- **Required behavior:** Send a versioned, validated task contract in which restricted and permitted package collections remain distinct and schedule/enforcement fields have documented ownership.
- **Evidence:** The local `TaskEntity` and mapper preserve the fields, while the mutation payload does not. Commit `0671d4f` introduced the queue/mutation hook.
- **Confidence:** `CONFIRMED`.

### B2. Backend task schema and handler cannot round-trip the local enforcement task

- **Files:** `apps/api/prisma/schema.prisma`; `apps/api/src/sync/sync.service.ts`; `apps/api/src/sync/dto/mutation.dto.ts`.
- **Functions:** Task mutation handling in `SyncService.applySingleMutation()`.
- **Current behavior:** Prisma `Task` exposes `allowedPackages`, target duration, and target steps but has no native `restrictedApps`, `startTime`, `dateKey`, or `enforceWithTime` fields. The handler persists only fields represented by the current model.
- **Required behavior:** Preserve all fields that are genuinely backend-owned and needed for synchronization/Admin reporting, while keeping schedule occurrence data in schedule/template/occurrence models rather than duplicating it unnecessarily.
- **Evidence:** Prisma `Task` model at approximately lines 134–159; handler at approximately lines 341–407.
- **Confidence:** `CONFIRMED`.

### B3. Incomplete server delta can overwrite local enforcement state

- **File:** `apps/mobile/lib/features/sync/data/services/sync_coordinator_service.dart`
- **Function:** `_applySyncSuccess()`.
- **Current behavior:** Applies task deltas with `insertOnConflictUpdate`. The incoming map uses `restrictedApps ?? allowedPackages`, so a server response without `restrictedApps` can replace the local restricted list with the unrelated/empty `allowedPackages` value. Missing schedule and enforcement fields can be defaulted or cleared.
- **Required behavior:** Use field-presence-aware reconciliation or complete versioned snapshots. Omitted fields must not erase enforcement-critical local data; legitimate explicit changes must still be applied deterministically.
- **Evidence:** Incoming delta mapping and insert-on-conflict behavior; commit `3e325cb` made post-mutation synchronization active after the incomplete payload had been introduced.
- **Confidence:** `CONFIRMED` for the overwrite mechanism; `STRONG EVIDENCE` for the observed enforcement regression.

### B4. Enforcement depends on local fields that synchronization can damage

- **Files:** `apps/mobile/lib/features/enforcement/presentation/controllers/enforcement_controller.dart`; `apps/mobile/lib/features/enforcement/domain/services/enforcement_policy_engine.dart`.
- **Current behavior:** Active task and occurrence eligibility are evaluated before native policy is published. Lost template linkage, time fields, or restricted packages can make a task ineligible or produce an empty native restriction set.
- **Required behavior:** A valid local policy must remain enforceable through sync failure, delayed sync, incomplete legacy deltas, and server unavailability.
- **Evidence:** Controller evaluates local tasks and occurrences and then calls native policy synchronization. Native services consume that policy; they are not the strongest defect location.
- **Confidence:** `STRONG EVIDENCE`.

### B5. Admin backend/frontend task DTO mismatch

- **Files:** `apps/api/src/admin/tasks/`; `apps/api/src/admin/users/`; `apps/web/src/lib/admin-types.ts`; `apps/web/src/app/admin/tasks/page.tsx`; `apps/web/src/app/admin/tasks/[id]/page.tsx`.
- **Current behavior:** Backend returns Prisma task fields and related records; frontend expects fields that are absent or differently named. Missing values are displayed as defaults or as unscheduled/unknown.
- **Required behavior:** Define one explicit Admin DTO sourced from authoritative task, schedule, occurrence, audit, and user relations. The frontend TypeScript types must exactly match it. Unsupported values must be null/unknown, not fabricated.
- **Evidence:** Prisma task shape versus `AdminTask` interface and task pages.
- **Confidence:** `CONFIRMED`.

### B6. User-detail task total uses a capped recent-task array

- **Files:** `apps/api/src/admin/users/admin-users.service.ts`; `apps/web/src/app/admin/users/[id]/page.tsx`.
- **Current behavior:** Backend returns an authoritative relation count and a recent-task list limited to ten. The page uses `user.tasks.length` as the total.
- **Required behavior:** Display the explicit authoritative count and label the limited list as recent tasks.
- **Confidence:** `CONFIRMED`.

### B7. Synchronization telemetry is not persistence proof

- **Files:** `apps/api/src/sync/sync.service.ts`; `apps/api/src/admin/sync/admin-sync.service.ts`; dashboard services/pages.
- **Current behavior:** Login and sync status can update correctly while task persistence is incomplete or absent. Accepted/duplicate/conflict counters do not prove complete entity persistence or Admin refresh. `activeSyncedDevices` is derived from pending counts, not an actual active-device signal.
- **Required behavior:** Name and expose protocol and entity stages separately.
- **Confidence:** `CONFIRMED`.

### Baseline limitations

The forensic baseline was read-only. No physical Infinix X6728B running Android 15/XOS was tested. PostgreSQL-backed verification was not performed or available during the investigation. Therefore, current production task persistence and the exact on-device symptom are not claimed as runtime-proven.

---

## Section C — Canonical task contract

The contract must distinguish task definition, schedule occurrence, runtime enforcement state, and synchronization metadata. The table below is the design baseline to validate during Phase 1; it is not permission to add every field to the Prisma `Task` table.

| Field | Mobile source | Backend destination | Admin usage | Enforcement relevance | Optional/required | Conflict behavior |
|---|---|---|---|---|---|---|
| `id` | `TaskEntity.id` | `Task.id` | Identity | Required | Required | Stable identity; never regenerate |
| `userId` | Authenticated local user | Authenticated mutation owner | Ownership/filtering | Indirect | Required server-side | Server-authenticated; never trust arbitrary client owner |
| `title` | `TaskEntity.title` | `Task.title` | Display | Indirect | Required | Versioned last-write/conflict policy |
| `description` | `TaskEntity.description` | `Task.description` | Display | None | Optional | Preserve explicit empty versus omitted semantics |
| `taskType` | `TaskEntity.taskType` | `Task.taskType` | Display/filtering | Determines eligibility | Required | Validate enum; deterministic conflict |
| `restrictedApps` | `TaskEntity.restrictedApps` | Explicit task field or documented relation/JSON representation | Display and audit | Critical | Required for restricted task; legacy nullable | Never infer from `allowedPackages`; omitted delta preserves local value |
| `permittedApps` | `TaskEntity.permittedApps` | Explicit separate field only if backend-owned | Display if approved | Must not substitute restricted apps | Optional | Preserve separately |
| `allowedPackages` | Legacy/backend concept | Existing backend field | Only display if semantics documented | Not a synonym for restricted apps | Legacy optional | Backward-compatible adapter only |
| `startTime` | Local task/schedule | Schedule template/occurrence unless task-owned by design | Scheduled start | Critical for time enforcement | Optional for unscheduled tasks | Omitted response preserves local value |
| `dateKey` | Local occurrence | Schedule occurrence | Date context | Critical for daily occurrence | Optional by task type | Preserve occurrence identity |
| `durationMinutes` | Local task | `targetDurationMinutes` or explicit DTO mapping | Duration | Critical for time window | Optional for movement tasks | Explicit mapping; no silent rename |
| `targetSteps` | Local task | `targetStepCount` | Movement target | Critical for movement tasks | Optional by task type | Explicit mapping |
| `enforceWithTime` | Local enforcement configuration | Task or schedule-owned field after design review | Enforcement mode | Critical | Optional with documented legacy default | Missing server field must not disable local mode |
| `templateId` | Local task/occurrence | `Task.templateId` and schedule relations | Schedule association | Critical for linked tasks | Optional for unscheduled tasks | Preserve linkage if omitted from delta |
| `occurrenceId` | Local occurrence | Schedule occurrence relation/DTO | Occurrence detail | Critical for active schedule | Optional for unscheduled tasks | Stable identity |
| `status` | Local lifecycle | Backend status only if authoritative | Status | Affects eligibility | Optional until authoritative | Do not fabricate from absence |
| `actualStartTime` | Runtime/audit only | Completion/event/audit relation | Reporting | Not task-definition input | Optional | Only display recorded values |
| `actualEndTime` | Runtime/audit only | Completion/event/audit relation | Reporting | Not task-definition input | Optional | Only display recorded values |
| `movementConfig` | Local movement configuration | Separate validated JSON/relation if server-owned | Optional detail | Critical for movement | Optional by task type | Preserve local config when omitted |
| `isArchived` | Local task | `Task.isArchived` | Filtering/display | Removes task from active set | Required/defaulted | Explicit change only |
| `overrideCount` | Local/payment lifecycle | Existing payment/override records or authoritative aggregate | Override display | Affects wall action | Optional read model | Do not overwrite with missing delta |
| `createdAt`/`updatedAt` | Local/server timestamps | Server record timestamps | Audit | None | Server authoritative | Server timestamps only |
| `version`/mutation ID | Queue and server ledger | `SyncProcessedMutation` and conflict metadata | Operational debugging | None | Required for sync | Idempotent and deterministic |

### Contract rules

1. `restrictedApps` and `permittedApps` must remain separate fields.
2. `allowedPackages` must not be interpreted as `restrictedApps`.
3. An omitted field is not an explicit null or empty value.
4. Legacy records without restricted package data must remain distinguishable from tasks explicitly configured with an empty list.
5. Schedule fields must be sourced from schedule/template/occurrence records where those records are authoritative.
6. Actual execution timestamps and status must not be fabricated from creation or synchronization timestamps.

---

## Section D — Target architecture

### D1. Offline enforcement path

```text
Mobile task creation
    ↓
Complete local TaskEntity
    ↓
Drift persistence
    ↓
Local schedule/occurrence persistence
    ↓
Local enforcement evaluation
    ↓
Native Android policy snapshot
    ↓
AccessibilityService / ForegroundService
    ↓
Package interception
    ↓
Restriction wall
```

This path must work without network, backend, PostgreSQL, or Admin Portal availability.

### D2. Synchronization and reporting path

```text
Complete local task snapshot/mutation
    ↓
LocalSyncQueue
    ↓
SyncCoordinatorService
    ↓
NestJS synchronization API
    ↓
Validated, versioned mutation handling
    ↓
PostgreSQL persistence
    ↓
Explicit Admin DTO
    ↓
Admin API
    ↓
Admin Portal
```

### D3. Safe delta return path

```text
Server delta
    ↓
Validate task identity, version, and field presence
    ↓
Field-presence-aware reconciliation
    ↓
Preserve local enforcement-critical fields when omitted
    ↓
Apply legitimate server-owned changes deterministically
    ↓
Re-evaluate local enforcement from complete local state
    ↓
Publish native policy only if the resulting local state is valid
```

The synchronization coordinator must not use a partial response as if it were a complete replacement snapshot. A server delta must not cause an active local task to publish an empty restricted package list solely because a field was absent.

---

## Section E — Detailed phased implementation

## Phase 0 — Baseline and compatibility review

### Objective

Revalidate the forensic findings against the exact checkout and establish a safe implementation baseline.

### Expected files to inspect, not necessarily change

- `apps/mobile/lib/features/tasks/data/repositories/local_task_repository_impl.dart`
- `apps/mobile/lib/features/sync/data/services/sync_coordinator_service.dart`
- `apps/mobile/lib/core/providers/repository_providers.dart`
- `apps/mobile/lib/features/tasks/presentation/controllers/task_list_controller.dart`
- `apps/mobile/lib/features/enforcement/**`
- relevant Kotlin services, receivers, `MainActivity.kt`, and `AndroidManifest.xml`
- `apps/api/src/sync/**`
- `apps/api/prisma/schema.prisma`
- `apps/api/prisma/migrations/**`
- `apps/api/src/admin/**`
- `apps/web/src/lib/admin-types.ts`
- `apps/web/src/lib/admin-api.ts`
- relevant Admin pages

### Baseline state already established

- Branch is `feature/admin-portal-offline-sync`.
- HEAD is `cb185fc`.
- Working tree is clean and synchronized with origin.
- Prisma migrations exist through `20261115224000_add_sync_batch_progress`.
- Drift database schema is version 12 with sequential upgrade handling in `app_database.dart`.
- No pending migration was applied.
- No physical device or PostgreSQL-backed run was available.
- No implementation tests were executed during the forensic investigation.

### Required work before coding

- Verify no new user modifications appeared.
- Inventory queued mutation formats and legacy clients.
- Inspect all task/schedule mutation handlers.
- Confirm whether a safe disposable PostgreSQL test database is available.
- Confirm Android device access before promising physical acceptance.

### Tests

Read-only inspection, static contract inventory, and test-plan review. No production database test.

### Acceptance criteria

A signed-off baseline identifies all files, migrations, compatibility risks, test commands, and unavailable dependencies.

### Rollback

No code changed; rollback is simply stopping before Phase 1.

### Commit checkpoint

No commit. Planning/baseline only.

---

## Phase 1 — Canonical task contract and enforcement-data preservation

### Objective

Ensure a locally complete task remains complete and enforceable before, during, and after synchronization.

### Root causes addressed

B1, B2, B3, and B4.

### Expected files to change

Mobile:

- `apps/mobile/lib/features/tasks/data/repositories/local_task_repository_impl.dart`
- `apps/mobile/lib/features/sync/data/services/sync_coordinator_service.dart`
- task/sync DTO or serialization files if present
- `apps/mobile/test/features/sync/sync_coordinator_test.dart`
- `apps/mobile/test/features/tasks/presentation/controllers/task_list_controller_test.dart`
- new focused contract/round-trip tests where the repository convention permits

Backend, if the field ownership review requires it:

- `apps/api/src/sync/dto/mutation.dto.ts`
- `apps/api/src/sync/dto/sync-response.dto.ts`
- `apps/api/src/sync/sync.service.ts`
- `apps/api/prisma/schema.prisma`
- additive Prisma migration only if required
- `apps/api/test/sync-reliability.e2e-spec.ts`
- mocked sync tests

### Specific changes required

1. Define an explicit task mutation version and field-presence semantics.
2. Serialize `restrictedApps` separately from `permittedApps`.
3. Keep task ID stable across create, update, retry, duplicate, and delta application.
4. Decide which fields are task-owned versus schedule/occurrence-owned before changing Prisma.
5. Add server-side validation and backward-compatible handling for older queued mutations.
6. Reconcile incoming deltas by presence, not by defaulting all omitted fields.
7. Never map `allowedPackages` to `restrictedApps` without an explicit legacy adapter with documented semantics.
8. Preserve local template, occurrence, start-time, and enforcement fields when the server does not supply them.
9. Apply legitimate server changes, including explicit clears, only when represented by an explicit versioned field/update.
10. Keep enforcement policy generation independent of sync success/failure.

### Database implications

Prefer no schema migration if existing schedule/template/occurrence models can represent the required information and a separate task synchronization DTO can preserve it. If a task field is genuinely backend-owned and absent, use an additive nullable/default-safe Prisma migration. Do not reinterpret old `allowedPackages` data as proof of restricted apps. Do not delete or rewrite historical tasks.

Any Drift schema change requires a sequential migration preserving all local tasks and queue records. Avoid a schema change if reconciliation can be fixed at the DTO/merge layer.

### Backward compatibility

- Older queued mutations must remain processable.
- Older clients may omit `restrictedApps`; absence must be distinguishable from explicit empty.
- New clients must not assume old server versions return complete task fields.
- New server versions must tolerate old clients until the deployment window is complete.
- Mutation idempotency must remain intact.

### Risks

- Incorrectly treating permitted applications as restricted applications.
- Clearing local policy during merge.
- Server/client version skew.
- Updating a server-owned field with stale local data.
- Schema migration incompatibility.

### Tests

At minimum:

- one restricted app;
- multiple restricted apps;
- local Drift persistence and reload;
- create mutation serialization;
- update mutation serialization;
- distinct restricted/permitted collections;
- delta without `restrictedApps`;
- explicit empty restriction list;
- omitted template/schedule/time fields;
- legitimate server update;
- duplicate delta/idempotency;
- server unavailable while enforcement remains active;
- complete local-create → queue → upload → server → delta → local reload regression test.

### Acceptance criteria

- A complete local task remains complete after a server round trip.
- `restrictedApps` is never replaced by `allowedPackages` merely because the server omitted a field.
- Active local enforcement remains active through sync failure, delay, and successful synchronization.
- Existing IDs and queued mutations remain intact.
- Existing override, payment, scheduling, and native service behavior is unchanged.

### Rollback

Deploy backend compatibility handling before mobile clients that send new fields. If the mobile merge behavior causes a failure, disable only the new client contract through a versioned feature gate while preserving local tasks and queued mutations. Do not reset local databases or native preferences.

### Suggested commit checkpoint

`fix(sync): preserve mobile enforcement task contract`

Commit only after focused mobile and backend tests pass. Do not push until the phase review approves it.

---

## Phase 2 — Schedule and occurrence synchronization

### Objective

Preserve task/template/occurrence relationships across offline creation, synchronization, updates, deletion, and restart.

### Root causes addressed

B3 and the schedule-related portion of B4.

### Expected files to inspect/change

- `apps/mobile/lib/features/tasks/data/repositories/local_schedule_repository_impl.dart`
- `apps/mobile/lib/features/tasks/presentation/controllers/task_list_controller.dart`
- schedule repositories and DTOs
- `apps/mobile/lib/core/database/app_database.dart`
- `apps/mobile/lib/features/sync/data/services/sync_coordinator_service.dart`
- `apps/api/src/sync/sync.service.ts`
- schedule/template/occurrence Prisma models and handlers
- schedule and enforcement tests

### Specific changes required

1. Map every task-creation side effect: task, template, occurrence, notification, and queue mutation.
2. Confirm whether directly inserted occurrences are queued and whether their IDs remain stable.
3. Use existing schedule/template/occurrence models as the source of scheduled windows.
4. Ensure daily-folder tasks preserve `templateId` and `dateKey`.
5. Ensure recurring days and occurrence dates survive retries and deltas.
6. Do not duplicate schedule fields in `Task` unless ownership is demonstrated.
7. Preserve historical task non-reactivation behavior.

### Database implications

No destructive change. Any new relation or field must be additive and must preserve existing IDs and foreign keys. Test migrations against a disposable PostgreSQL database before applying them anywhere persistent.

### Tests

- one-time task;
- daily schedule;
- recurring schedule;
- daily template-linked task;
- task update;
- task deletion;
- offline schedule creation;
- reconnect and synchronization;
- task/occurrence association after delta;
- enforcement evaluation after schedule round trip;
- restart recovery from local data.

### Acceptance criteria

No server delta detaches a task from its valid schedule. Active local enforcement continues to resolve the correct occurrence after a round trip.

### Rollback

If a schedule mutation is rejected, retain the complete local schedule and queue the mutation for retry. Do not delete local occurrences merely because the server did not return them.

### Suggested commit checkpoint

`fix(sync): preserve task schedule occurrence relationships`

---

## Phase 3 — Admin API/frontend contracts and correct counts

### Objective

Make Admin task information explicit, database-backed, honest, and consistent across dashboard, users, task list, and task detail pages.

### Root causes addressed

B5 and B6.

### Expected files to change

Backend:

- `apps/api/src/admin/tasks/admin-tasks.service.ts`
- `apps/api/src/admin/tasks/admin-tasks.controller.ts`
- `apps/api/src/admin/users/admin-users.service.ts`
- `apps/api/src/admin/users/admin-users.controller.ts`
- `apps/api/src/admin/dashboard/admin-dashboard.service.ts`
- DTO files if present

Frontend:

- `apps/web/src/lib/admin-types.ts`
- `apps/web/src/lib/admin-api.ts`
- `apps/web/src/app/admin/tasks/page.tsx`
- `apps/web/src/app/admin/tasks/[id]/page.tsx`
- `apps/web/src/app/admin/users/[id]/page.tsx`
- `apps/web/src/app/admin/users/page.tsx`
- `apps/web/src/app/admin/page.tsx`

### Specific changes required

1. Define one explicit `AdminTaskDto`.
2. Map `targetDurationMinutes` to the documented frontend name once, at the API boundary.
3. Expose restricted applications only from an authoritative field/relation.
4. Derive scheduled windows from the correct template/occurrence records.
5. Return actual execution timestamps only when recorded by authoritative runtime/audit data.
6. Represent unsupported status/time values as null or an explicit unknown state.
7. Return an explicit `tasksCount` with a documented soft-delete filter.
8. Keep recent tasks as a preview, never as the total.
9. Apply the same soft-delete policy to dashboard, user list, user detail, and task list.
10. Avoid exposing private user data not approved for Admin display.

### Database implications

Prefer DTO/query changes over schema changes. If a missing authoritative administrative fact cannot be derived from existing relations, stop and document the data gap rather than inventing values. No historical records should be rewritten merely to satisfy the frontend.

### Tests

- task list DTO;
- task detail DTO;
- user detail DTO;
- zero, one, and more-than-ten tasks;
- soft-deleted tasks;
- restricted apps;
- template and occurrence;
- missing optional values;
- empty database;
- pagination;
- dashboard aggregates;
- frontend rendering against the actual DTO.

### Acceptance criteria

- Admin task list/detail display only supported values.
- User totals remain correct above ten tasks.
- Soft-delete behavior is consistent.
- No frontend component independently guesses backend field names.

### Rollback

Keep the existing API response available behind a versioned route or compatibility adapter until the frontend consumes the new DTO. Do not remove legacy fields before client compatibility is confirmed.

### Suggested commit checkpoint

`fix(admin): align task DTOs and authoritative counts`

---

## Phase 4 — Honest synchronization telemetry

### Objective

Make synchronization metrics distinguish protocol activity from entity persistence and Admin refresh.

### Root causes addressed

B7.

### Expected files to change

- `apps/api/src/sync/sync.service.ts`
- `apps/api/src/admin/sync/admin-sync.service.ts`
- `apps/api/src/admin/sync/admin-sync.controller.ts`
- dashboard controller/service
- `apps/web/src/app/admin/page.tsx`
- sync/admin TypeScript types
- sync and Admin tests

### Specific changes required

Document and, where necessary, separate:

1. device connected;
2. sync requested;
3. batch started;
4. mutation uploaded;
5. mutation accepted;
6. mutation applied;
7. entity persisted;
8. mutation acknowledged;
9. Admin API refreshed.

Rename or recalculate `Processed Mutations` so duplicates and accepted new writes have unambiguous meaning. Do not label users with positive pending counts as active devices without an actual activity signal.

### Database implications

Existing `SyncBatchLog` and idempotency records must remain readable. Additive telemetry fields are preferred. Do not rewrite historical logs with invented meanings.

### Tests

Applied mutation, duplicate, rejection, conflict, partial batch, failed batch, empty batch, database persistence failure, terminal status, and dashboard metric-label tests.

### Acceptance criteria

Every displayed metric has a documented source, filter, and meaning. A successful sync status is not presented as proof that a complete task entity exists.

### Rollback

Retain legacy telemetry fields and expose new semantics under explicit names until all consumers migrate.

### Suggested commit checkpoint

`fix(admin): clarify synchronization telemetry semantics`

---

## Phase 5 — Full automated and physical-device validation

### Objective

Verify the repaired system as a whole without weakening enforcement or using destructive test operations.

### Required automated checks

Run only in approved environments:

- `dart format --set-exit-if-changed` on changed Dart files;
- `flutter analyze`;
- targeted Flutter tests;
- full Flutter test suite where dependencies permit;
- Drift migration tests;
- Android/Kotlin unit tests;
- Android Gradle compilation;
- backend Prisma validation;
- backend unit/e2e tests against a disposable PostgreSQL database;
- API lint/build/tests;
- Admin frontend lint/tests/build.

Exact commands and results must be recorded. No test may be called passing unless it actually ran and passed.

### Physical device

Mandatory device: Infinix X6728B, Android 15, XOS.

Required scenarios:

- normal online restriction;
- multiple restricted packages;
- restriction surviving synchronization;
- offline enforcement;
- app restart;
- device restart;
- AccessibilityService and UsageStats recovery;
- existing restriction-wall display;
- existing M-Pesa override behavior without real payments unless an approved sandbox is available;
- Admin task visibility after synchronization.

### Acceptance criteria

All required automated quality gates pass, PostgreSQL round trip is verified in a disposable database, and the physical device passes the synchronization-survival and offline-enforcement scenarios.

### Rollback

Do not deploy a phase that fails its acceptance criteria. Revert only the phase commit using a normal reviewable revert if necessary; never reset databases, force-push, or discard user data.

### Suggested commit checkpoint

`test: validate offline enforcement and admin sync repair`

---

## Section F — Data recovery strategy

Some records may have been synchronized using the incomplete payload. Code changes alone cannot reconstruct information that was never stored remotely.

Before any recovery action, produce a read-only inventory of:

1. local tasks that still contain non-empty `restrictedApps`;
2. queued mutations using the legacy payload shape;
3. server tasks with missing restricted-application data;
4. local tasks whose template, occurrence, or time linkage is complete;
5. server tasks whose schedule relations are complete;
6. records with newer server versions or legitimate later changes.

### Recovery rules

- Never invent restricted package names, schedules, statuses, or execution times.
- Prefer re-uploading a complete local snapshot only when the local task is demonstrably authoritative and version/conflict checks prevent overwriting newer legitimate server changes.
- Use a versioned repair mutation rather than reusing an old mutation ID.
- Backfill server data only when an authoritative source exists.
- If local information was already overwritten and no authoritative source remains, mark it unrecoverable and require a user-visible recovery path rather than guessing.
- Preserve all existing queued mutations and payment/audit records.
- Never reset Drift or native SharedPreferences as a recovery mechanism.

Recovery must be designed and tested separately from ordinary synchronization. It must have a dry-run/read-only report before any write operation is considered.

---

## Section G — Test matrix

| Area | Test | Environment | Required result | Current status |
|---|---|---|---|---|
| Local task | One restricted app | Flutter/unit | Package list persists and reloads | Existing pieces; round trip missing |
| Local task | Multiple restricted apps | Flutter/unit | All package names preserved | Missing end-to-end assertion |
| Serialization | Create/update mutation | Flutter/unit | Restricted/permitted remain distinct | Missing |
| Delta merge | Omitted restricted list | Flutter/unit | Local list preserved | Missing |
| Delta merge | Explicit empty list | Flutter/unit | Explicit clear applied only when contract says so | Missing |
| Delta merge | Omitted template/time fields | Flutter/unit | Local linkage/time preserved | Missing |
| Sync | Duplicate delta | Flutter/API | Idempotent and non-destructive | Partial existing coverage |
| Sync | Full mobile-to-server round trip | Disposable PostgreSQL | Complete entity persists and returns | Not verified |
| Schedule | One-time/daily/recurring | Flutter/API | IDs and dates preserved | Partial existing coverage |
| Enforcement | Policy evaluation | Flutter/unit | Valid local task remains eligible | Existing coverage |
| Enforcement | Native package interception | Android emulator/device | Selected package intercepted | No physical test |
| Enforcement | Offline after sync | Physical device | Restriction remains active | Missing |
| Enforcement | Restart/boot | Physical device | Native recovery works | Missing |
| Admin | Task list/detail DTO | API/e2e | Explicit supported fields | Missing |
| Admin | User count >10 | API/UI | Total not capped | Missing |
| Admin | Soft delete | API/UI | Consistent exclusion policy | Missing |
| Admin | Dashboard totals | PostgreSQL/UI | Authoritative filtered aggregates | Partial existing coverage |
| Telemetry | Applied/duplicate/conflict/rejected | API/e2e | Accurate terminal semantics | Partial existing coverage |
| Telemetry | Persistence failure | Disposable PostgreSQL | Not reported as persisted | Missing |
| Payment | Override behavior | Existing approved sandbox | Existing authorization unchanged | Not part of current verification |

---

## Section H — Deployment strategy

1. **Prepare and validate the additive backend contract first.** Deploy DTO validation and backward-compatible handlers before mobile clients send new fields. Do not apply a migration to production until it has passed Prisma validation and a disposable PostgreSQL migration test.
2. **Deploy backend persistence and delta compatibility.** The backend must tolerate legacy mutations and preserve new fields before mobile rollout.
3. **Deploy the mobile contract and field-presence-aware merge.** The mobile app must continue to enforce from complete local data if the server is old, unavailable, or returns a legacy delta.
4. **Deploy schedule synchronization changes only after Phase 1 round-trip tests pass.** Preserve existing IDs and avoid rewriting current schedules.
5. **Deploy Admin DTO and frontend changes.** Keep compatibility adapters or versioned responses until all Admin clients consume the new shape.
6. **Deploy telemetry naming/semantics after backend and frontend consumers are aligned.** Keep historical records readable.
7. **Perform PostgreSQL and physical-device acceptance.** The Infinix test must specifically include enforcement before and after synchronization and with no network.

Do not deploy mobile behavior that depends on a not-yet-deployed backend field. Do not migrate or backfill production records without a separate approved recovery plan and dry-run inventory.

---

## Section I — Completion criteria

The repair is complete only when all of the following are true:

1. A selected restricted application remains restricted for the active task period.
2. Opening it reaches the existing restriction wall.
3. The existing override/payment authorization flow remains unchanged.
4. Synchronization never erases `restrictedApps`.
5. Synchronization never silently removes necessary schedule linkage.
6. Local enforcement works without internet or backend availability.
7. App and device restart preserve valid active restrictions.
8. Offline-created tasks synchronize later without data loss.
9. Backend records contain all supported administrative information.
10. Admin counts use authoritative database queries.
11. Admin task details show only real supported values.
12. User-detail totals do not use the capped recent-task array.
13. Soft-delete semantics are consistent.
14. Synchronization progress accurately distinguishes protocol outcomes and entity persistence.
15. Existing users, tasks, payments, overrides, authentication, and local data are preserved.
16. Relevant automated quality gates pass.
17. The physical Infinix X6728B passes mandatory acceptance tests.
18. Each phase has a reviewed commit and documented test evidence.

---

## Section J — Remaining uncertainties

The following cannot be resolved from the current read-only environment:

- Whether the reported zero task count reflects missing PostgreSQL persistence, an Admin query/filter issue, frontend display logic, or a combination.
- Whether a particular production user’s local task has already been overwritten by an incomplete server delta.
- Which existing server records lack restricted-application information.
- Whether all task-created schedule occurrences are queued in every creation path.
- Exact runtime behavior of AccessibilityService, UsageStatsManager, battery optimization, and XOS process management.
- Behavior on the physical Infinix X6728B running Android 15/XOS.
- Safaricom/M-Pesa sandbox behavior and payment confirmation in the target environment.
- Compatibility with deployed backend/mobile versions not present in this checkout.
- Migration safety against the real production PostgreSQL dataset.
- Whether there are historical destructive migrations or deployment constraints outside the repository.

Explicit statements:

- No physical Infinix X6728B was tested during the investigation or planning stage.
- PostgreSQL-backed verification was not performed or available during the investigation.
- Admin Portal task persistence is not verified against a real PostgreSQL instance.
- No implementation, migration, database write, commit, push, branch change, or destructive operation has been performed for this repair.

---

## Proposed phase commit sequence

1. No commit — planning and baseline.
2. `fix(sync): preserve mobile enforcement task contract`
3. `fix(sync): preserve task schedule occurrence relationships`
4. `fix(admin): align task DTOs and authoritative counts`
5. `fix(admin): clarify synchronization telemetry semantics`
6. `test: validate offline enforcement and admin sync repair`

Each commit requires the phase-specific tests and review before the next phase begins. Work must remain on `feature/admin-portal-offline-sync`; no direct commits or pushes to `main` are permitted.
