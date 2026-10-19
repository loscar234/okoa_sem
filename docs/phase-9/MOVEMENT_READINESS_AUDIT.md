# OKOA SEM — Phase 9: Movement-Detection Readiness Audit

**Audit Date**: October 19, 2026  
**Auditor**: Carlos Nduva  
**Branch**: `main` (Clean working tree)  
**Status**: Completed  

---

## 1. Executive Summary

Phase 9 introduces **Movement-Based Task Verification** to OKOA SEM. While Phase 8 established the **Active Enforcement Engine** (interception and restriction of distracting applications during academic study sessions), Phase 9 addresses the physical and well-being commitments of students: walking, jogging, active commuting, and physical breaks.

A movement task in OKOA SEM must be verifiable: when a student schedules a movement session (e.g., "Afternoon Walk — 1,500 Steps"), the application must reliably track movement progress, verify goal completion through onboard device sensors, and record immutable verification outcomes against the scheduled occurrence—without draining battery through continuous GPS or invading user privacy.

This audit inspects the existing foundations from Phases 3 through 8, identifies architectural and schema gaps, establishes the sensor strategy, and outlines the implementation roadmap for Tasks 2 through 8.

---

## 2. Foundation Inspection & Analysis

### 2.1 Task & Schedule Domain Models (`apps/mobile/lib/features/tasks/` & `schedules/`)

