# OKOA SEM — Phase 10 Override, Emergency Access, and Reconciliation Readiness Audit

**Document Version**: 1.0.0  
**Date**: October 19, 2026  
**Auditor**: Carlos Nduva  
**Status**: 100% COMPLETE & VERIFIED  

---

## 1. Executive Summary

Phase 10 of the OKOA SEM project introduces **Temporary Override Mechanisms, Emergency Break-Glass Access, and Enforcement Reconciliation**.

While Phases 8 and 9 established strict, automated application restriction and movement verification during scheduled study windows, real-world university environments demand flexibility for legitimate academic exceptions and critical safety emergencies. Without a well-governed, non-destructive override mechanism, students face rigid lockouts during urgent situations, leading to device frustration or complete uninstallation of accessibility enforcement permissions.

The objective of Phase 10 is to introduce:
1. **Bounded Temporary Overrides**: Allow students a strictly limited daily quota (e.g., maximum 2 overrides per local calendar day, up to 15–30 minutes each) to temporarily suspend app restrictions.
2. **Break-Glass Emergency Access**: An unconstrained, high-friction emergency access mode for personal safety, urgent calls, or critical family events, accompanied by high-visibility local audit logging.
3. **Non-Destructive Enforcement Suspension**: Ensuring that activating an override or emergency access temporarily relaxes native app restrictions without deleting, corrupting, or modifying the underlying scheduled occurrences in SQLite.
4. **Resilient Expiration & Lifecycle Reconciliation**: Automatic re-enforcement when an override expires, even if the device was asleep, backgrounded, or rebooted during the override window.

This audit evaluates the codebase across Phases 3–9, identifies reusable components, pinpoints architectural gaps, and specifies the implementation roadmap for Tasks 2 through 8.

---

## 2. Comprehensive Audit of Existing Foundation (Phases 3–9)

