# OKOA SEM — Production Application Architecture

**Version:** 1.0.0  
**Phase:** Phase 3 (Core Architecture & Domain Foundations)  
**Status:** Approved Architecture Baseline  
**Target Platform:** Flutter 3.47+ / Android 15 (Native Kotlin)  

---

## 1. Purpose & Architectural Principles

The primary objective of the OKOA SEM architecture is to establish **strict separation of concerns**, **unidirectional dependency flow**, and **high testability**. 

As an application combining physical movement tracking, device-level application restrictions, task scheduling, and peer-to-peer accountability contracts, OKOA SEM cannot allow screens to directly coordinate database queries, sensors, scheduling rules, and native Android services. 

### Core Architectural Goals:
1. **Decoupled Business Rules:** Domain logic (such as schedule evaluation, task completion criteria, and contract violation detection) must be written in pure Dart and executable without launching Flutter widgets or Android emulators.
2. **Pluggable Infrastructure:** The persistence engine (SQLite/Drift), backend networking, and native platform channels can be mocked, refactored, or replaced without altering business rules.
3. **Explicit Boundary Communication:** Layers communicate exclusively through typed abstract interfaces and repositories.
4. **Actuator vs. Decider Separation:** Android native code serves strictly as an OS *actuator* (intercepting windows, sampling sensors, registering boot events) and never decides *business policy* (which tasks are valid, whether penalties apply, or what contract rules govern the session).

---

## 2. Layered Architecture Overview

The system is organized into four concentric layers following the principles of Clean Architecture and Dependency Inversion:

```
+-------------------------------------------------------------------------+
|                           PRESENTATION LAYER                            |
|             (Screens, Widgets, View Models, State Notifiers)            |
+------------------------------------+------------------------------------+
                                     | Dispatches Actions / Observes State
                                     v
+-------------------------------------------------------------------------+
|                        APPLICATION / DOMAIN LAYER                       |
|           (Use Cases, Business Rules, Pure Entities, Interfaces)        |
+------------------------------------+------------------------------------+
                                     ^ Implements Interfaces
                                     |
+------------------------------------+------------------------------------+
|                                DATA LAYER                               |
|        (Repositories, Data Mappers, Local Database / SQLite, Network)   |
+------------------------------------+------------------------------------+
                                     | Accesses Native Bridge
                                     v
+-------------------------------------------------------------------------+
|                        PLATFORM INTEGRATION LAYER                       |
|        (Flutter Method/EventChannels, Kotlin Services, Android APIs)    |
+-------------------------------------------------------------------------+
```

### 2.1 Dependency Inversion Principle (DIP)
- **Inward Dependency Rule:** Outer layers (Presentation, Data, Platform Integration) depend inward on the Application/Domain layer.
- **Pure Domain:** The Domain layer has **zero dependencies** on Flutter UI (`package:flutter`), database packages, or native Android classes.
- **Interface Inversion:** Repositories and Platform Bridges are defined as abstract interfaces in the Domain layer and implemented in the Data and Platform layers.

---

## 3. Layer Specifications & Responsibilities

### 3.1 Presentation Layer
* **Components:** Screens, reusable UI widgets, navigation routes, view state holders (e.g. StateNotifier / ViewModel).
* **Responsibilities:**
  - Render application state cleanly for the user.
  - Collect user input and forward commands directly to Domain Use Cases.
  - Observe reactive state streams or notifiers emitted by use cases.
  - Handle UI feedback (snackbars, dialogs, loading indicators).
* **Strict Constraints:**
  - **No business decision making:** A screen must never evaluate whether a task is completed or calculate active penalty hours.
  - **No direct database access:** Screens never interact with database queries, DAOs, or SQLite tables.
  - **No direct platform channel access:** Widgets never instantiate or invoke `MethodChannel` or `EventChannel` directly.

### 3.2 Application / Domain Layer
* **Components:**
  - **Entities:** Pure Dart immutable models representing core business concepts (e.g., `TaskEntity`, `ScheduleBlock`, `EnforcementPolicy`, `MovementGoal`).
  - **Use Cases (Interactors):** Single-responsibility business operations (e.g., `CreateTaskUseCase`, `EvaluateActiveEnforcementUseCase`, `VerifyMovementCompletionUseCase`, `HandlePermissionRevocationUseCase`).
  - **Repository Interfaces:** Abstract contracts defining data operations (e.g., `TaskRepository`, `ScheduleRepository`).
  - **Platform Bridge Interfaces:** Abstract contracts defining required native OS interactions (e.g., `EnforcementBridge`, `StepSensorBridge`).
