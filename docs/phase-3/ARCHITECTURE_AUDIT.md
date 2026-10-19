# OKOA SEM — Phase 3: Architecture Baseline Audit

**Date:** October 18, 2026  
**Auditor:** Carlos Nduva  
**Target Platform:** Android 15 (API 35, Native Kotlin + Flutter 3.47.4 / Dart 3.13.3)  
**Backend:** NestJS + PostgreSQL (Docker)  
**Document Status:** Approved Baseline Audit  

---

## 1. Executive Summary

Phase 2 established the empirical feasibility of active app enforcement (`AccessibilityService`), passive observation (`UsageStatsManager`), tamper-resistant movement tracking (Hardware Step Counter), and boot resilience (`BootReceiver`) on Android 15 (tested on Infinix X6728B).

This Phase 3 audit assesses the codebase state before transitioning from experimental proof-of-concept code into production application architecture. While POC artifacts were cataloged under `poc/android-enforcement/`, the main Flutter client (`apps/mobile`) remains directly coupled to POC code: `apps/mobile/lib/main.dart` is an experimental battery test UI, the native Android service contains hardcoded restricted packages, no local database or state management is installed, and the architecture directories (`core/`, `features/`, `shared/`) remain empty.

This document establishes the verified technical baseline, identifies structural debt, defines module boundaries, and frames the architectural decisions for Phase 3.

---

## 2. Verified Toolchain & Framework Baseline

| Component | Verified Version | Configuration / Status |
| :--- | :--- | :--- |
| **Git** | `2.55.0.windows.5` | Verified. `main` branch clean and synced with `origin/main`. |
| **Flutter SDK** | `3.47.4 (Channel stable)` | Verified via local CLI. Bundled Dart `3.13.3`. |
| **Dart SDK** | `3.13.3` | Strict type checking and null safety enforced. |
| **Android SDK / NDK** | Android API 35 (Android 15) | NDK r28c (28.2.13676358), `compileSdk = 35`, `minSdk = 24`. |
| **Java Runtime (JDK)** | OpenJDK 25.0.3 (Local) / Temurin 21 (CI) | Gradle builds target JVM 17 bytecode compatibility. |
| **Gradle** | `9.3.1` (Wrapper) | Android Gradle Plugin 8.9.1 / 9.0 compatibility mode. |
| **Node.js / npm** | `Node.js v26.8.2` / `npm 11.19.1` | Baseline for NestJS API in `apps/api`. |

---

## 3. Workspace Layout & Git Repository State

### 3.1 Git State
- **Active Branch:** `main` (commit `48d43f6`, working tree clean, synced with `origin/main`).
- **Protected Branch Enforcement:** PR-based merge policy (`docs/MERGE_POLICY.md`) requiring CI passes for Mobile, Backend, Android Native, and Security.

### 3.2 Directory Layout
```text
okoa_sem/
├── .github/
│   └── workflows/
│       ├── android-quality.yml   # Native Android assemble, lintDebug, unit tests
│       ├── backend-quality.yml   # NestJS test & build
│       ├── mobile-quality.yml    # Flutter pub get, dart format, analyze, test, build apk
│       └── security.yml          # Secret scanning and audit checks
├── apps/
│   ├── api/                      # NestJS backend baseline
│   │   ├── src/                  # app.controller, app.service, app.module, main.ts
│   │   └── package.json          # NestJS 11 dependencies
│   └── mobile/                   # Flutter mobile client
│       ├── android/              # Native Android wrapper and Kotlin enforcement layer
│       ├── lib/                  # Dart source code (currently only main.dart)
│       ├── test/                 # widget_test.dart (placeholder)
│       ├── analysis_options.yaml # Strict lint rules
│       └── pubspec.yaml          # Flutter dependencies
├── docs/
│   ├── phase-2/                  # Phase 2 experimental feasibility reports
│   ├── phase-3/                  # Phase 3 architectural blueprints and audit documents
│   └── ARCHITECTURE_LAYOUT.md    # Top-level module layout reference
├── packages/                     # Reserved for shared reusable monorepo libraries (empty)
└── poc/
    └── android-enforcement/      # Isolated Phase 2 POC code
        ├── lib/main_poc.dart
        └── src/main/kotlin/      # MainActivity_POC.kt, EnforcementAccessibilityService.kt, BootReceiver.kt
```

