# OKOA SEM — Phase 9: Movement Task Policy & State Engine

**Date**: October 19, 2026  
**Auditor**: Carlos Nduva  
**Status**: Implemented & Verified  

---

## 1. Overview

Phase 9 establishes the **Movement-Based Task Verification System** for OKOA SEM. While academic focus sessions are safeguarded through app-blocking in Phase 8, movement sessions encourage and verify student physical activity—such as walking, jogging, campus transit, and well-being breaks.

The movement engine is built upon deterministic, privacy-preserving, and battery-efficient principles:
- **Low-Power Sensor Operation**: Uses the hardware step counter (`Sensor.TYPE_STEP_COUNTER`) via the Android Sensor Framework, eliminating high-drain GPS usage.
- **Privacy by Design**: Tracks aggregate step counts during the scheduled occurrence without logging geographic coordinates or movement trajectories.
- **Deterministic Verification**: Establishes objective mathematical criteria for task completion, persisting verified completion records in SQLite.
- **Complete System Isolation**: Operates independently of the application enforcement engine and planning lock policies.

---

## 2. Supported Movement Task Types

OKOA SEM supports three categories of movement tasks, with **Step-Target** prioritized for the MVP release:

| Task Type | Core Metric | Configuration Parameters | Completion Evaluation | MVP Status |
|---|---|---|---|---|
| **Step-Target** | Cumulative step count | `targetSteps` (e.g., 2,000 steps), `allowEarlyCompletion` (default: `true`) | $\Delta \text{Steps}_{\text{session}} \ge \text{targetSteps}$ | **MVP Primary** |
| **Movement-Duration** | Active movement time | `minimumQualifyingDurationMinutes` (e.g., 30 mins) | $\text{ElapsedActiveMinutes} \ge \text{duration}$ | Phase 9 Extension |
| **Continuous Movement** | Steps + Minimum Duration | `targetSteps` + `minimumQualifyingDurationMinutes` | Both step and duration thresholds met | Phase 9 Extension |

---

## 3. The 9 Movement Session Lifecycle States

The execution and verification of a movement session is governed by [`MovementSessionStatus`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/movement/domain/entities/movement_session_status.dart):

```mermaid
stateDiagram-v2
    [*] --> notStarted
    notStarted --> ready : Scheduled Window Arrives
    ready --> tracking : Session Started (Sensors Online)
    ready --> sensorUnavailable : Sensor Missing / Permission Denied
    sensorUnavailable --> ready : Permission Granted / Sensor Recovered
    tracking --> paused : User Pause / Inactivity
    paused --> tracking : User Resume
    tracking --> interrupted : App Process Terminated / Reboot
    interrupted --> tracking : App Resume / Checkpoint Restored
    interrupted --> needsReconciliation : Discrepancy Detected
    needsReconciliation --> tracking : Reconciled with Checkpoint
    tracking --> completed : Goal Reached (ΔSteps >= Target)
    tracking --> missed : Window Expires (Target Unmet)
    paused --> missed : Window Expires While Paused
    completed --> [*]
    missed --> [*]
```

### State Definitions & Error Recovery

1. **`notStarted`**:
   - The scheduled movement window has not arrived yet ($t < \text{StartTime}$).
   - Native sensor listeners remain unallocated to save device battery.
2. **`ready`**:
   - The session window is active or imminent ($t \ge \text{StartTime}$).
   - Onboard sensor availability and `ACTIVITY_RECOGNITION` permissions are confirmed.
3. **`tracking`**:
   - Active tracking is in progress. The step counter listener is registered, streaming hardware step updates and accumulating session progress.
4. **`paused`**:
   - Temporarily suspended by the student (e.g. pausing during a campus walk). Sensor listeners are paused or throttled; accumulated progress is retained.
5. **`completed`**:
   - The step target has been verified as met by onboard sensors.
   - An immutable record is stored in [`LocalCompletionRecords`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart#L77) with `isVerifiedBySystem: true`.
6. **`missed`**:
   - The scheduled time window elapsed without meeting the required step target.
   - Stored in `LocalCompletionRecords` with `status: missed` and `isVerifiedBySystem: true`.
7. **`interrupted`**:
   - The application was force-closed or background-killed by the OS during tracking.
   - **Protection Rule**: The session is **not marked as missed**. Upon app relaunch, the system loads the last persisted checkpoint and resumes tracking.
8. **`sensorUnavailable`**:
   - The device hardware step counter is absent or `ACTIVITY_RECOGNITION` permission was denied/revoked.
   - **Protection Rule**: Distinguishes hardware/permission limitations from student negligence. The student is alerted with permission-recovery guidance without destroying progress.
9. **`needsReconciliation`**:
   - A step-counter discrepancy occurred (e.g., the device rebooted mid-session, resetting cumulative hardware sensor registers).
   - System prompts reconciliation against the last recorded SQLite checkpoint.

---

## 4. Deterministic Completion Rules

### Step-Target Math Formula
Because Android's `Sensor.TYPE_STEP_COUNTER` reports cumulative steps since device boot, session steps are calculated using a baseline snapshot:

$$\Delta \text{Steps}_{\text{session}} = \text{SensorSteps}_{\text{current}} - \text{SensorSteps}_{\text{baseline}}$$

### Verification Logic
A movement task is verified as completed when:

$$\Delta \text{Steps}_{\text{session}} \ge \text{TargetSteps} \quad \land \quad \text{ElapsedMinutes} \ge \text{MinimumQualifyingDurationMinutes}$$

### Early Completion Policy
- If `allowEarlyCompletion == true` (default for MVP): As soon as $\Delta \text{Steps}_{\text{session}} \ge \text{TargetSteps}$, the session transitions to `completed`, releases sensor listeners, and registers a verified completion record.
- If `allowEarlyCompletion == false`: The user is encouraged to continue moving until the scheduled window expires, provided the target has been satisfied.

---

## 5. System Isolation Guarantee

> [!IMPORTANT]
> **Enforcement & Planning Lock Isolation**
>
> 1. **No Application Interception**: Movement tasks are strictly excluded from [`EnforcementPolicyEngine`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/enforcement/domain/services/enforcement_policy_engine.dart). The native Accessibility Service will **never** restrict apps or eject to the home screen during a movement task.
> 2. **No UI Lockout**: Unlike the Daily Planning Lock, a movement task does not disable or restrict navigation within OKOA SEM.
> 3. **Non-Conflicting Coexistence**: If a student schedules a concurrent application-restricted study session and a movement session, the application engine enforces app restrictions while the movement engine tracks steps in parallel.

---

## 6. Database Schema Evolution (Version 5)

To support movement configurations alongside existing time and application tasks, Drift SQLite table `LocalTasks` was upgraded to `schemaVersion: 5`:

```sql
ALTER TABLE local_tasks ADD COLUMN movement_config TEXT;
```

- **Backward Compatibility**: Existing records for `TaskType.time` and `TaskType.application` have `movement_config = NULL`.
- **Serialization**: Stored as a compact JSON string decoded by [`TaskEntityMapper`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/data/mappers/task_mapper.dart) into [`MovementTaskConfiguration`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/movement/domain/entities/movement_task_configuration.dart).
- **Migration Suite**: Tested and validated across all schema upgrade paths: v1 $\to$ v5, v2 $\to$ v5, v3 $\to$ v5, and v4 $\to$ v5.
