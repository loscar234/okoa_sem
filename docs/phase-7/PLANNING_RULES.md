# Phase 7: Daily Planning Rules & State Machine Specification

## Overview

The **Daily Planning Deadline** and **Planning Lock** form a cornerstone of the OKOA SEM behavioral discipline architecture. Students must proactively organize, review, and confirm their study commitments for the upcoming calendar day before an established evening cutoff (defaulting to 21:00 / 9:00 PM local time).

This document establishes the formal state machine, state transition triggers, and the 5 non-negotiable Plan-Completion Rules.

---

## 1. The 5 Planning States

The lifecycle of any given calendar day's plan transitions through 5 mutually exclusive states defined in [`PlanningStatus`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/domain/entities/planning_status.dart):

```
       ┌───────────────────────┐
       │     notConfigured     │
       └───────────┬───────────┘
                   │ User sets deadline
                   ▼
       ┌───────────────────────┐
       │     planningOpen      │◄─────────────────────────┐
       └───────┬─────────┬─────┘                          │
               │         │                                │
 Plan completed│         │ Deadline passed                │
 before cutoff │         │ without valid plan             │ Emergency
               ▼         ▼                                │ Unlock /
       ┌──────────────┐ ┌──────────────┐                  │ Admin
       │ planComplete │ │    locked    ├──────────────────┘ Override
       └──────────────┘ └──────┬───────┘
                               │
               Clock jump /    │
               corrupt history │
                               ▼
                        ┌──────────────────┐
                        │ recoveryRequired │
                        └──────────────────┘
```

### State Definitions

1. **`not_configured` (`PlanningStatus.notConfigured`)**:
   - The user has not configured an active daily planning deadline in preferences.
   - Schedule sessions can be created, updated, and deleted without cutoff restrictions.
   - The app displays guidance nudging the student to establish their evening deadline.

2. **`planning_open` (`PlanningStatus.planningOpen`)**:
   - The user has configured a deadline and the current wall-clock time has **not** yet reached the cutoff for the target day.
   - The student has full agency to add, edit, or remove scheduled occurrences.
   - If within the warning window (e.g. 1 hour before cutoff), prominent amber badges remind the student of the approaching deadline.

3. **`plan_complete` (`PlanningStatus.planComplete`)**:
   - Prior to the deadline, the student satisfied all 5 Plan-Completion criteria and explicitly confirmed their daily plan.
   - The exact completion timestamp (`completionRecordedAt`) is immutably recorded in SQLite preferences.
   - Once complete, the schedule is locked against casual procrastination edits, ensuring commitment integrity.

4. **`locked` (`PlanningStatus.locked`)**:
   - The planning deadline passed without an explicitly finalized, valid plan.
   - In-app scheduling for the target day is strictly frozen: new sessions cannot be scheduled and existing sessions cannot be moved.
   - The user interface enters a defensive lock state alerting the user that the deadline expired.
   - Unlocking requires an intentional, auditable override flow.

5. **`recovery_required` (`PlanningStatus.recoveryRequired`)**:
   - The application detected temporal discrepancies, time-travel anomalies (e.g. device clock manually set backwards), or ambiguous offline synchronization states where the valid status cannot be determined with cryptographic confidence.
   - The system prevents silent bypasses by entering recovery mode, requiring reconciliation before normal enforcement resumes.

---

## 2. The 5 Plan-Completion Rules

A plan is **only considered complete (`planComplete`)** when all 5 of the following criteria are simultaneously satisfied:

### Rule 1: Explicit User Confirmation
- A plan is **never marked complete automatically or by default**.
- The student must navigate the daily planning flow and explicitly tap the "Confirm & Lock Plan" action.
- Implicit passage of time never constitutes a plan.

### Rule 2: Minimum Non-Empty Valid Schedule
- A selected day's schedule **must contain at least one valid, active scheduled session**.
- An empty calendar day cannot be finalized as a completed study plan.
- If a student has no scheduled commitments, they must explicitly schedule their intended focus or rest block rather than leaving the day unaddressed.

### Rule 3: Validated Intra-Day Temporal Boundaries
- Every included occurrence must have unambiguous, non-null start and end times ($S < E$).
- All occurrences must start and end on the target calendar day (enforcing the Phase 6 Midnight Crossover policy).
- No zero-duration or reverse-time occurrences ($S \ge E$) are permitted.

### Rule 4: Zero Prohibited Conflicts
- The plan must be free of unresolved, illegal overlapping commitments.
- While the user has autonomy during drafting to acknowledge warnings, final confirmation requires all critical conflicting intervals to be resolved or explicitly confirmed under system safety rules.

### Rule 5: Immutable Timestamped Persistence
- Upon confirmation, the exact instant of submission is persisted in SQLite (`completionRecordedAt = DateTime.now().toUtc()`).
- This record serves as auditable proof that the plan was locked *before* the configured deadline, providing tamper-resistant telemetry for student compliance.