- **Current State**:
  - [`TaskType`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/task_entity.dart#L2) enum already defines `time`, `application`, and `movement`.
  - [`TaskEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/task_entity.dart#L16) currently stores: `id`, `title`, `description`, `taskType`, `restrictedApps`, `permittedApps`, `isArchived`, `createdAt`, `updatedAt`.
  - [`ScheduleOccurrenceEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_occurrence_entity.dart) links to [`ScheduleTemplateEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_template_entity.dart) via `templateId`, which links to `TaskEntity` via `taskId`.
  - [`LocalScheduleRepositoryImpl`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/data/repositories/local_schedule_repository_impl.dart) provides `getActiveOccurrenceAt(DateTime timestamp)` and `getActiveOccurrencesAt(DateTime timestamp)` to query sessions active at the current moment.
- **Identified Gaps**:
  1. **Missing Movement Target Configuration**: `TaskEntity` does not have a field to specify movement targets (e.g. `stepTarget: int?` or `targetSteps: int?`).
  2. **UI Configuration Omission**: In [`TaskFormScreen`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/presentation/screens/task_form_screen.dart), selecting `TaskType.movement` displays no target input fields (unlike `TaskType.application`, which presents the restricted app selector).
  3. **Task Metadata Storage**: Drift SQLite table `LocalTasks` (schema v4) does not possess a column for movement parameters.

---

### 2.2 Enforcement Architecture Separation (`apps/mobile/lib/features/enforcement/`)

- **Current State**:
  - [`EnforcementPolicyEngine`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/enforcement/domain/services/enforcement_policy_engine.dart#L36) strictly evaluates:
    ```dart
    final applicationTasks = relatedTasks
        .where((t) => t.taskType == TaskType.application && !t.isArchived)
        .toList();
    if (applicationTasks.isEmpty) {
      return const EnforcementPolicyResult.idle();
    }
    ```
- **Confirmation**:
  - Movement tasks (`TaskType.movement`) are **strictly excluded** from app restriction evaluation.
  - A student actively executing a movement task will never have their device applications blocked unless an overlapping, concurrent `TaskType.application` task is scheduled. The systems are cleanly decoupled.

---

### 2.3 Android Native Layer & Permissions (`apps/mobile/android/`)

- **Current State**:
  - [`AndroidManifest.xml`](file:///c:/Project/okoa_sem/apps/mobile/android/app/src/main/AndroidManifest.xml) contains `<uses-permission android:name="android.permission.ACTIVITY_RECOGNITION" />`.
  - Location permissions (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`) are declared, but no sensor features are registered.
  - [`MainActivity.kt`](file:///c:/Project/okoa_sem/apps/mobile/android/app/src/main/kotlin/com/okoasem/mobile/MainActivity.kt) manages `com.okoasem/enforcement_channel` and `com.okoasem/platform_capabilities`.
- **Identified Gaps**:
  1. **Missing Hardware Feature Declarations**: Manifest lacks `<uses-feature android:name="android.hardware.sensor.stepcounter" android:required="false" />` and step detector declarations.
  2. **Zero Native Sensor Code**: There is no Kotlin `SensorEventListener`, no `SensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)`, and no platform channel (e.g., `com.okoasem/movement_sensor`) to stream hardware step count events to Flutter.
  3. **Android 10+ (API 29+) Runtime Permission**: `android.permission.ACTIVITY_RECOGNITION` requires explicit runtime permission request on modern Android devices before step counter sensors deliver data.

---

### 2.4 Persistence & Completion Tracking (`apps/mobile/lib/core/database/`)

- **Current State**:
  - Drift SQLite [`AppDatabase`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart) is at `schemaVersion: 4`.
  - [`LocalCompletionRecords`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart#L77) persists verified completion outcomes (`id`, `occurrenceId`, `status`, `isVerifiedBySystem`, `recordedAt`).
  - [`CompletionRecordEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/completion_record_entity.dart) maps these records into domain models.
- **Identified Gaps**:
  1. **Intermediate Progress Tracking**: There is no persistence mechanism for in-flight movement session progress (e.g., baseline sensor steps at session start, accumulated steps, active duration, paused/resumed state). If the student navigates away or backgrounding restarts the Flutter isolate, in-memory progress would be lost.
  2. **Remediation**: Implement a checkpoint mechanism (using `AppPreferences` or a dedicated repository) keyed by `occurrenceId` to store `baselineSteps`, `currentSteps`, and `targetSteps`.

---

## 3. Selected Sensor Approach

To guarantee battery efficiency, device longevity, indoor reliability, and user privacy, the following sensor strategy is adopted:

### 3.1 Hardware Step Counter (`Sensor.TYPE_STEP_COUNTER`) via Android SensorManager
- **Energy Efficiency**: The hardware step counter runs on ultra-low-power dedicated sensor hubs (DSP / micro-controller), consuming $< 1\text{ mW}$ compared to GPS receivers which consume $50 - 150\text{ mW}$.
- **Indoor Reliability**: University students frequently walk between lecture halls, inside libraries, and across campus buildings where GPS satellite signal is erratic or completely blocked.
- **Privacy Preservation**: Step counts provide objective verification of physical activity without tracking student geographic coordinates, campus movements, or location history.

### 3.2 Baseline Offset Calculation
The Android `TYPE_STEP_COUNTER` reports cumulative steps taken since the device was last booted. To measure steps taken during a specific scheduled occurrence:
$$\Delta \text{Steps}_{\text{session}} = \text{SensorSteps}_{\text{current}} - \text{SensorSteps}_{\text{baseline}}$$
- When an occurrence starts (or tracking begins), the initial reading is captured as `SensorSteps_{\text{baseline}}`.
- The session is verified as completed when:
$$\Delta \text{Steps}_{\text{session}} \ge \text{TargetSteps}$$

### 3.3 Sensor Fallback Strategy
For devices or virtual environments lacking a hardware step counter:
1. Primary: `Sensor.TYPE_STEP_COUNTER` (Hardware accumulated counter).
2. Secondary Fallback: `Sensor.TYPE_STEP_DETECTOR` (Discrete single-step trigger events).
3. Test Harness / Virtual Device: Simulated pedometer interface accessible via platform channel mock for deterministic unit and widget testing.

---

## 4. Implementation Roadmap (Phase 9: Tasks 2–8)

```
┌────────────────────────────────────────────────────────┐
│ Task 2: Movement Task Model & Target Configuration    │  • Add stepTarget to TaskEntity & schema v5.
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│ Task 3: Task Creation UI for Movement Goals            │  • Add Step Target input to TaskFormScreen.
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│ Task 4: Kotlin Step-Sensor Platform Channel            │  • Implement SensorManager step listener,
│                                                        │    event channel, & runtime permission.
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│ Task 5: Movement Tracking Controller & Session Engine  │  • Riverpod MovementTrackingController,
│                                                        │    baseline offset math, checkpointing.
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│ Task 6: Completion Verification & Outcome Persistence  │  • Verify target completion, persist into
│                                                        │    LocalCompletionRecords (verified).
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│ Task 7: Movement Session UI & Live Progress Ring       │  • Spatial Dark live movement screen,
│                                                        │    progress ring, step counters, celebration.
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│ Task 8: Regression Testing & Phase Closure             │  • Full test suite (275+ tests),
│                                                        │    PHASE_9_COMPLETION_REPORT.md, sign-off.
└────────────────────────────────────────────────────────┘
```

---

## 5. Conclusion

The audit confirms that OKOA SEM has a robust architectural foundation capable of supporting movement tasks with minimal intrusion:
- `TaskType.movement` already exists and is safely decoupled from `EnforcementPolicyEngine`.
- Schedule retrieval and completion verification models (`LocalCompletionRecords`) are already present.
- The remaining tasks will integrate the hardware step-counter platform channel, enrich task configuration with step targets, implement the session tracking state engine, and deliver an intuitive live progress interface.
