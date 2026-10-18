# Schedule Edits, Conflict Detection & History Preservation Policies

This document outlines the architectural rules, state lifecycle invariants, and transactional mechanisms governing schedule modifications, overlap conflict detection, and historical session immutability within the OKOA SEM offline-first engine.

---

## 1. Core Immutability Invariant: The History Preservation Contract

In OKOA SEM, academic focus history and verification logs represent **tamper-proof student performance data**. Schedule modifications must never distort, overwrite, or delete historical records.

```
                      Timeline: [Effective Cutoff: Today 00:00 UTC]
Past Sessions (< Cutoff)               | Future Sessions (>= Cutoff)
---------------------------------------+------------------------------------------
Completed Sessions    -> IMMUTABLE     | Completed Sessions    -> IMMUTABLE
Missed / In-Progress  -> IMMUTABLE     | Pending Occurrences   -> REPLACED / PURGED
Linked Completion Logs-> UNTOUCHED     | Newly Generated       -> INSERTED
```

### Invariant Rules
1. **Past Occurrences are Immutable**: Any `ScheduleOccurrenceEntity` whose `scheduledDate < effectiveFrom` is never modified or deleted by a schedule edit.
2. **Completed Occurrences are Untouchable**: Any occurrence whose `status != 'pending'` (e.g. `status == 'completed'`) is preserved regardless of date.
3. **Completion Records Integrity**: Any `CompletionRecordEntity` joined to an occurrence is retained permanently for academic audit trails and reporting.
4. **Collision Immunity via `insertOrIgnore`**: Regrowth of occurrences uses SQLite `INSERT OR IGNORE` (`mode: InsertMode.insertOrIgnore`), preventing accidental overwrites.

---

## 2. Policy Matrix for Task & Schedule Modifications

| Operation | Scope of Impact | Historical Occurrences (< Cutoff) | Future Pending Occurrences (>= Cutoff) | Non-Pending Occurrences (Any Date) |
| :--- | :--- | :--- | :--- | :--- |
| **Task Title / Desc Edit** | Task metadata only | Retained (displays updated title via relation) | Retained | Retained |
| **Task Type Edit** | Enforcement profile | Retained | Retained | Retained |
| **Recurrence Rule Edit** | Day/Time schedule | Retained | **Deleted & Regenerated** based on new rules | Retained |
| **Time Window Edit** | Start / End hours | Retained | **Deleted & Regenerated** based on new hours | Retained |
| **Task Archival** | Inactivation | Retained | **Deleted** (halts upcoming alarms and enforcement) | Retained |
| **One-Time Cancellation** | Single occurrence | Retained | Set status to `'cancelled'` or deleted if pending | Retained |

---

## 3. Conflict & Overlap Detection Strategy

### Interval Overlap Condition
For two intervals $A = [A_{\text{start}}, A_{\text{end}}]$ and $B = [B_{\text{start}}, B_{\text{end}}]$, an active conflict exists if and only if:
$$\text{Overlap} \iff (A_{\text{start}} < B_{\text{end}}) \land (A_{\text{end}} > B_{\text{start}})$$

In SQLite / Drift:
```dart
tbl.actualStartTime.isNotNull() &
tbl.actualEndTime.isNotNull() &
tbl.actualStartTime.isSmallerThanValue(endUtc) &
tbl.actualEndTime.isBiggerThanValue(startUtc) &
tbl.status.isNotValue('cancelled')
```

### Characteristics:
- **Touching Intervals Permitted**: If Session A ends at 10:00 and Session B starts at 10:00, $A_{\text{end}} > B_{\text{start}}$ evaluates to $10:00 > 10:00 \implies \text{false}$. Back-to-back study blocks do not conflict.
- **Educational Warnings**: When an overlap is identified, the system resolves the conflicting template and task title to display an explicit warning:
  `"Warning: This schedule overlaps with 'Study Operating Systems'."`
- **Non-Destructive Notification**: The warning alerts the student to deliberate or accidental double-booking without corrupting existing database state.

---

## 4. Architectural Sequence for Schedule Edits

The orchestration flow managed by [`ScheduleEditService`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/services/schedule_edit_service.dart):

```mermaid
sequenceDiagram
    autonumber
    actor User as Student
    participant Controller as ScheduleFormController
    participant Detector as ConflictDetectorService
    participant EditService as ScheduleEditService
    participant Generator as ScheduleGeneratorService
    participant Repo as LocalScheduleRepositoryImpl
    participant DB as Drift SQLite

    User->>Controller: Submit Template Modification
    Controller->>Detector: checkTemplateConflicts(newTemplate, window)
    Detector->>Repo: getOverlappingOccurrences(start, end)
    Repo-->>Detector: List<ScheduleOccurrenceEntity>
    
    alt Overlap Conflict Detected
        Detector-->>Controller: "Warning: Overlaps with '[Task]'"
        Controller-->>User: Display Validation Warning SnackBar
    else No Conflict
        Controller->>EditService: updateRecurringSchedule(updatedTemplate, effectiveFrom, windowEnd)
        EditService->>Repo: updateRecurringSchedule(updatedTemplate)
        Repo->>DB: UPDATE localScheduleTemplates
        EditService->>Repo: deletePendingFutureOccurrences(templateId, effectiveFrom)
        Repo->>DB: DELETE FROM occurrences WHERE date >= cutoff AND status = 'pending'
        EditService->>Generator: generateOccurrences(updatedTemplate, effectiveFrom, windowEnd)
        Generator-->>EditService: List<ScheduleOccurrenceEntity> (Deterministic IDs)
        EditService->>Repo: batchInsertOccurrences(newOccurrences)
        Repo->>DB: BATCH INSERT OR IGNORE
        EditService-->>Controller: Success
        Controller-->>User: Schedule Updated
    end
```

---

## 5. Task Archival & Future Event Inactivation

When [`TaskListController.archiveTask(taskId)`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/presentation/controllers/task_list_controller.dart) is invoked:
1. The `LocalTasks` row is marked `isArchived = true`, `updatedAt = utcNow`.
2. [`ScheduleRepository.deletePendingFutureOccurrencesForTask(taskId, now)`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/data/repositories/local_schedule_repository_impl.dart) queries all templates associated with the task and purges only their future pending occurrences.
3. Any active Android AlarmManager alarms or foreground monitoring scheduled for future dates are stopped.
4. Historical statistics, completed streaks, and past occurrences remain intact for semester analytics.