* **Responsibilities:**
  - Execute business workflows and validate business rules.
  - Evaluate active scheduling states against system clocks and user rules.
  - Calculate whether movement criteria (step counts over duration) are satisfied.
  - Determine when enforcement mode must transition between Strict, Focus, and Violated.
* **Strict Constraints:**
  - Pure Dart only (`dart:core`, `dart:async`).
  - Zero imports from `package:flutter` (no `BuildContext`, `Widget`, `Color`).
  - 100% testable using standard Dart unit tests running in milliseconds.

### 3.3 Data Layer
* **Components:**
  - **Repository Implementations:** Concrete classes implementing domain repository interfaces (e.g., `TaskRepositoryImpl`).
  - **Data Sources:** 
    - `LocalDataSource`: Manages SQLite database interactions (Drift / SQL), table migrations, and local key-value stores.
    - `RemoteDataSource`: Handles HTTP/REST communication with the NestJS backend.
    - `PlatformDataSource`: Wraps platform channel invocations behind typed Dart contracts.
  - **Data Models & Mappers:** Translates database rows and network JSON payloads into immutable domain entities.
* **Responsibilities:**
  - Abstract the storage mechanisms from the rest of the application.
  - Manage offline-first caching, local write-ahead logging, and synchronization queues.
  - Handle serialization, deserialization, and schema version migrations.
* **Strict Constraints:**
  - Database schema entities (e.g., raw SQLite tables) must never leak outside the Data layer. Always map to Domain Entities before returning.

### 3.4 Platform Integration Layer
* **Components:**
  - **Flutter Platform Bridges:** Typed Dart classes managing `MethodChannel` (request/response) and `EventChannel` (streaming events).
  - **Native Android Modules (Kotlin):**
    - `EnforcementAccessibilityService`: Window-state interception and home redirection.
    - `StepCounterManager`: Hardware step sensor listener and batch accumulator.
    - `UsageStatsManagerBridge`: Passive app usage inspection and fallback monitoring.
    - `BootReceiver`: Device startup detection and alarm reconciliation trigger.
* **Responsibilities:**
  - Execute concrete Android OS system commands when directed by the Data/Platform layer.
  - Capture low-level hardware sensor ticks and OS accessibility events.
  - Transmit raw platform events over channels into Flutter.
* **Strict Constraints:**
  - Native Kotlin code must remain stateless regarding business contracts. It does not decide whether a user is allowed to access an app; it restricts apps based on the active package set pushed to it by the Domain layer.

---

## 4. Business Decisions vs. Android Operations

A key architectural requirement of OKOA SEM is keeping business decisions separate from Android platform mechanics. The following matrix illustrates where responsibilities belong:

| Operation / Capability | Belongs To | Layer | Rationale |
| :--- | :--- | :--- | :--- |
| **Calculate if a task schedule is currently active** | Business Decision | **Domain** | Dependent on schedule rules, recurrence, user time zones, and pause allowances; not an OS function. |
| **Determine the set of restricted app packages** | Business Decision | **Domain** | Dependent on task configuration, user discipline profile, and active commitment tier. |
| **Detect app window launch & eject to Home** | Android Operation | **Native Platform** | Requires `AccessibilityService` window event listening and `performGlobalAction(GLOBAL_ACTION_HOME)`. |
| **Evaluate if walking goal is satisfied** | Business Decision | **Domain** | Compares accumulated hardware step count against task completion threshold (`steps >= 500`). |
| **Read hardware step sensor interrupts** | Android Operation | **Native Platform** | Requires `SensorEventListener` listening to `Sensor.TYPE_STEP_COUNTER`. |
| **Flag a contract violation upon permission loss** | Business Decision | **Domain** | Decides that missing Accessibility/Usage permissions during an active lock constitutes a broken student contract. |
| **Query `AppOpsManager` or `ContextCompat`** | Android Operation | **Native Platform** | Checks system OS permission bitmasks on Android 15. |
| **Reconcile tasks after device reboot** | Business Decision | **Domain / Application** | Reads stored task schedules from database and schedules next alarms. |
| **Capture `BOOT_COMPLETED` broadcast** | Android Operation | **Native Platform** | Android OS broadcast receiver hook. |