---

## 4. Mobile Application Inspection (`apps/mobile`)

### 4.1 Source Code (`apps/mobile/lib/`)
The directory tree currently contains four empty architecture directories:
- `lib/app/`: Empty.
- `lib/core/`: Empty.
- `lib/features/`: Empty.
- `lib/shared/`: Empty.

**Single Entry Point:** `lib/main.dart` (120 lines)
- Directly initializes a `MaterialApp` with dark theme (`0xFF080809`) and accent (`0xFFFF1493`).
- Sets `home: const BatteryTestScreen()`.
- Implements a monolithic `StatefulWidget` containing:
  - Direct instantiation of `MethodChannel('com.okoasem/enforcement_channel')`.
  - Local `setState` flags (`_isEnforcementActive`, `_isServiceAlive`).
  - Polling method `_checkService()` invoking native `'isAccessibilityServiceEnabled'`.
  - Action method `_toggleEnforcement()` invoking native `'setEnforcementActive'`.
  - Hardcoded UI displaying service alive/dead status and a toggle switch.

### 4.2 Dependencies Catalog (`pubspec.yaml`)
```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
```
**Dependency Deficits:**
- **State Management:** None installed (no Riverpod, BLoC, or Provider).
- **Offline / Local Database:** None installed (no Drift, SQLite, Isar, or Hive).
- **Networking / API:** None installed (no Dio or Http).
- **Dependency Injection:** None installed (no GetIt or injectable).
- **Routing / Navigation:** None installed (no go_router).
- **Device & Storage Utilities:** None installed (no shared_preferences, path_provider, flutter_secure_storage).

### 4.3 Analyzer & Lint Configuration (`analysis_options.yaml`)
- Inherits: `package:flutter_lints/flutter.yaml`.
- Analyzer Strict Mode:
  - `strict-casts: true`
  - `strict-inference: true`
  - `strict-raw-types: true`
- Elevated Errors (Warning level):
  - `unused_import`, `unused_local_variable`, `dead_code`, `always_declare_return_types`.
- Custom Enforced Rules:
  - `prefer_const_constructors`, `prefer_const_declarations`, `avoid_print`, `prefer_final_locals`, `unawaited_futures`, `always_declare_return_types`, `cancel_subscriptions`.

---

## 5. Android Native Platform Inspection (`apps/mobile/android`)

### 5.1 Android Manifest (`AndroidManifest.xml`)
- **Permissions Declared:**
  1. `android.permission.PACKAGE_USAGE_STATS` (Special access for passive foreground tracking)
  2. `android.permission.SYSTEM_ALERT_WINDOW` (Special access for full-screen lock overlay)
  3. `android.permission.RECEIVE_BOOT_COMPLETED` (Normal permission for device reboot recovery)
  4. `android.permission.ACTIVITY_RECOGNITION` (Runtime permission for hardware step counting)
  5. `android.permission.ACCESS_COARSE_LOCATION` (Runtime permission)
  6. `android.permission.ACCESS_FINE_LOCATION` (Runtime permission)
- **Application Components:**
  - `MainActivity`: SingleTop launch mode, hardware acceleration enabled.
  - `EnforcementAccessibilityService`:
    - Permission: `android.permission.BIND_ACCESSIBILITY_SERVICE`
    - Exported: `true`
    - Meta-data: `android.accessibilityservice` -> `@xml/accessibility_service_config`
  - `BootReceiver`:
    - Exported: `true`
    - Filters: `BOOT_COMPLETED`, `android.intent.action.QUICKBOOT_POWERON`

### 5.2 Native Kotlin Components
1. **`MainActivity.kt`**:
   - Implements `configureFlutterEngine(flutterEngine: FlutterEngine)`.
   - Channels: Single `MethodChannel("com.okoasem/enforcement_channel")`.
   - Handled calls:
     - `isAccessibilityServiceEnabled`: Queries `EnforcementAccessibilityService.isServiceRunning`.
     - `setEnforcementActive`: Sets `EnforcementAccessibilityService.isEnforcementActive`.
   - Missing bridges: No EventChannels registered for streaming blocked events, sensor readings, or lifecycle hooks.