The OKOA SEM codebase already provides significant architectural primitives that can be extended for Phase 10:

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                                 PHASE 3–9 ASSET MATRIX                                 │
├──────────────────────────┬─────────────────────────────────────┬───────────────────────┤
│ Component                │ Source File                         │ Readiness / Reuse     │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ EnforcementStatus Enum   │ enforcement_status.dart             │ Ready: 'overridden'   │
│                          │                                     │ state already exists  │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ EnforcementPolicyEngine  │ enforcement_policy_engine.dart      │ Ready: pure Dart set  │
│                          │                                     │ math (R, P sets)      │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ EnforcementController    │ enforcement_controller.dart         │ High: manages 30s     │
│                          │                                     │ sync & platform calls │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ EnforcementBridgeService │ enforcement_bridge_service.dart     │ Ready: push package   │
│                          │                                     │ snapshot to Android   │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ EnforcementAuditService  │ enforcement_audit_service.dart      │ Ready: 50-item FIFO   │
│                          │                                     │ ring buffer in SQLite │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ LocalOverrides Table     │ app_database.dart (Drift v5)        │ Partial: stores task  │
│                          │                                     │ edit justifications   │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ PreferencesRepository    │ preferences_repository.dart         │ Ready: supports daily │
│                          │                                     │ calendar-keyed values │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ TimeService              │ time_service.dart                   │ Ready: wall-clock     │
│                          │                                     │ now() and timezone    │
├──────────────────────────┼─────────────────────────────────────┼───────────────────────┤
│ RestrictionScreen        │ restriction_screen.dart             │ Ready: UI canvas for  │
│                          │                                     │ override action entry │
└──────────────────────────┴─────────────────────────────────────┴───────────────────────┘
```

### 2.1 Enforcement Policy Engine & Controller
- **`EnforcementStatus.overridden`**: Defined in [`enforcement_status.dart`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/enforcement/domain/entities/enforcement_status.dart#L9-L10). Currently unused during evaluation.
- **`EnforcementPolicyEngine`**: Pure Dart class computing mathematical union of restricted packages ($R = \bigcup R_i$) and permitted packages ($P = (\bigcup P_i) \setminus R$). It currently evaluates only `activeOccurrences` and `relatedTasks`.
- **`EnforcementController`**: Evaluates schedule every 30 seconds and on demand. It pushes restricted packages to Android via `platformService.updateRestrictedPackages(safeRestricted.toList())` and `platformService.setEnforcementActive(shouldBeActive)`.

### 2.2 Bounded Diagnostic Audit Service
- **`EnforcementAuditService`**: Implements a 50-event FIFO ring buffer in `PreferencesRepository` under key `enforcement_diagnostic_audit_logs`.
- **Privacy Rules**: Strictly logs non-sensitive diagnostics (`eventCategory`, `timestamp`, `packageIdentifier`, `taskId`, `outcome`, `serviceOperational`). No keystrokes, personal messages, or accessibility node trees are ever captured.
- **Extensibility**: Ready to accommodate override categories: `override_requested`, `override_granted`, `override_expired`, `emergency_access_activated`, `emergency_access_deactivated`.

### 2.3 Drift SQLite Database & Preferences Repository
- **`LocalOverrides` Table**: Defined in Drift schema: `id`, `taskId`, `reason`, `createdAt`. In Phase 3, this was used to record plan modifications. However, it lacks `occurrenceId`, `expiresAt`, `durationMinutes`, and override categorization (`temporary` vs `emergency`).
- **`PreferencesRepository`**: Implements calendar-keyed storage (e.g. `daily_plan_completed_$y$m$d`). This pattern can be mirrored to track daily override allowances (e.g. `daily_override_allowance_$y$m$d`) with automatic midnight resets.

### 2.4 Time & Calendar Reconciliation
- **`TimeService`**: Injected across Riverpod via `timeServiceProvider`. Provides deterministic local time and timezone strings.
- **`DeadlineEvaluator`**: Demonstrates strict calendar boundary handling and timezone mismatch validation.

### 2.5 Interception Presentation UI
- **`RestrictionScreen`**: Rendered whenever a restricted package is launched during an active focus session. Currently displays task context, scheduled end time, and a "Return to Focus Dashboard" button, but lacks controls for requesting an override or break-glass emergency unblock.

---

## 3. Gap Analysis & Missing Components

To achieve the requirements of Phase 10, the following components must be designed and constructed:

```
┌────────────────────────────────────────────────────────────────────────┐
│                        PHASE 10 GAPS & REQUIREMENTS                    │
├────────────────────────────────────────────────────────────────────────┤
│ 1. Domain Entities & Policies (Task 2)                                 │
│    • OverrideSession: active override state model.                     │
│    • DailyOverrideAllowance: quota tracker (e.g. max 2/day, used, rem).│
│    • OverrideType enum: temporary (e.g. 15m), emergency break-glass.   │
├────────────────────────────────────────────────────────────────────────┤
│ 2. Persistence & Allowance Repository (Task 3)                         │
│    • Storage of daily allowance keyed by local calendar day (YYYYMMDD).│
│    • Persistence of active in-flight override session across restarts. │
│    • Idempotent quota decrementation and query API.                    │
├────────────────────────────────────────────────────────────────────────┤
│ 3. Override Expiration & Lifecycle Engine (Task 4)                     │
│    • Real-time countdown timer tracking remaining override seconds.    │
│    • WidgetsBindingObserver resume reconciliation (detecting if        │
│      override expired while device was sleeping or backgrounded).      │
│    • Auto-expiration transition triggering re-enforcement.             │
├────────────────────────────────────────────────────────────────────────┤
│ 4. Break-Glass Emergency Access Service (Task 5)                       │
│    • Unconditional app unblock mechanism with intentional friction     │
│      (confirmation dialog, reason prompt, safety disclaimer).          │
│    • Mandatory audit logging of emergency activations.                 │
├────────────────────────────────────────────────────────────────────────┤
│ 5. Enforcement Controller Integration (Task 6)                         │
│    • If active override or emergency is valid, EnforcementController   │
│      yields EnforcementStatus.overridden with empty restricted set.    │
│    • Pushes unblock to Android bridge without modifying SQLite         │
│      schedule occurrences.                                             │
├────────────────────────────────────────────────────────────────────────┤
│ 6. Presentation UI & Friction Controls (Task 7)                        │
│    • "Request Temporary Override" button on RestrictionScreen.         │
│    • Override request dialog displaying remaining daily quota.         │
│    • Break-glass emergency unblock modal.                              │
│    • Persistent "Override Active" floating banner on home/agenda with  │
│      live countdown and "Resume Focus Early" action.                   │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 4. Non-Destructive Override Integration Strategy

A critical architectural principle of OKOA SEM is that **overrides must never mutate the schedule**:

