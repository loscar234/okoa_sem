# OKOA SEM — Phase 2 Database Optimization Report

## Scope

This phase optimizes the Flutter mobile database layer only. Task, scheduling, offline sync, enforcement, override, payment, and authentication behavior were preserved. No Phase 3 work was started.

## Original database architecture

The mobile app uses Drift over SQLite through `AppDatabase` in `apps/mobile/lib/core/database/app_database.dart`. The database is opened with `NativeDatabase.createInBackground`, enables SQLite foreign keys in `beforeOpen`, and uses repository implementations and Riverpod providers above the database layer.

The inspected schema contains ten tables:

- `app_preferences`: key/value application state.
- `local_daily_schedules`: dated parent schedules.
- `local_tasks`: task records, optionally linked to daily schedules and schedule templates.
- `local_overrides`: task-level override records.
- `local_schedule_templates`: one-time and recurring schedule definitions.
- `local_schedule_occurrences`: date-specific occurrences linked to templates.
- `local_completion_records`: occurrence completion and verification records.
- `local_override_records`: active, expired, cancelled, and emergency override sessions.
- `local_sync_queue`: durable offline mutations and retry state.
- `local_restriction_events`: anonymized local enforcement events.

Primary keys are present on every table. Foreign keys link tasks to daily schedules/templates, occurrences to templates, completion records to occurrences, and task-level overrides to tasks. Before Phase 2, SQLite exposed ten automatically generated primary-key indexes and no explicit secondary indexes. This was verified against `sqlite_master` on a live in-memory Drift database rather than inferred from the Dart declarations.

## Expensive queries identified

The pre-change query-plan probe found full scans and temporary sort B-trees in the most relevant access paths:

- Pending sync queue retrieval filtered by `status` and ordered by `created_at`.
- Occurrence retrieval by `scheduled_date`, including ordered date ranges.
- Schedule-template lookup by `task_id` and `date_key`.
- Daily-schedule lookup by `date_key`.
- Active override retrieval filtered by `status` and `expires_at`.
- Completion-record lookup by `occurrence_id` and newest `recorded_at`.
- Parent/child cleanup paths using template, daily-schedule, and occurrence relationships.

Two Dart-side counts were also materializing complete result sets solely to obtain `.length`: all-time schedule count and ordinary override quota count.

## SQL aggregate changes

`LocalScheduleRepositoryImpl.getAllTimeScheduleCount()` now uses Drift `COUNT(*)` expressions for each existing fallback branch:

1. Count `local_daily_schedules`; if non-zero, return that count.
2. Otherwise count templates with a non-null `date_key`; if non-zero, return that count.
3. Otherwise count all templates.

This preserves the previous fallback and empty-table semantics without materializing schedule rows in Dart.

`LocalOverrideRepositoryImpl.createOverride()` now counts ordinary records for the requested `local_day_key` with `is_emergency = false` using SQL, preserving the maximum-daily-override rule while excluding emergency records and avoiding full-row materialization.

## Indexes added

Schema version increased from 12 to 13. The following Drift `@TableIndex` declarations are now part of the generated schema and are also created explicitly for existing installations in the `from < 13` migration:

| Index | Intended access path | Existing plan | Read benefit | Write/storage cost |
|---|---|---|---|---|
| `daily_schedules_date_key` | Daily schedule by date | Full scan | Indexed date search | One index maintained per daily schedule write |
| `tasks_template_id` | Child tasks by template | Full scan/relationship cleanup | Faster template-child lookup | One task index |
| `tasks_daily_schedule_id` | Child tasks by daily schedule | Full scan/relationship cleanup | Faster daily-schedule-child lookup | One task index |
| `schedule_templates_date_key` | Template lookup by date | Full scan | Indexed date search | One template index |
| `schedule_templates_task_id` | Templates owned by task | Full scan | Indexed task search | One template index |
| `schedule_occurrences_scheduled_date_start` | Date/range occurrence retrieval and ordering | Full scan + temp B-tree | Date index search and reduced sorting | One occurrence index |
| `schedule_occurrences_template_date_status` | Template/date/status cleanup | Full scan | Faster scoped occurrence cleanup | One occurrence index |
| `completion_records_occurrence_recorded` | Completion by occurrence, newest first | Full scan | Indexed occurrence lookup/order | One completion index |
| `override_records_day_created` | Overrides for local day ordered by creation | Full scan | Indexed day lookup/order | One override index |
| `override_records_status_expiry` | Active/expiring override checks | Full scan | Indexed status/expiry search | One override index |
| `sync_queue_status_created` | Pending queue ordered by creation time | Full scan + temp B-tree | Indexed pending queue search/order | One queue index |
| `sync_queue_status_entity_created` | Status/entity mutation access | Full scan | Faster scoped queue lookup | One queue index |