2. **`EnforcementAccessibilityService.kt`**:
   - Subclass of `android.accessibilityservice.AccessibilityService`.
   - Companion object state: `isServiceRunning`, `isEnforcementActive`, `restrictedPackages`, `blockedAppCallback`.
   - **Hardcoded Restriction:** `var restrictedPackages: MutableSet<String> = mutableSetOf("com.android.chrome")`.
   - On `typeWindowStateChanged`:
     - Checks if incoming package is in `restrictedPackages`.
     - Ejects to home: `performGlobalAction(GLOBAL_ACTION_HOME)`.
     - Posts callback to Flutter engine if UI is active.
     - Launches lock Intent to `MainActivity` with `putExtra("blocked_package", packageName)`.
3. **`BootReceiver.kt`**:
   - Subclass of `BroadcastReceiver`.
   - Currently an empty stub that logs boot detection to Android Logcat.
   - Lacks WorkManager schedule recovery and alarm restoration logic.

### 5.3 Auxiliary Resources
- `res/xml/accessibility_service_config.xml`: Configured for `typeWindowStateChanged`, `flagDefault|flagRetrieveInteractiveWindows`, 50ms notification timeout.
- `res/values/strings.xml`: Defines `app_name` and `accessibility_service_description`.

---

## 6. POC Separation Check (`poc/` vs. `apps/mobile/`)

### 6.1 State of Separation
While Phase 2 Task 8 duplicated files into `poc/android-enforcement/`, `apps/mobile/` was not refactored or decoupled.
- `apps/mobile/lib/main.dart` is still running the Phase 2 POC battery test screen.
- `apps/mobile/android/app/src/main/kotlin/` directly contains the raw POC implementations of `EnforcementAccessibilityService.kt` and `BootReceiver.kt`.
- The production app lacks an application shell, task scheduling domain models, user profile, or navigation scaffold.

### 6.2 Component Reusability & Refactoring Inventory

| Mechanism / Component | Location | Feasibility Proven | Production Reusability | Required Refactoring for Phase 3 |
| :--- | :--- | :--- | :--- | :--- |
| **Accessibility Enforcement** | `EnforcementAccessibilityService.kt` | Yes (100ms, 0.0285 mAh) | **Reusable Core** | Refactor from static companion object to dynamic MethodChannel configuration; accept dynamic package sets from local DB; connect to EventChannel. |
| **Usage Stats Monitoring** | Tested in Phase 2 Task 2 | Yes (Passive observation) | **Reusable Logic** | Re-extract into a dedicated native plugin/bridge (`UsageStatsBridge`) with Android 15 AppOps checks. |
| **Hardware Step Counter** | Tested in Phase 2 Task 5 | Yes (Accurate, spoof-resistant) | **Reusable Logic** | Implement clean `StepSensorBridge` delivering step counts over an `EventChannel` to the domain layer. |
| **Reboot Recovery** | `BootReceiver.kt` | Yes (OS preserves accessibility) | **Reusable Shell** | Replace logcat stub with `WorkManager` enqueueing to reconcile and restore scheduled tasks from SQLite. |
| **Battery Test Screen** | `apps/mobile/lib/main.dart` | N/A (POC only) | **Deprecated / Discard** | Replace entirely with modular clean architecture (`Presentation`, `Domain`, `Data`, `App Shell`). |

---

## 7. Clean Architecture Boundary Definitions

To eliminate POC monoliths and maintain testability, OKOA SEM will implement a strict **Feature-First Clean Architecture** within `apps/mobile/lib/`:

