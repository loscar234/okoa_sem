# OKOA SEM — Phase 8: Enforcement Readiness Audit

**Audit Date**: October 19, 2026  
**Auditor**: Carlos Nduva  
**Branch**: `main` (Clean working tree)  

---

## 1. Executive Summary

Phase 8 introduces the **Active Enforcement Engine**, which bridges OKOA SEM's scheduling domain with native Android operating system services ([`AccessibilityService`](file:///c:/Project/okoa_sem/apps/mobile/android/app/src/main/kotlin/com/okoasem/mobile/EnforcementAccessibilityService.kt), `USAGE_STATS`, and foreground/overlay intervention). When a scheduled focus session begins, the system must actively block distracting apps on the student's physical device based on the specific task's enforcement rules.

This audit inspects the existing foundations built across Phases 2 through 7, identifies architectural gaps, and defines the blueprint to prevent duplicate scheduling or enforcement logic.

---

## 2. Foundation Inspection & Analysis

### 2.1 Schedule Data Layer (`apps/mobile/lib/features/schedules/`)
- **Current State**:
  - [`ScheduleOccurrenceEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_occurrence_entity.dart) stores `actualStartTime`, `actualEndTime`, `scheduledDate`, and `status`.
  - [`LocalScheduleRepositoryImpl`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/data/repositories/local_schedule_repository_impl.dart) provides `getOccurrencesForDate()`, `getValidDailyPlan()`, and `getOverlappingOccurrences()`.
- **Identified Gap**:
  - There is currently **no optimized query** to answer: *"Which scheduled occurrence is currently active right now ($S \le \text{now} < E$)?"*
  - `getOverlappingOccurrences()` only checks occurrence boundaries without joining `localTasks` to verify whether the parent task is archived (`isArchived == false`), nor does it resolve the associated task's enforcement configuration.
  - **Remediation**: Add `getActiveOccurrenceAt(DateTime timestamp)` or `getCurrentEnforcingSession()` to `ScheduleRepository`.

---

### 2.2 Task Configuration Layer (`apps/mobile/lib/features/tasks/`)
- **Current State**:
  - [`TaskEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/domain/entities/task_entity.dart) supports `TaskType.application`, `TaskType.time`, and `TaskType.movement`.
  - [`LocalTasks`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart) in Drift SQLite defines columns: `id`, `title`, `description`, `taskType`, `isArchived`, `synced`, `createdAt`, `updatedAt`.
- **Identified Critical Gap**:
  - **Neither `TaskEntity` nor `LocalTasks` possesses a field to store selected package names / restricted applications** (e.g. `List<String> restrictedApps` or `TextColumn get restrictedApps`).
  - When a student creates an `application`-type task, there is currently no schema mechanism to store *which* applications must be blocked or allowed during that task.
  - **Remediation**: Enhance `TaskEntity` and `LocalTasks` with `restrictedApps` (serialized as a JSON string array in Drift SQLite).

---