---

## 5. End-to-End Data & Execution Flow

### 5.1 User Creates a Task with Strict Enforcement
```mermaid
sequenceDiagram
    autonumber
    actor User
    participant UI as Presentation (TaskEditorScreen)
    participant UC as Domain (CreateTaskUseCase)
    participant Repo as Data (TaskRepositoryImpl)
    participant DB as Data (Local Database / SQLite)
    participant Bridge as Platform (EnforcementBridge)
    participant Kotlin as Android Native (AccessibilityService)

    User->>UI: Tap "Save Task"
    UI->>UC: execute(taskParams)
    UC->>UC: Validate task rules & time boundaries
    UC->>Repo: saveTask(taskEntity)
    Repo->>DB: INSERT into tasks
    DB-->>Repo: Success
    opt If task is immediately active
        UC->>Bridge: updateRestrictedPackages(packageList)
        Bridge->>Kotlin: MethodChannel.invokeMethod("updateRestrictedPackages", packages)
        Kotlin->>Kotlin: Update restrictedPackages set
    end
    Repo-->>UC: TaskEntity created
    UC-->>UI: TaskCreationResult.success
    UI-->>User: Navigate to Schedule View
```

### 5.2 Real-time Active Enforcement Interception
```mermaid
sequenceDiagram
    autonumber
    actor User
    participant OS as Android OS
    participant Service as Native (EnforcementAccessibilityService)
    participant Channel as Native Bridge (EventChannel)
    participant UseCase as Domain (RecordViolationUseCase)
    participant DB as Data (Local Database)
    participant UI as Presentation (LockScreenOverlay)

    User->>OS: Opens Restricted App (e.g. Chrome)
    OS->>Service: onAccessibilityEvent(TYPE_WINDOW_STATE_CHANGED)
    Service->>Service: Check if package in restrictedPackages
    alt Package is Restricted
        Service->>OS: performGlobalAction(GLOBAL_ACTION_HOME)
        Service->>UI: startActivity(MainActivity / LockOverlay)
        Service->>Channel: emitEvent("APP_BLOCKED", package, timestamp)
        Channel->>UseCase: onAppBlocked(package, timestamp)
        UseCase->>DB: Log enforcement interception event
        UI->>User: Display "OKOA SEM: Focus Session Active"
    end
```

---

## 6. Target Project Structure (`apps/mobile/lib/`)

The directory structure follows a **Feature-First modular design** with shared core foundations:

```text
apps/mobile/lib/
├── app/                              # Application bootstrap & global wiring
│   ├── app.dart                      # MaterialApp definition & lifecycle observer
│   ├── configuration/                # Environment variables, feature toggles
│   └── router/                       # GoRouter route declarations & redirect guards
│
├── core/                             # Cross-cutting foundational capabilities
│   ├── database/                     # SQLite / Drift database schema & migrations
│   ├── errors/                       # Domain failure & exception definitions
│   ├── logging/                      # Structured logger abstraction
│   ├── platform/                     # Base platform channel wrappers & bridges
│   └── utilities/                    # Date/Time helpers, formatting, extension methods
│
├── features/                         # Modular business domains
│   ├── tasks/                        # Task management module
│   │   ├── domain/                   # Task entities, value objects, use cases, repository interface
│   │   ├── data/                     # TaskRepositoryImpl, task table DAOs, mappers
│   │   └── presentation/             # Task list screens, editor widgets, state providers
│   │
│   ├── schedules/                    # Schedule calculation & calendar recurrence
│   │   ├── domain/                   # ScheduleEntity, TimeBlock, RecurrenceEvaluator
│   │   ├── data/                     # ScheduleRepositoryImpl, local storage
│   │   └── presentation/             # Calendar widgets, timeline view
│   │
│   ├── enforcement/                  # Active lock & passive monitoring coordination
│   │   ├── domain/                   # EnforcementPolicy, ViolationRules, EnforcementBridge interface
│   │   ├── data/                     # EnforcementBridgeImpl, channel data source
│   │   └── presentation/             # Lock screen overlay, emergency override modal
│   │
│   ├── movement/                     # Physical movement & step verification
│   │   ├── domain/                   # MovementGoal, StepThresholdEvaluator, StepSensorBridge interface
│   │   ├── data/                     # StepSensorBridgeImpl, pedometer data source
│   │   └── presentation/             # Step progress rings, active walk screen
│   │
│   └── settings/                     # User preferences & permission onboarding
│       ├── domain/                   # UserSettings, PermissionMatrixEvaluator
│       ├── data/                     # SettingsRepositoryImpl
│       └── presentation/             # Settings screens, permission status cards
│
├── shared/                           # Reusable UI components (No business logic)
│   ├── theme/                        # Design tokens, color palette, typography
│   └── widgets/                      # Buttons, inputs, card containers, dialogs
│
└── main.dart                         # Application entrypoint (Dependency initialization & runApp)
```

