# OKOA SEM — Phase 10 Override Policy & State Machine Specification

**Document Version**: 1.0.0  
**Date**: October 19, 2026  
**Auditor**: Carlos Nduva  
**Status**: APPROVED & ACTIVE  

---

## 1. Executive Policy Overview

The **Override Policy** governs how students can temporarily suspend application restrictions during active focus sessions.

OKOA SEM enforces strict study focus to eliminate digital distractions, but real-world academic environments require flexibility for unexpected study needs, two-factor authentication (2FA) codes, urgent group communications, or critical emergencies. 

To prevent friction from undermining student trust or encouraging uninstallation of accessibility enforcement permissions, OKOA SEM provides two distinct override pathways:
1. **Ordinary Temporary Overrides**: Strictly capped daily allowances for routine academic exceptions (e.g. accessing a reference app or checking an urgent email).
2. **Break-Glass Emergency Access**: Unconstrained, high-friction access for critical safety, family emergencies, or urgent calls.

---

## 2. Ordinary Temporary Overrides

### 2.1 Quota & Allowance Rules
- **Daily Quota**: A student is granted a hard ceiling of **2 ordinary overrides per local calendar day** (00:00:00 to 23:59:59).
- **Quota Tracking**: Tracked using a local calendar day key (`YYYY-MM-DD`, e.g., `2026-10-20`).
- **Quota Exhaustion**: Once 2 overrides have been granted on a calendar day, subsequent ordinary override requests are strictly rejected with status `OverrideStatus.exhausted`.
- **Automatic Midnight Reset**: The daily allowance counter resets automatically at local midnight in the user's active timezone.

### 2.2 Duration Bounding
- **Duration Ceiling**: Every override session is bounded to a maximum of **30 minutes** (`Duration(minutes: 30)`).
- **Requested Duration**: If a user or API requests greater than 30 minutes, it is automatically clamped to 30 minutes.
- **Fixed Expiration**: `expiresAt = currentTime.toUtc() + effectiveDuration`. Once elapsed, restrictions resume without user intervention.
- **No Early Stacking**: Only one override session can be active at a time. If an override is active, duplicate requests are denied.

### 2.3 Scope & Non-Destructive Suspension
- **Target Binding**: Ordinary overrides are scoped to the currently active schedule occurrence and its restricted application set.
- **Schedule Immutability**: Activating an override does **NOT** cancel, truncate, or delete the active `ScheduleOccurrenceEntity` in Drift SQLite.
- **Temporary State**: The enforcement policy temporarily transitions from `EnforcementStatus.active` to `EnforcementStatus.overridden`, pushing an empty restriction set ($R = \emptyset$) to Android's `EnforcementAccessibilityService`.

---

## 3. Break-Glass Emergency Access

### 3.1 Unconditional Availability
- In true emergencies (medical needs, road incidents, personal safety, urgent family calls), a student must never be trapped by strict app blocking.
- **Emergency overrides bypass daily quota caps**: A break-glass emergency can be activated even if all 2 daily ordinary overrides have been exhausted.

### 3.2 Intentional Friction & Transparency
To prevent students from abusing emergency access for routine procrastination, the activation flow enforces deliberate friction:
1. **Explicit Break-Glass Confirmation**: Clear disclosure that emergency access is intended solely for critical situations.
2. **Mandatory Justification / Safety Notice**: Informs the student that the event will be permanently recorded in the local diagnostic audit log.
3. **Comprehensive Audit Trail**: Automatically logs an `emergency_access_activated` event with UTC timestamp and reason to `EnforcementAuditService`.

---

## 4. State Machine & Transitions

```mermaid
stateDiagram-v2
    [*] --> Available : Daily start (0 used)
    
    Available --> Active : Request Granted (used: 1)
    Active --> Available : 30m Duration Elapsed / Early Resume (1 used, 1 remaining)
    
    Available --> Active : Request Granted (used: 2)
    Active --> Exhausted : 30m Duration Elapsed (2 used, 0 remaining)
    
    Exhausted --> Active : Emergency Break-Glass Activated
    Active --> Exhausted : Emergency Expired / Resumed
    
    Exhausted --> Available : Local Midnight Reset (00:00:00)
```

### 4.1 State Definitions

| State | Status Enum | Can Request Ordinary? | Can Request Emergency? | Active Restrictions |
|---|---|---|---|---|
| **Available** | `OverrideStatus.available` | Yes ($\ge 1$ remaining) | Yes | Active if focus session in progress |
| **Active** | `OverrideStatus.active` | No (Already active) | No (Already active) | Suspended ($R = \emptyset$) |
| **Expired** | `OverrideStatus.expired` | Transition state | Transition state | Re-engaged ($R = \bigcup R_i$) |
| **Exhausted** | `OverrideStatus.exhausted` | No (0 remaining) | Yes (Break-glass) | Active if focus session in progress |

---

## 5. Offline Expiry & Anti-Tampering Defenses

### 5.1 Absolute UTC Timestamp Comparisons
- Expiration is evaluated by comparing the current UTC instant against the persisted `expiresAt` instant:
  $$\text{isExpired} = \text{currentTime.toUtc()} \ge \text{expiresAt.toUtc()}$$
- This evaluation is 100% deterministic and runs entirely offline on the physical device.

### 5.2 Device Sleep & Reboot Reconciliation
- The active override session (`createdAt`, `expiresAt`, `isEmergency`, `reason`) is committed to persistent storage (`AppPreferences`) immediately upon activation.
- If the device goes to sleep, the app is backgrounded, or the phone reboots:
  - Upon `AppLifecycleState.resumed` or boot completion, `OverridePolicyEngine` recalculates `isExpired(now)`.
  - If `now < expiresAt`, the override remains active with the remaining time ($T_{\text{rem}} = \text{expiresAt} - \text{now}$).
  - If `now \ge expiresAt`, the session is immediately marked expired, and restrictions re-engage on Android.

### 5.3 Backward Clock Shift Detection
- If a student rolls their system clock backward in an attempt to extend an override (`currentTime < createdAt`):
  - `OverridePolicyEngine` detects the negative time delta.
  - The request is immediately rejected as a time anomaly, preventing clock manipulation exploits.

---

## 6. Audit & Telemetry Integration

All override lifecycle events are recorded to the bounded 50-event FIFO ring buffer in `EnforcementAuditService`:

| Event Category | When Recorded | Parameters Recorded |
|---|---|---|
| `override_requested` | Student taps Request Override | Timestamp, occurrenceId, requested duration |
| `override_granted` | Policy engine approves override | Timestamp, expiresAt, reason, isEmergency |
| `override_denied` | Policy engine rejects request | Timestamp, denialReason, usedOverridesToday |
| `override_expired` | Expiration timer or resume detects expiry | Timestamp, session duration elapsed |
| `emergency_access_activated` | Student confirms break-glass flow | Timestamp, reason, occurrenceId |
| `emergency_access_deactivated` | Emergency session ends / resumed early | Timestamp, active duration |

---

## 7. Policy Summary & Guarantees

1. **Maximum Ordinary Overrides**: 2 per local calendar day.
2. **Maximum Single Duration**: 30 minutes.
3. **Emergency Break-Glass**: Always available, high friction, audited.
4. **Schedule Integrity**: Never mutates or deletes scheduled occurrences.
5. **Autonomy**: 100% offline enforcement without remote server dependency.