Indexes were limited to observed `WHERE`, relationship, and `ORDER BY` combinations. No broad task-status index was added because the current repository does not issue a matching SQL query and an unused index would add write overhead without evidence of benefit.

## Migration safety

The migration keeps all existing tables, keys, relationships, and rows. For databases below version 13 it executes `CREATE INDEX IF NOT EXISTS` statements only; fresh databases receive the indexes through Drift’s generated `createAll()` schema. No database reset, table recreation, destructive migration, or force-push was used.

The added migration test creates data, simulates a version 12 database with the new indexes absent, reopens it through the version 13 database class, and verifies that task and sync-queue records remain readable and a new index exists.

## Verified performance measurements

Measurements were taken in Flutter tests against the same in-memory dataset before and after dropping/recreating the Phase 2 indexes. The fixture contained 10,000 schedule templates, 10,000 daily schedules, 20,000 occurrences, 10,000 sync mutations, and 10,000 override records. Each query was warmed up and then run 30 times; times below are average milliseconds in the sandbox and are comparative measurements, not device benchmarks.

| Query | Before | After | Plan change | Rows |
|---|---:|---:|---|---:|
| Pending queue | 4.143 ms | 0.274 ms | `SCAN` + temp B-tree → indexed search | 100 |
| Occurrences for date | 2.958 ms | 1.890 ms | `SCAN` + temp B-tree → indexed search | 1,143 |
| Occurrence date range | 17.806 ms | 16.046 ms | full scan + temp B-tree → indexed range search | 10,289 |
| Template for task | 0.951 ms | 0.150 ms | full scan → indexed search | 1 |
| Daily schedule by date | 5.856 ms | 6.362 ms | full scan → indexed search | 5,000 |
| Active overrides | 8.583 ms | 8.961 ms | full scan → indexed status/expiry search | 8,000 |

The high-match-count daily and override queries did not become faster in this small in-memory run despite switching to indexed plans; the index still removes the full-table scan and provides a scalable access path when selectivity is higher. The report does not claim a speedup for those two queries. The strongest measured gains were the pending queue and selective task/template lookups.

## Files modified

- `apps/mobile/lib/core/database/app_database.dart` — table index declarations, schema version 13, and upgrade migration.
- `apps/mobile/lib/core/database/app_database.g.dart` — regenerated Drift schema/index code.
- `apps/mobile/lib/features/schedules/data/repositories/local_schedule_repository_impl.dart` — SQL aggregate schedule count.
- `apps/mobile/lib/features/enforcement/data/repositories/local_override_repository_impl.dart` — SQL aggregate override quota count.
- `apps/mobile/test/database_optimization_test.dart` — fresh-schema, index, aggregate, update/delete, filtering, and migration-preservation tests.

## Tests and validation

Verified successful:

- `dart format --output=none --set-exit-if-changed .` — passed; 227 files checked, no changes.
- Focused Phase 2 database tests — 4 tests passed.
- Focused database/schedule/sync regression command — 34 tests passed.
- The new migration test verified version 12 → 13 upgrade and record preservation.
- The realistic before/after benchmark test passed.

The complete `flutter test` command executed 562 tests before finishing with nine existing widget/platform failures. The failures are outside the changed database paths and include secure-storage `MissingPluginException` and Riverpod/provider lifecycle errors in existing auth/navigation/enforcement/widget tests. The focused database, schedule, and sync suite passed.

`flutter analyze --no-fatal-infos` reported no compile or analyzer errors in the Phase 2 code, but exited non-zero because this repository/toolchain reports existing deprecation infos for `package:flutter/material.dart` across the broader app and tests. Those unrelated warnings were not changed in this phase.

The local `flutter build apk --debug` attempt was executed but could not start because the sandbox has no Android SDK (`No Android SDK found`). Android build verification must therefore come from the repository’s GitHub Actions environment.

## Git and CI status

The work is on `feature/login-loading-animation`, not `main`. Commit `491245d8e1f46ff79f32aaf8cb100931d357ec7c` (`perf: optimize mobile database queries`) was pushed to `origin/feature/login-loading-animation`.

GitHub Mobile Quality run `44642913506` executed against this commit. Formatting passed, but the workflow failed at Analyze Code because the repository/toolchain reported the same 94 existing `deprecated_member_use` infos for `package:flutter/material.dart`; the workflow treats that analyzer exit as failure, so its test and APK jobs were skipped. The CI log contained no Phase 2 compile error. The local focused database/schedule/sync suite passed independently.

## Remaining concerns and limitations

The benchmark uses an in-memory SQLite database and a synthetic distribution, so absolute timings are not representative of every Android device. High-match-count queries may still be faster as full scans on some SQLite statistics; their plans and index justification should be rechecked if production telemetry shows a different workload. Dashboard task statistics that are already computed from an in-memory task list were not split into multiple database queries because doing so would duplicate retrieval and change the existing presentation contract.
