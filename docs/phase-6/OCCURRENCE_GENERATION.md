# Phase 6: Schedule Occurrence Generation Specification

## Overview

A fundamental challenge in mobile offline-first scheduling is converting infinite recurring template definitions into concrete enforcement instances without causing unbounded database growth, duplicates, or CPU exhaustion.

OKOA SEM addresses this by using an **idempotent, bounded generation pipeline** implemented in [`ScheduleGeneratorService`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/services/schedule_generator_service.dart) and persisted via Drift SQLite.

---

## 1. Deterministic Occurrence ID Formula

Every generated occurrence receives a deterministic primary key constructed directly from its parent template ID and target calendar date:

```dart
final id = '${template.id}_${year}${month.padLeft(2, '0')}${day.padLeft(2, '0')}';
```

### Example
For template `tpl_study_algo` on October 21, 2026:
- Template ID: `tpl_study_algo`
- Target Date: `2026-10-21`
- Generated Occurrence ID: `tpl_study_algo_20261021`

### Idempotency Guarantee
Because the primary key is a deterministic hash of the template and target calendar date, generating occurrences multiple times over overlapping date intervals produces identical IDs.

---

## 2. Collision Strategy: `insertOrIgnore`

When persisting generated occurrences to the local SQLite database via Drift, the repository utilizes the `insertOrIgnore` companion insertion mode:

```dart
await database.batch((batch) {
  for (final companion in occurrenceCompanions) {
    batch.insert(
      database.localScheduleOccurrences,
      companion,
      mode: InsertMode.insertOrIgnore,
    );
  }
});
```

### Safety Properties:
1. **No Overwrites**: If an occurrence was already generated and the user started or completed it (`status: 'in_progress'` or `status: 'completed'`), a subsequent generation run will never revert or overwrite existing progress.
2. **Crash Resilience**: If generation is interrupted midway (e.g., app kill or battery death), re-running generation resumes seamlessly without unique constraint collisions or duplicate row entries.

---

## 3. Bounded Generation Window

Rather than attempting to calculate years of occurrences in advance, OKOA SEM adopts a **sliding bounded window**:

- **Window Lookahead**: Typically 7 to 14 days from current device time (`windowStart = today`, `windowEnd = today + 14 days`).
- **Resource Protection**: Prevents SQLite table explosion and ensures memory overhead remains near zero on resource-constrained Android devices.
- **Offline Horizon**: Guarantees that even if a student is completely disconnected from network connectivity for up to two weeks, all recurring enforcement sessions are already materialized locally in SQLite, ready for background alarm execution.

---

## 4. Idempotent Reconciliation & Edit Synchronization

When a template's recurring rules or hours are modified:
1. The repository locates pending occurrences matching `${template.id}_*` where `scheduledDate >= fromDate` and `status == 'pending'`.
2. Old pending occurrences are removed.
3. The generation service recalculates new occurrences from the updated template rules for the current bounded window.
4. Past occurrences (`status == 'completed'`, `'in_progress'`, or `'missed'`) and non-pending records are strictly preserved.
