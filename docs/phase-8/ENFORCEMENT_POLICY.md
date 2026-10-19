# OKOA SEM — Phase 8: Enforcement Policy & State Engine

**Date**: October 19, 2026  
**Auditor**: Carlos Nduva  
**Status**: Implemented & Verified  

---

## 1. Overview

The **Enforcement Policy Engine** serves as the authoritative decision-making system in OKOA SEM. It evaluates active schedule occurrences against student task configurations to dynamically compute real-time application restriction lists.

By maintaining strict Clean Architecture separation:
- **Dart Domain Layer**: Computes which applications are blocked or permitted using deterministic set mathematics.
- **Kotlin Native Layer**: Executes operating-system-level window interception and home-screen ejection without containing business rules or schedule models.

---

## 2. The 5 Enforcement States

The operational lifecycle of device enforcement is defined by [`EnforcementStatus`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/enforcement/domain/entities/enforcement_status.dart):

| State | Definition | System Action |
|---|---|---|
| **`idle`** | No active application-restricted focus session is currently in progress. | Device operating system functions normally; native interceptor is dormant. |
| **`active`** | One or more active focus occurrences are in progress with application restrictions. | Native `EnforcementAccessibilityService` actively intercepts target packages. |
| **`overridden`** | The active session has been granted temporary emergency relief via manual authorization. | Interceptor temporarily allows blocked apps; telemetry records emergency access. |
| **`completed`** | The active session window has concluded successfully without unhandled violations. | Interceptor deactivates; system generates verified completion record. |
| **`error`** | Operating system permissions lost, service crashed, or unexpected platform failure. | Alerts user to re-enable accessibility service; safe fallback mode. |

---

## 3. Mathematical Overlap Resolution Rule

When a student has multiple simultaneous or overlapping focus sessions, the policy engine evaluates the active tasks using strict set mathematics:

Let $\{T_1, T_2, \dots, T_k\}$ be the set of currently active, non-archived tasks of type `application`.

Each task $T_i$ defines:
- A set of restricted applications: $R_i \subset \mathcal{P}$
- A set of permitted applications: $P_i \subset \mathcal{P}$

### Rule 1: Restricted App Union
The combined restricted set $R$ is the mathematical union of all restricted apps across all active tasks:
$$R = \bigcup_{i=1}^{k} R_i$$

### Rule 2: Conflict Subtraction for Permitted Apps
The resolved permitted set $P$ is the union of all permitted apps **minus** any app present in the combined restricted set $R$:
$$P = \left( \bigcup_{i=1}^{k} P_i \right) \setminus R$$

> [!IMPORTANT]
> **Security Precedence Principle**
> 
> If Task A restricts `com.android.chrome` and simultaneous Task B permits `com.android.chrome`:
> - `com.android.chrome` $\in R$
> - `com.android.chrome` $\notin P$
> 
> **Restriction takes absolute precedence**. A permitted app is only allowed if it is NOT restricted by another concurrent task.

---

## 4. Architectural Separation: Dart Policy vs. Kotlin Blocking

```
┌──────────────────────────────────────────────┐
│ Dart Layer (EnforcementPolicyEngine)         │
│ • Evaluates Active Occurrences & Tasks       │
│ • Resolves Overlaps (R = ∪ R_i, P = ∪ P_i \ R)│
│ • Emits Immutable EnforcementPolicyResult    │
└──────────────────────┬───────────────────────┘
                       │
                       │ MethodChannel ("setRestrictedPackages")
                       ▼
┌──────────────────────────────────────────────┐
│ Kotlin Layer (EnforcementAccessibilityService)│
│ • Window State Change Listener               │
│ • Checks if Foreground App ∈ R               │
│ • Executes GLOBAL_ACTION_HOME Ejection       │
│ • Forwards Block Event to Flutter UI         │
└──────────────────────────────────────────────┘
```

This decoupled architecture guarantees:
1. **Platform Independence**: Enforcement rules can be tested 100% in pure Dart unit tests without booting an Android emulator.
2. **Lean Native Code**: The native Accessibility Service remains lightweight, responsive, and resilient against memory pressure.
3. **Auditability**: Every policy calculation is verifiable, deterministic, and immutably timestamped.

---

## 5. Schema Evolution (Version 4)

To support application binding, [`LocalTasks`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/database/app_database.dart) in SQLite was migrated from `schemaVersion: 3` to `schemaVersion: 4`:
- Added `restricted_apps TEXT NOT NULL DEFAULT '[]'`
- Added `permitted_apps TEXT NOT NULL DEFAULT '[]'`
- Supported via [`TaskEntityMapper`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/tasks/data/mappers/task_mapper.dart) with robust JSON serialization and safe decoding fallbacks.
- Fully verified with migration unit tests across v1 $\to$ v4, v2 $\to$ v4, and v3 $\to$ v4.