### 4.1 Schedule Occurrence Immutability
- Activating a temporary override or emergency access does **NOT** cancel, delete, or modify the active `ScheduleOccurrenceEntity` in SQLite.
- The scheduled focus window remains active ($S \le \text{now} < E$), and completion tracking continues normally.
- This ensures historical reporting and attendance analytics remain objective and tamper-proof.

### 4.2 State Machine Transition During Override
```
Normal State:
Active Occurrence Present ──► PolicyEngine: EnforcementStatus.active ──► Restricted Packages Pushed to OS

Override Activated:
Active Occurrence Present ──► Override Active Check (Valid) ──► PolicyEngine: EnforcementStatus.overridden
                                                             ──► Restricted Packages: [] (Empty Set)
                                                             ──► OS Bridge: setEnforcementActive(false)

Override Expired:
Active Occurrence Present ──► Override Expired ──► PolicyEngine: EnforcementStatus.active
                                               ──► Restricted Packages: Re-pushed to OS
                                               ──► OS Bridge: setEnforcementActive(true)
```

### 4.3 Anti-Circumvention & Bounded Allowance Rules
1. **Daily Quota Ceiling**: A student is granted a hard-capped allowance (default: 2 overrides per local calendar day).
2. **Fixed Duration Bounding**: Overrides are bounded to finite increments (e.g., 15 minutes, maximum 30 minutes). Once elapsed, re-enforcement is non-negotiable.
3. **Local Midnight Reset**: The allowance counter resets automatically at `00:00:00` in the user's local timezone.
4. **Break-Glass Accountability**: Emergency access is available even if the daily quota is exhausted, but requires intentional friction (typing confirmation, reviewing warning, and permanent recording in the local audit log).

---

## 5. Security, Privacy, and Performance Principles

1. **Local Autonomy**: All override checks, allowance tracking, and expiration timers execute 100% locally on the device without requiring cloud network round-trips.
2. **Crash & Reboot Protection**: The active override session expiration timestamp is persisted to SQLite preferences immediately upon activation. If the student restarts or reboots their phone during an override, the app checks `now.isBefore(expiresAt)` upon reboot:
   - If still within the window, the override remains active for the remaining duration.
   - If the window passed while the phone was off, enforcement re-engages immediately.
3. **Battery & Timer Efficiency**: Active override timers run as simple in-memory Dart `Timer` instances during foreground execution and rely on passive wall-clock difference calculations upon lifecycle resume, avoiding persistent CPU wakelocks.

---

## 6. Phase 10 Implementation Roadmap

```
┌────────────────────────────────────────────────────────────────────────────────┐
│                          PHASE 10 TASK EXECUTION ORDER                         │
├───────┬────────────────────────────────────────────────────────────────────────┤
│ Task  │ Description                                                            │
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **1** │ **Audit Phase 8 and Phase 9 readiness** (THIS TASK)                    │
│       │ Document existing assets, gaps, and integration strategy.              │
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **2** │ **Define override models, allowances, and semantic rules**             │
│       │ Create OverrideSession, DailyOverrideAllowance, and pure Dart policies.│
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **3** │ **Build override and allowance persistence layer**                     │
│       │ Implement OverrideRepository backed by Drift SQLite & Preferences.     │
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **4** │ **Implement expiration engine and lifecycle reconciliation**           │
│       │ Build countdown timer, background resume checks, and auto-expiration.  │
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **5** │ **Build break-glass emergency access service**                         │
│       │ Implement emergency activation with intentional friction and logging.  │
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **6** │ **Integrate overrides with EnforcementController & platform bridge**   │
│       │ Wire override status into policy evaluation and native unblocking.     │
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **7** │ **Build override UI, countdown banner, and restriction controls**      │
│       │ Add override buttons to RestrictionScreen and active floating banner.  │
├───────┼────────────────────────────────────────────────────────────────────────┤
│ **8** │ **Regression testing, device verification, and phase closure**         │
│       │ Full automated test suite verification, test plan, and sign-off.       │
└───────┴────────────────────────────────────────────────────────────────────────┘
```

---

## 7. Audit Conclusion

The OKOA SEM foundation built across Phases 3–9 is robust, modular, and perfectly aligned for the Phase 10 override and emergency access architecture. The Clean Architecture separation between scheduling, policy evaluation, native platform interception, and bounded audit logging allows us to implement temporary overrides cleanly and non-destructively.

**Readiness Status**: **APPROVED TO PROCEED TO TASK 2**.
