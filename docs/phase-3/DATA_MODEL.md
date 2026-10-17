# OKOA SEM — Phase 3: Core Domain Data Models

**Date:** October 18, 2026  
**Status:** Approved & Implemented  
**Scope:** Pure Dart Domain Layer (`apps/mobile/lib/features/*/domain/entities/`)  
**Target Platform:** Flutter 3.47+ / Android 15  

---

## 1. Architectural Placement & Pure Dart Contract

Following the Clean Architecture specifications established in Phase 3 Task 2, all entities documented here reside strictly within the **Application / Domain Layer**:

* **Zero Framework Coupling:** No imports of `package:flutter`, `package:drift`, `dart:io`, or Android native classes.
* **Pure Dart:** Only standard library primitives (`String`, `int`, `bool`, `DateTime`, `List`, `Map`).
* **Serialization Ready:** Each entity implements `toMap()` and `fromMap(Map<String, dynamic>)` for cross-layer data mapping and synchronization.
* **100% Headless Testability:** Validated by automated unit tests running in headless environments without emulators, devices, or mock platform channels.

---

## 2. Entity Relationship Overview

```mermaid
erDiagram
    TASK ||--o{ SCHEDULE_TEMPLATE : "has recurrence rules"
    SCHEDULE_TEMPLATE ||--o{ SCHEDULE_OCCURRENCE : "generates instances"
    SCHEDULE_OCCURRENCE ||--o| COMPLETION_RECORD : "resolves to"
    SCHEDULE_OCCURRENCE ||--o| ENFORCEMENT_STATE : "triggers active lock"

    TASK {
        string id PK "UUID"
        string title
        string description
        string taskType "time | application | movement"
        boolean isArchived
        datetime createdAt "UTC"
        datetime updatedAt "UTC"
    }

    SCHEDULE_TEMPLATE {
        string id PK "UUID"
        string taskId FK
        string startTime "e.g. 08:00"
        string endTime "e.g. 10:00"
        list recurrenceRules "Days of week [1..7]"
        string timezonePolicy "IANA timezone (e.g. Africa/Nairobi)"
    }

    SCHEDULE_OCCURRENCE {
        string id PK "UUID"
        string templateId FK
        datetime scheduledDate "UTC"
        datetime actualStartTime "UTC (nullable)"
        datetime actualEndTime "UTC (nullable)"
    }

    COMPLETION_RECORD {
        string id PK "UUID"
        string occurrenceId FK
        string status "completed | missed | skipped | cancelled"
        boolean isVerifiedBySystem "Hardware/Service verified"
        datetime recordedAt "UTC"
    }

    ENFORCEMENT_STATE {
        string activeOccurrenceId FK "nullable"
        string intendedMode "idle | focus | strict | violated"
        string currentState "idle | focus | strict | violated"
        datetime lastTransitionTimestamp "UTC"
    }
```

---

## 3. Separation of Concerns: Tasks, Templates, and Occurrences

A foundational design requirement of OKOA SEM is the separation between **intent**, **schedule recurrence**, and **historical execution**:

1. **`TaskEntity` (Intent):**
   - Represents what the student intends to accomplish (e.g. *"Study Operating Systems"*, *"Morning Pacing Walk"*).
   - Defines the verification method through `TaskType` (`time`, `application`, or `movement`).
   - Tasks exist independently of schedules and can be archived without deleting historical performance records.

2. **`ScheduleTemplateEntity` (Recurrence Rule):**
   - Defines *when* and *how often* a task should recur.
   - Supports day-of-week recurrence masks (`recurrenceRules: [1, 2, 3, 4, 5]` for weekdays) and wall-clock time windows (`startTime: "08:00"`, `endTime: "10:00"`).
   - Allows a single task to carry multiple schedule templates (e.g., Morning Block on weekdays vs. Afternoon Block on weekends).

3. **`ScheduleOccurrenceEntity` (Discrete Event):**
   - Represents a specific calendar occurrence generated from a template for a given date.
   - Captures actual execution timestamps (`actualStartTime`, `actualEndTime`), accommodating sessions that start early, run late, or are interrupted.

4. **`CompletionRecordEntity` (Audit & Resolution):**
   - Records the final verified resolution of an occurrence (`completed`, `missed`, `skipped`, `cancelled`).
   - The `isVerifiedBySystem` boolean distinguishes an unverified user self-declaration from a session verified by native hardware (e.g. `Sensor.TYPE_STEP_COUNTER` step threshold achieved or `AccessibilityService` zero-lockdown maintained).

5. **`EnforcementStateEntity` (Operational Runtime):**
   - Tracks the active operational state of the device enforcement subsystem.
   - Links the currently active occurrence to the intended mode (`strict`, `focus`) and the live device status (`violated`, `idle`).

---

## 4. Timezone & Timestamp Policy

To prevent synchronization errors, daylight saving glitches, and scheduling drift across mobile clients and the backend:

1. **Strict UTC Timestamp Storage:**
   - All temporal fields (`createdAt`, `updatedAt`, `scheduledDate`, `actualStartTime`, `actualEndTime`, `recordedAt`, `lastTransitionTimestamp`) are stored and serialized as **ISO-8601 UTC strings** ending with `Z`:
     ```dart
     'createdAt': createdAt.toUtc().toIso8601String()
     ```
   - Deserialization explicitly enforces `.toUtc()` conversion:
     ```dart
     DateTime.parse(map['createdAt'] as String).toUtc()
     ```

2. **Decoupled `timezonePolicy` for Local Recurrence:**
   - Recurring study routines operate in human local wall-clock time (e.g. *"every weekday at 08:00 AM"*).
   - Storing a recurring start time as raw UTC breaks when daylight saving shifts occur or when the user travels.
   - `ScheduleTemplateEntity` stores local wall-clock strings (`"08:00"`, `"10:00"`) paired with an explicit IANA `timezonePolicy` (e.g. `'Africa/Nairobi'`, `'America/New_York'`, `'UTC'`). This policy is dynamically resolved from the device locale or user preference without hardcoding.

---

## 5. Identifier Assignment & Stability

* **UUID Strings:** All entity primary keys (`id`) and foreign references (`taskId`, `templateId`, `occurrenceId`, `activeOccurrenceId`) are strongly typed `String` identifiers representing RFC 4122 UUIDv4 values.
* **Offline Generation:** Generating client-side UUIDs ensures that new tasks, schedules, and completion records can be instantiated offline without roundtrips to the SQLite auto-increment allocator or backend API.
* **Sync Stability:** Using immutable UUID strings guarantees that IDs remain stable when local records are synchronized with the PostgreSQL backend in Phase 5.

---

## 6. Verification & Automated Test Coverage

The domain entities are covered by automated unit tests in [`apps/mobile/test/domain_models_test.dart`](file:///c:/Project/okoa_sem/apps/mobile/test/domain_models_test.dart):

* **Serialization Roundtrip:** Verified that every entity serializes to `Map<String, dynamic>` and reconstructs identically via `fromMap()`.
* **UTC Preservation:** Verified that non-UTC and UTC `DateTime` values are strictly normalized to UTC timestamps during serialization.
* **Enum Safety:** Verified fallback mechanisms when parsing unknown enum string values.
* **Value Equality:** Verified that `operator ==` and `hashCode` accurately compare deep collections (`recurrenceRules`) and nested structures.

Execute tests via:
```bash
flutter test test/domain_models_test.dart
```
