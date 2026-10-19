# OKOA SEM — Phase 7: MVP Planning Policy Decisions

## Overview

The **Daily Planning Deadline** is an essential behavioral commitment device within OKOA SEM. It compels students to organize and commit to their study sessions for the following calendar day before a designated evening cutoff time. 

This document establishes the four foundational MVP Planning Policy decisions implemented in Phase 7.

---

## 1. Default Deadline Policy

### Initial Setup & User Configuration
- **Onboarding / Setup**: The student defines their preferred evening cutoff time during onboarding or via the Settings screen ([`DeadlineSettingsSection`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/settings/presentation/deadline_settings_section.dart)).
- **Configuration Entity**: Encapsulated in [`PlanningDeadlineConfig`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/domain/entities/planning_deadline_config.dart), which pairs a wall-clock `TimeOfDay(hour, minute)` with an explicit IANA timezone policy identifier (e.g. `'Africa/Nairobi'`).
- **Default Fallback**: If the user has not explicitly configured a custom deadline, the system sensible default is **21:00 (9:00 PM)** on the evening preceding the target planning day, evaluated against the device's local timezone.
- **Persistence**: Persisted as a structured JSON record in SQLite via [`PreferencesRepository.setDailyPlanningDeadline`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/preferences_repository.dart).

---

## 2. Completed Plan Criteria

A daily plan cannot be marked complete implicitly or with empty intentions. Under [`DailyPlanValidator`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/domain/services/daily_plan_validator.dart), a plan is valid for completion if and only if all of the following conditions are met:

1. **Explicit Confirmation**:
   - The user must explicitly trigger confirmation by tapping "Confirm Plan" in the UI. Time passing never auto-confirms a plan.
2. **Non-Empty Commitment**:
   - The plan must contain at least one valid, active scheduled session (`occurrences.isNotEmpty`).
   - Days with zero scheduled sessions are rejected as incomplete (`"Plan must contain at least one scheduled task."`).
3. **Active Task Integrity**:
   - All scheduled sessions must belong to active, non-archived tasks (`isArchived == false`).
   - Cancelled occurrences (`status == 'cancelled'`) are filtered out and do not count toward daily commitments.
4. **Intra-Day Temporal Boundaries**:
   - Every occurrence must strictly begin and end on the target calendar day ($S < E$).
   - Occurrences crossing midnight into another calendar day are rejected, enforcing the Phase 6 crossover policy.
5. **Zero Illegal Overlaps**:
   - All occurrences for the target day must have distinct, non-overlapping active intervals ($[S_i, E_i) \cap [S_j, E_j) = \emptyset$).
6. **Immutable Timestamp**:
   - Upon successful validation, the completion timestamp is immutably recorded in SQLite (`completionRecordedAt = now().toUtc()`).

---

## 3. Late Completion & Historical Integrity Policy

When a student fails to confirm a valid plan before the cutoff:

- **Automatic Lockout**: The target day immediately transitions to `PlanningStatus.locked`.
- **Permanent Missed Record**: The system permanently records the missed event in SQLite via `setDailyPlanMissed(targetDate, missedAtUtc)`.
- **Late Submission / Recovery**:
  - If late completion is subsequently authorized (or completed after deadline expiration), the user interface is unlocked once a valid plan satisfies all completeness criteria.
  - However, the `missedAt` audit timestamp is **never erased or overwritten**.
  - Historical accountability is preserved: reporting systems can accurately distinguish between plans confirmed on time versus plans submitted after the cutoff.

---

## 4. New Day Rollover & History Preservation

- **Calendar Day Normalization**: Planning state is strictly keyed by target calendar date (`DateTime(year, month, day)`).
- **Independent State Machine**: Each calendar day maintains an independent lifecycle. When the local wall-clock crosses midnight into a new date:
  - The new target day (e.g. tomorrow) evaluates as `PlanningStatus.planningOpen` under its own deadline window.
  - The previous day's state (whether `planComplete` or `locked`) is preserved intact in SQLite preferences.
- **Audit History**: All past daily plans, historical completion timestamps, and missed deadlines remain indefinitely queryable for progress tracking, behavioral analytics, and enforcement reporting.