### 2.3 Planning Lock vs. Real-Time Enforcement Separation
- **Current State**:
  - Phase 7 introduced [`DailyPlanController`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/presentation/controllers/daily_plan_controller.dart) and [`PlanningStatus`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/domain/entities/planning_status.dart) (`notConfigured`, `planningOpen`, `planComplete`, `locked`, `recoveryRequired`).
  - Phase 3 scaffolded [`EnforcementStateEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/enforcement/domain/entities/enforcement_state_entity.dart) with [`EnforcementMode`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/enforcement/domain/entities/enforcement_state_entity.dart) (`idle`, `focus`, `strict`, `violated`).
- **Confirmation**:
  - The planning lock and real-time app enforcement are **cleanly separated concerns**:
    - **Planning Lock (Phase 7)**: Operates at the *daily calendar deadline* layer (e.g. 21:00 cutoff before target date). It controls whether tomorrow's schedule can be created or edited.
    - **Real-Time Enforcement (Phase 8)**: Operates at the *intra-day temporal window* layer (e.g. 09:00–11:00 today). It evaluates current time against active occurrences and instructs Android native services to block third-party packages.
  - There is zero conflict or duplicate state modeling between them.

---

### 2.4 Local Persistence & Offline Autonomy
- **Current State**:
  - Drift SQLite (`AppDatabase`) operates 100% offline via local SQLite file storage (`NativeDatabase.createInBackground`).
  - No network connectivity is required for schedule evaluation, daily plan validation, or deadline calculations.
- **Confirmation**:
  - Once `restrictedApps` is added to `LocalTasks`, Drift SQLite will hold 100% of all data necessary for autonomous, zero-network enforcement.

---

### 2.5 Android Native & Platform Boundary
- **Android Configuration (`AndroidManifest.xml` & `res/xml/`)**:
  - [`EnforcementAccessibilityService`](file:///c:/Project/okoa_sem/apps/mobile/android/app/src/main/kotlin/com/okoasem/mobile/EnforcementAccessibilityService.kt) is declared with `android.permission.BIND_ACCESSIBILITY_SERVICE` and `@xml/accessibility_service_config`.
  - `BootReceiver` is declared with `BOOT_COMPLETED`.
  - Required permissions (`PACKAGE_USAGE_STATS`, `SYSTEM_ALERT_WINDOW`, `RECEIVE_BOOT_COMPLETED`) are already registered.
- **Identified Native Gaps**:
  1. **Hardcoded Blocklist in POC Service**:
     - `EnforcementAccessibilityService.kt` currently holds a static hardcoded set: `var restrictedPackages: MutableSet<String> = mutableSetOf("com.android.chrome")`.
     - It lacks dynamic synchronization with Flutter.
  2. **MethodChannel Incompleteness**:
     - `MainActivity.kt` defines `com.okoasem/enforcement_channel`, but only implements:
       - `"isAccessibilityServiceEnabled"`
       - `"setEnforcementActive"` (boolean toggle)
     - It has **no method to update the package list** (e.g. `"setRestrictedPackages"` or `"updateEnforcementPolicy"`).
  3. **Flutter Platform Service Gap**:
     - [`PlatformCapabilityService`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/platform/platform_capability_service.dart) only handles permission status queries.
     - There is no platform service or bridge in Dart to push dynamic enforcement commands or listen to native block/eject events.

---

## 3. Categorized Findings Summary

```
┌────────────────────────────────────────────────────────────────────────┐
│ Existing Ready Components                                              │
├────────────────────────────────────────────────────────────────────────┤
│ • AppDatabase with occurrences, templates, and preferences tables      │
│ • EnforcementStateEntity domain model (idle, focus, strict, violated)  │
│ • Manifest permissions (ACCESSIBILITY, USAGE_STATS, SYSTEM_ALERT)     │
│ • Basic EnforcementAccessibilityService structure with HOME action     │
│ • Planning lock state machine and lifecycle reconciliation             │
└────────────────────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────────────────┐
│ Missing Components & Architecture Gaps                                 │
├────────────────────────────────────────────────────────────────────────┤
│ 1. TaskEntity & LocalTasks: Missing `restrictedApps` field             │
│ 2. ScheduleRepository: Missing `getActiveOccurrenceAt(now)` query     │
│ 3. MethodChannel: Missing `setRestrictedPackages([packages])`          │
│ 4. Kotlin Service: Hardcoded "com.android.chrome" must be dynamic      │
│ 5. Dart Platform Bridge: Need EnforcementPlatformService               │
│ 6. Real-Time State Controller: Need EnforcementController & Engine     │
│ 7. In-App Intervention UI: Need full-screen blocking overlay response  │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 4. Dependencies & Technical Risks

1. **Android OEM Background Process Management**:
   - Aggressive battery optimizations (e.g. Samsung OneUI, Xiaomi MIUI) may terminate background processes or accessibility services.
   - *Mitigation*: Persist active enforcement state in Android `SharedPreferences` so the accessibility service can self-restore independently of Flutter engine lifecycle.
2. **Package Visibility on Android 11+ (API 30+)**:
   - Querying or detecting arbitrary apps requires `<queries>` elements in `AndroidManifest.xml`.
   - *Mitigation*: Ensure `AndroidManifest.xml` includes `<queries>` or the required package intents for application discovery.
3. **Clock Manipulation during Enforcement**:
   - Students could alter system clock during an active session to exit the enforcement window early.
   - *Mitigation*: Use `TimeService` with elapsed real-time checks and record tamper telemetry.

---

## 5. Recommended Implementation Order (Tasks 2–8)

Based on these audit findings, the optimal sequence for Phase 8 is:

1. **Task 2: Task-to-Application Binding & Schema Expansion**:
   - Add `restrictedApps` (`List<String>`) to `TaskEntity` and `LocalTasks` in SQLite.
   - Update task form and mappers.
2. **Task 3: Dynamic Platform Channel & Native Receiver**:
   - Implement `setRestrictedPackages` in `MainActivity.kt` and `EnforcementAccessibilityService.kt`.
   - Create `EnforcementPlatformService` in Flutter.
3. **Task 4: Active Occurrence Resolution & Policy Evaluator**:
   - Add `getActiveOccurrenceAt()` to `ScheduleRepository`.
   - Build `EnforcementPolicyEvaluator` domain service to compute the active blocklist for the current instant.
4. **Task 5: Real-Time Enforcement Engine & State Machine**:
   - Implement `EnforcementController` (`AsyncNotifier<EnforcementStateEntity>`).
   - Coordinate timer ticks, lifecycle events (`AppLifecycleState.resumed`), and policy syncing.
5. **Task 6: Violation Interception & Blocking Overlay UI**:
   - Build the dedicated "Session in Progress" blocking overlay screen in Flutter.
   - Handle native block intent payloads forwarded from `MainActivity.kt`.
6. **Task 7: Dashboard Integration & End-to-End Verification**:
   - Wire enforcement status into the main dashboard.
   - Comprehensive test suite covering active enforcement, app switches, and edge cases.
7. **Task 8: Document, Test, and Close Phase 8**:
   - Consolidate enforcement documentation, verify 100% test passes, and close Phase 8.
