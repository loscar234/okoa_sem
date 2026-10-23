# OKOA SEM — UI & Navigation Regression Test Audit

## Executive Summary
This document establishes the regression testing baseline and coverage analysis following the UI reorganization implemented in Tasks 2 through 6. The reorganization migrated the OKOA SEM mobile client from an unorganized Phase 3 debug layout to a modern 5-tab student workflow architecture (`Home`, `Tasks`, `Agenda`, `Focus`, `Settings`), isolated developer diagnostics behind guarded routes, and implemented an OLED dark theme with student-customizable accent colors.

---

## 1. Baseline Test Execution
- **Command**: `cd apps/mobile; flutter test`
- **Result**: `435 / 435 tests passed` (0 failures, 0 errors, 0 flaky)
- **Exit Code**: `0`
- **CI Quality Gates**:
  - `dart format --output=none --set-exit-if-changed .` (0 diffs)
  - `flutter analyze` (No issues found)
  - `flutter build apk --debug` (Build succeeded)
  - Device validation: Successfully deployed and executed on physical Infinix X6728B (Android 15, API 35) with Vulkan Impeller.

---

## 2. Existing Test Coverage Inventory

| Component / Subsystem | Test Files | Behaviors Covered |
|---|---|---|
| **Navigation & Shell** | `app_shell_scaffold_test.dart`, `navigation_recovery_test.dart` | 5 bottom navigation destinations, touch target $\ge 48\,\text{dp}$, branch switching, onboarding vs login vs session routing guards, offline session recovery. |
| **Home Dashboard** | `home_screen_test.dart` | Personalized greeting, today's schedule occurrence counters, completion percentage calculation, quick action buttons, planning deadline status banner, upcoming activity chronological sorting. |
| **Settings Screen** | `settings_screen_test.dart` | Accent palette rendering & persistence, deadline configuration display, device permissions routing, enforcement health status banner, account details, logout trigger, destructive deletion confirmation modal, responsive layout on 320px screens at 1.4x font scale. |
| **Developer Diagnostics** | `developer_diagnostics_separation_test.dart`, `phase_3_integration_test.dart` | Absence of dev controls on Home, release mode hiding of diagnostic controls, 7-tap version gesture activation, platform capability verification, release mode failure simulation guards, persistent SQLite task insertion. |
| **Enforcement & Overrides** | `override_audit_integration_test.dart`, `override_hardening_test.dart`, `emergency_access_test.dart`, `override_ui_test.dart` | Override request lifecycle, 15-minute expiry, daily quota limits (max 3), emergency access audit logging, deterministic clock reconciliation. |
| **Tasks & Planning** | `task_management_test.dart`, `daily_planning_screen_test.dart`, `local_task_repository_impl_test.dart` | Task CRUD, SQLite persistence via Drift, one-time schedule occurrences, tomorrow's plan creation, deadline locking. |
| **Theme & Appearance** | `app_theme_test.dart`, `theme_controller_test.dart`, `theme_persistence_test.dart` | OLED #000000 / #08080D dark foundation, anti-flash blank initial canvas, dynamic accent color propagation, database fallback. |

---

## 3. Coverage Gaps & Risk Analysis

### Gap 1: Deep Navigation & Predictable Back Stack Behavior (High Priority)
- **Risk**: When a student opens a child workflow from the Home dashboard (e.g., Quick Action `Log Task` $\to$ `/tasks/new` or `Schedule Study` $\to$ `/schedules/new/one-time` or `Plan Tomorrow` $\to$ `/planning`), Android system back or app bar back navigation must predictably return them to the Home dashboard without popping the entire application or corrupting shell state.
- **Current State**: Unit tests exist for tab tapping, but full round-trip sub-route navigation and back stack popping have not been asserted under `StatefulShellRoute`.

### Gap 2: Cross-Tab State Preservation (High Priority)
- **Risk**: A student enters search text or filters in the Tasks tab, switches to the Home tab to check their agenda, and switches back to the Tasks tab. The state must be preserved without resetting or re-querying from scratch.
- **Current State**: Tab switching is tested for visibility, but state preservation across tab switches is unverified.

### Gap 3: Reactive End-to-End Workflow: Task Creation $\to$ Dashboard Update (Medium Priority)
- **Risk**: When a user creates a new task or completes a schedule occurrence, the Home Dashboard's Today Progress ring and counts must update reactively without requiring an application restart.
- **Current State**: `home_screen_test.dart` tests static snapshots with mocked occurrences; dynamic reactivity via Riverpod stream subscription needs verification.

### Gap 4: Interactive Deadline Adjustment Flow (Medium Priority)
- **Risk**: In `DeadlineSettingsSection`, tapping the change button and selecting a new time must persist to `PreferencesRepository` and update the on-screen formatted time.
- **Current State**: Reading preferences is tested; the interactive time-picker save callback is not tested end-to-end.

### Gap 5: Release Guard Verification on Direct Invocations (Low Priority)
- **Risk**: Ensuring that `_triggerSimulatedFailure()` directly invoked in release mode logs an `AppLogger.instance.warning` and never displays a failure SnackBar.
- **Current State**: Tested via UI omission in release mode; direct callback protection should be explicitly verified.

---

## 4. Prioritized Test Implementation Plan

1. **`test/app/router/navigation_regression_test.dart`**:
   - Verify predictable back navigation from subroutes (`/tasks/new`, `/planning`, `/permissions`) back to the originating tab.
   - Verify that switching tabs preserves active subroute state where expected.
   - Verify parameterized subroute parsing (`/tasks/edit/:id`, `/schedule/:id`).
   - Verify that unauthorized deep linking to protected subroutes redirects to login.

2. **`test/features/dashboard/presentation/screens/dashboard_regression_test.dart`**:
   - Verify reactive updates: occurrence completed $\to$ dashboard progress counter increments dynamically.
   - Verify honest zero-state rendering (0 tasks, 0 occurrences) without fabricated statistics or division by zero.
   - Verify navigation callbacks for every Quick Action tile and section header link.

3. **`test/features/settings/presentation/settings_regression_test.dart`**:
   - Verify deadline update persistence through `PreferencesRepository`.
   - Verify permission recovery action deep linking to `/permissions`.
   - Verify programmatic release guard on `_triggerSimulatedFailure` ensuring no SnackBar or execution outside debug mode.