```text
apps/mobile/lib/
├── app/                          # Application initialization & configuration
│   ├── app.dart                  # Root MaterialApp with theme & router
│   ├── routes.dart               # Declarative routing configuration
│   └── theme.dart                # Design system tokens, typography, dark mode
├── core/                         # Cross-cutting foundational modules
│   ├── constants/                # App-wide constants, channels, and timeouts
│   ├── errors/                   # Failure & Exception classes
│   ├── network/                  # HTTP client & interceptors (Dio)
│   ├── storage/                  # Local database client & secure storage
│   └── utils/                    # DateTime helpers, validators
├── features/                     # Feature modules (Feature-First)
│   ├── authentication/           # User sign-in, session, biometric auth
│   ├── enforcement/              # Native bridge, active locks, overlay gate
│   │   ├── data/                 # Native MethodChannel data source & repository
│   │   ├── domain/               # Enforcement rules, blacklist models, contracts
│   │   └── presentation/         # Lock screen UI, permission guide screens
│   ├── movement/                 # Hardware step counting & movement verification
│   │   ├── data/                 # Pedometer sensor channel & local cache
│   │   ├── domain/               # Step count thresholds, movement validators
│   │   └── presentation/         # Step counter widgets, progress rings
│   └── scheduling/               # Tasks, time blocks, recurring schedules
│       ├── data/                 # Task database DAO, sync repository
│       ├── domain/               # TaskEntity, ScheduleRules, TimeBlock
│       └── presentation/         # Calendar view, task list, task editor
└── shared/                       # Shared reusable UI primitives
    └── widgets/                  # Buttons, cards, modals, dialogs
```

### Module Boundary Rules:
1. **Presentation Layer:** Depends strictly on the Domain layer (UseCases / Entities) and reactive state notifiers. Zero direct calls to `MethodChannel` or database DAOs.
2. **Domain Layer:** Pure Dart. Zero dependencies on Flutter UI (`package:flutter`) or concrete third-party database packages. Contains business entities, repository interfaces, and use cases.
3. **Data Layer:** Implements repository interfaces defined in Domain. Coordinates between the local SQLite database, remote NestJS REST API, and native platform channel data sources.
4. **Native Platform Layer (`android/`):** Implements Kotlin platform bridges. Communicates with Flutter strictly via typed `MethodChannel` (commands/queries) and `EventChannel` (continuous streams).

---

## 8. Architectural Risks & Open Technical Decisions for Phase 3

### 8.1 Identified Architectural Risks
1. **Hardcoded Blacklist:** Currently hardcoded to `com.android.chrome`. Production requires a flexible database table storing target packages per task commitment.
2. **Lack of Event Streaming:** `MainActivity.kt` only handles requests from Flutter. When the Accessibility Service intercepts an app in the background, it has no robust `EventChannel` to stream events to a running Flutter engine.
3. **Missing System Alert Window Implementation:** While permitted in the Manifest, the actual full-screen lock overlay has not yet been built.
4. **Zero Persistence Baseline:** All task state is currently lost on process restart because no local database exists.
5. **Zero Test Coverage:** `apps/mobile/test/widget_test.dart` has only a placeholder assertion. No unit tests for native channels or domain rules exist.

### 8.2 Open Technical Decisions & Phase 3 Recommendations

| Decision Area | Evaluated Alternatives | Recommended Choice | Rationale |
| :--- | :--- | :--- | :--- |
| **State Management** | Riverpod vs. BLoC vs. Provider | **Riverpod (v2)** | Compile-safe dependency injection, testable without widget tree mocking, native stream support for EventChannels. |
| **Offline Database** | Drift (SQLite) vs. Isar vs. Hive | **Drift (SQLite)** | Relational schema support, ACID transactions for financial/task contracts, reactive stream queries, rock-solid Android 15 compatibility. |
| **Routing** | GoRouter vs. AutoRoute vs. Navigator 2 | **GoRouter** | Declarative URL-based deep linking, seamless integration with background lock screen redirection intents. |
| **Native Bridge Pattern** | Monolithic `MainActivity.kt` vs. Modular Plugin Handlers | **Modular Plugin Handlers** | Separate `EnforcementBridge`, `StepSensorBridge`, and `UsageStatsBridge` into dedicated Kotlin classes implementing `FlutterPlugin`. |

---

## 9. Phase 3 Task 1 Sign-Off
- **Baseline Audit:** Complete and verified against the live filesystem.
- **Git State:** Clean on `main`.
- **Next Task:** Phase 3 — Task 2 (Establish Core Architecture, Dependencies, and Directory Scaffold).
