# OKOA SEM — Phase 7: Planning Lock State Machine & System Boundaries

## Overview

The **Planning Lock** provides deterministic lifecycle state management for a student's daily study plan. This document details the 5 operational states, state transition matrices, and explicitly demarcates the scope boundary between Phase 7 and Phase 8.

---

## 1. The 5 Planning States & State Transitions

The complete lifecycle for any target calendar day is defined by [`PlanningStatus`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/planning/domain/entities/planning_status.dart):

| State | Indicator | UI Behavior | Transitions To |
|---|---|---|---|
| **`notConfigured`** | Unavailable (Grey) | Open editing permitted; prompts user to configure deadline in settings. | `planningOpen` (upon deadline configuration) |
| **`planningOpen`** | Pending (Amber) | Full editing permitted; user can add, edit, delete occurrences and confirm plan. | `planComplete` (valid plan confirmed)<br>`locked` (deadline passed)<br>`recoveryRequired` (timezone mismatch) |
| **`planComplete`** | Completed (Green) | Schedule locked against casual edits; confirmed timestamp displayed. | Terminal for target day (committed) |
| **`locked`** | Error (Red) | In-app scheduling frozen; "Confirm Plan" disabled; missed audit record stored. | `planningOpen` / `planComplete` via authorized override or late completion |
| **`recoveryRequired`** | Warning (Amber) | Ambiguous temporal state; actions frozen; prompts user to fix timezone. | `planningOpen` / `locked` via `reconcileState()` |

```
                       ┌───────────────────────┐
                       │     notConfigured     │
                       └───────────┬───────────┘
                                   │ Configure Deadline
                                   ▼
                       ┌───────────────────────┐
                       │     planningOpen      │◄─────────────────────────┐
                       └───────┬─────────┬─────┘                          │
                               │         │                                │
                 Confirm Valid │         │ Deadline passes                │
                 Plan          │         │ without confirmation           │ Reconcile
                               ▼         ▼                                │ Timezone /
                       ┌──────────────┐ ┌──────────────┐                  │ Resolved
                       │ planComplete │ │    locked    │                  │
                       └──────────────┘ └──────────────┘                  │
                                              │                           │
                                              │ Timezone anomaly detected │
                                              ▼                           │
                                       ┌──────────────────┐               │
                                       │ recoveryRequired ├───────────────┘
                                       └──────────────────┘
```

---

## 2. Explicit Boundary: In-App Planning Lock vs. System-Wide App Blocking

> [!IMPORTANT]
> **Architectural Boundary Specification**
> 
> - **Phase 7 (Current Implementation)**:
>   - Implements the **In-App Planning Lock**.
>   - This locks the OKOA SEM mobile application interface:
>     - Disables "Confirm Plan" after cutoff.
>     - Prevents adding or editing scheduled sessions for the locked target day.
>     - Displays explicit status banners (`PLAN LOCKED`, `RECOVERY REQUIRED`).
>     - Records immutable audit history in SQLite preferences.
>
> - **Phase 8 (Upcoming Implementation)**:
>   - Implements **System-Wide Enforcement & Distraction Blocking**.
>   - Leverages Android native platform services ([`AccessibilityService`](file:///c:/Project/okoa_sem/apps/mobile/lib/core/platform/capability_status.dart), `USAGE_STATS`, and overlay managers).
>   - When Phase 8 launches, if tomorrow's plan is `locked` (or if an active session is in progress), the Android OS-level service will actively block third-party distracting apps (social media, games, browsers) across the entire smartphone.
>   - Phase 7 provides the foundational state contract (`DailyPlanEntity.status`) that Phase 8 consumes to drive native enforcement.
