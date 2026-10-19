# Phase 6: Schedule Validation & Conflict Detection Specification

## Overview

Scheduling validation in OKOA SEM operates at two distinct layers:
1. **Intra-Day Temporal Validation**: Enforcing valid chronological intervals within single calendar days.
2. **Inter-Schedule Conflict Detection**: Detecting overlapping commitments across active tasks while upholding student agency.

---

## 1. Intra-Day Time Validation & Midnight Crossover Policy

### Start vs. End Chronology
Every schedule interval is defined by a start time $S$ and end time $E$. The system strictly enforces:
$$S < E$$

If $S \ge E$, form validation fails immediately with an explicit error: `'End time must be after start time'`.

### Policy: Midnight Crossover Rejection
In the MVP architecture, sessions **must end on the same local calendar day they start**.
- A session from `23:00` to `01:00` (crossing midnight) is **not permitted** as a single occurrence.
- **Rationale**: Midnight crossovers introduce substantial complexity regarding date assignment, daily streak calculations, daylight saving transitions, and Android alarm wakeup scheduling across day boundaries.
- **Workaround / Resolution**: Students desiring late-night study sessions split their schedule into two distinct sessions: Session 1 (`23:00` to `23:59`) and Session 2 (`00:00` to `01:00`).

---

## 2. Overlap Detection Mathematics

To detect whether two scheduled sessions $A = [S_A, E_A]$ and $B = [S_B, E_B]$ conflict on the same calendar date, OKOA SEM applies the standard interval overlap theorem:

Two open/half-open intervals $[S_A, E_A)$ and $[S_B, E_B)$ intersect if and only if:
$$\max(S_A, S_B) < \min(E_A, E_B)$$

Equivalently, expressed in boolean terms without max/min functions:
$$\text{Overlap}(A, B) \iff (S_A < E_B) \land (S_B < E_A)$$

### Adjacent Sessions
Sessions that touch at boundaries (e.g. Session $A$: `09:00`–`10:00`, Session $B$: `10:00`–`11:00`) do not overlap because $S_B \not< E_A$. This allows back-to-back study sessions without triggering false warnings.

---

## 3. UI Conflict Warning & User Autonomy

### Non-Blocking Warning Philosophy
In educational and real-world student workflows, unexpected double-bookings or concurrent study groups may occur. Blocking schedule creation entirely would frustrate users and diminish compliance.

Therefore, OKOA SEM uses **informative, transparent warnings with user autonomy**:

1. **Pre-flight Conflict Inspection**:
   When the user adjusts time inputs in [`OneTimeScheduleScreen`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/presentation/screens/one_time_schedule_screen.dart) or [`RecurringScheduleScreen`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/presentation/screens/recurring_schedule_screen.dart), the form controller queries [`ConflictDetectorService`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/services/conflict_detector_service.dart) via the local repository.
2. **Prominent Visual Warning Banner**:
   If an overlap is detected, an amber warning banner appears showing the conflicting task title and time window:
   > ⚠️ **Schedule Overlap Warning**
   > This time overlaps with an existing session: "Operating Systems Revision" (09:00 – 11:00).
3. **Explicit Confirmation Dialog**:
   Upon pressing "Save Schedule", if an active conflict exists, the application presents a confirmation modal asking the user if they wish to proceed despite the overlap.
4. **Resolution**:
   If confirmed, the schedule is persisted; if cancelled, the user returns to the form to adjust their time window.