### 6.1 Scaffolded Directory Baseline (Tracked with `.gitkeep`)

The core architecture directories have been established and tracked in version control:
```text
apps/mobile/lib/
├── app/
│   └── .gitkeep                      # app.dart, router, configuration, theme
├── core/
│   └── .gitkeep                      # errors, logging, database config, platform channels, utilities
├── features/
│   ├── tasks/
│   │   ├── data/
│   │   │   └── .gitkeep
│   │   ├── domain/
│   │   │   └── .gitkeep
│   │   └── presentation/
│   │       └── .gitkeep
│   ├── schedules/
│   │   ├── data/
│   │   │   └── .gitkeep
│   │   ├── domain/
│   │   │   └── .gitkeep
│   │   └── presentation/
│   │       └── .gitkeep
│   └── enforcement/
│       ├── data/
│       │   └── .gitkeep
│       ├── domain/
│       │   └── .gitkeep
│       └── presentation/
│           └── .gitkeep
├── shared/
│   └── .gitkeep                      # Reusable widgets and design primitives
└── main.dart                         # Existing entry point
```

> **Implementation Note:** Modules are introduced progressively with real responsibilities, preserving clean boundaries at every step.

---

## 7. Testing Strategy by Layer

| Layer | Testing Target | Test Type | Dependencies & Tooling | Speed |
| :--- | :--- | :--- | :--- | :--- |
| **Domain** | Use Cases, Entities, Rules, Validators | **Pure Unit Tests** | `package:test`, Mockito / Mocktail. Zero Flutter/Android dependencies. | < 50ms |
| **Data** | Repositories, DAOs, Mappers, Migrations | **Database & Data Tests** | In-memory SQLite (`package:drift/native`), Mock HTTP clients. | < 200ms |
| **Platform** | Channel message encoding, bridge serialization | **Bridge Unit Tests** | `TestDefaultBinaryMessenger` to verify channel contracts without a real device. | < 100ms |
| **Presentation** | State Notifiers, Screen rendering, input validation | **Widget Tests** | `package:flutter_test`, mock use cases / providers. | < 500ms |
| **Native Kotlin** | Accessibility logic, Receiver registration | **Android Unit Tests** | JUnit 4, Robolectric, `./gradlew testDebugUnitTest`. | Fast CI execution |

---

## 8. Acceptance Criteria Verification

- [x] **Clear Layer Responsibilities:** Presentation, Application/Domain, Data, and Platform Integration have distinct, non-overlapping mandates.
- [x] **Headless Domain Testing:** Domain use cases and entities have zero dependencies on Flutter UI or Android classes and can be tested via standard Dart CLI unit tests.
- [x] **Pluggable Implementations:** Repositories and Platform bridges are defined via abstract interfaces in the Domain layer; database and Android channel implementations can be swapped without touching business rules.
- [x] **Strict Interface Communication:** Presentation talks to Use Cases, Use Cases talk to Repositories, and Repositories talk to Data Sources. No widget directly talks to channels or SQLite.
- [x] **Extensible Design:** The feature-first structure allows new modules (e.g. Peer Accountability, Social Staking) to be introduced in future phases without architectural refactoring.
