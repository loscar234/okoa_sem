# OKOA SEM — Phase 7: Deadline Reconciliation & Timezone Anomaly Handling

## Overview

A robust deadline enforcement engine cannot rely on volatile timers or uninterrupted execution in mobile environments. The operating system may suspend the process, terminate background tasks, or encounter user-initiated clock or timezone manipulations.

Phase 7 implements an **idempotent deadline evaluation and automatic reconciliation engine** that guarantees state consistency upon application boot, screen entry, and lifecycle resumption.

---

## 1. Idempotent Deadline Evaluation

### Mathematical Calculation (`DeadlineEvaluator`)
The exact deadline instant is deterministically computed via [`DeadlineEvaluator.calculateDeadline`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/domain/services/deadline_evaluator.dart):

$$\text{Deadline}(D) = (D - 1\text{ day}) \text{ at } (\text{hour}, \text{minute})$$

For example, if the student plans for Wednesday, October 21, and the deadline is configured for 21:00:
$$\text{Deadline} = \text{Tuesday, October 20 at 21:00:00}$$

### Evaluation Logic (`isDeadlinePassed`)
```dart
static bool isDeadlinePassed({
  required PlanningDeadlineConfig deadlineConfig,
  required DateTime targetDate,
  required DateTime currentLocalTime,
  String? currentTimeZone,
})
```
- **Timezone Integrity Check**: If `currentTimeZone` is supplied and differs from `deadlineConfig.timezonePolicy`, execution halts immediately with a [`TimezoneAnomalyException`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/errors/exceptions.dart).
- **Temporal Comparison**: Compares `currentLocalTime.isAfter(deadlineDateTime)`.
- **Idempotence**: Evaluating the deadline multiple times produces identical outcomes without causing duplicate disk writes or race conditions.

---

## 2. Automatic Lifecycle Reconciliation

### Resumed Trigger (`AppLifecycleState.resumed`)
In mobile operating systems, the app may stay in the background while the wall-clock passes the evening cutoff. In [`apps/mobile/lib/main.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/main.dart):

```dart
@override
void didChangeAppLifecycleState(AppLifecycleState state) {
  if (state == AppLifecycleState.resumed) {
    AppLogger.instance.info('App resumed: reconciling daily planning deadlines...');
    ref.invalidate(dailyPlanControllerProvider);
  }
}
```

When the app resumes:
1. `dailyPlanControllerProvider` is invalidated.
2. The controller rebuilds, queries the normalized SQLite records, and checks current local time via [`TimeService`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/utilities/time_service.dart).
3. If the deadline has expired and no completion timestamp exists, `setDailyPlanMissed(targetDate, now.toUtc())` is executed once and the state cleanly locks.

---

## 3. Timezone Anomaly Detection & Recovery

### Why Timezone Binding Matters
Students might deliberately alter their device timezone or system clock (e.g. switching from UTC+3 to UTC-5) to artificially gain extra hours before the planning deadline cutoff.

### Anomaly Handling Flow
1. **Detection**:
   When [`DeadlineEvaluator.isDeadlinePassed`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/domain/services/deadline_evaluator.dart) detects that the active system timezone does not match `deadlineConfig.timezonePolicy`:
   ```dart
   throw TimezoneAnomalyException(
     'Timezone anomaly detected: policy is ${deadlineConfig.timezonePolicy}, '
     'but device timezone is $currentTimeZone.',
   );
   ```
2. **State Transition**:
   - The controller catches `TimezoneAnomalyException` and transitions `DailyPlanEntity.status` to `PlanningStatus.recoveryRequired`.
   - **No Corrupting Writes**: The system does **not** mark the plan as missed or completed while in an ambiguous timezone state.
3. **UI Guidance & Recovery**:
   - The UI surfaces a warning badge: `RECOVERY REQUIRED` alongside instructions to restore proper device time settings.
   - An explicit action button `Re-check Timezone` (`Key('recheck_timezone_button')`) is presented.
   - Calling `reconcileState()` re-evaluates the environment; once the device clock/timezone matches the policy, the plan smoothly returns to `PlanningStatus.planningOpen` or evaluates against the true deadline.
