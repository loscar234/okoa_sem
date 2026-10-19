# Phase 10: Break-Glass Emergency Access Design

**Author**: Antigravity  
**Reviewer**: Carlos Nduva  
**Date**: October 2026  
**Status**: Implemented  

---

## 1. Executive Summary & Objective

In digital wellness, study enforcement, and screen-time management systems, absolute rigidity can create dangerous user scenarios—such as during medical emergencies, unexpected transit crises, or urgent family events. OKOA SEM incorporates an offline-first **Break-Glass Emergency Access Flow**.

The primary requirements of the Break-Glass Emergency Access flow are:
1. **Unconditional Availability**: Emergency access must operate 100% offline with zero external network or server dependencies.
2. **Quota Independence**: Ordinary daily overrides are strictly capped at 2 per calendar day. Emergency access bypasses this daily quota limit entirely, ensuring emergency communications are never blocked because a user previously used study breaks.
3. **Safety Duration & Single-Session Constraint**: To prevent abuse and infinite restriction loopholes, an emergency session is bound to an absolute duration (default 30 minutes) and enforces the single-active session rule (no simultaneous stacked overrides).
4. **Zero-Knowledge Privacy Preservation**: Audit records record categorical lifecycle metadata (`emergency_activated`, timestamp, duration, outcome), strictly omitting raw screen text, call recipient numbers, message contents, or location coordinates.

---

## 2. Architectural Blueprint

```mermaid
flowchart TD
    A["User on RestrictionScreen"] -->|"Taps Emergency Access"| B["Emergency Confirmation Dialog"]
    B -->|"Confirms 'Break Glass'"| C["EmergencyController.activateEmergencyAccess()"]
    
    C -->|"1. Store Session"| D[("Drift SQLite: LocalOverrideRecords<br/>isEmergency=true, status='active'")]
    C -->|"2. Privacy Audit Log"| E[("PreferencesRepository: FIFO Audit Ring<br/>category='emergency_activated'")]
    C -->|"3. Trigger Reconciliation"| F["EnforcementController.refreshEnforcement()"]
    
    F -->|"Query active override"| G{"isEmergency == true?"}
    G -->|"Yes, unexpired"| H["Policy Result: EnforcementStatus.overridden<br/>Restricted Set: R = ∅"]
    H -->|"Push Platform Snapshot"| I["MethodChannelEnforcementPlatformService<br/>updateRestrictedPackages([])<br/>setEnforcementActive(false)"]
    I -->|"Navigate"| J["Router redirects to /home"]
```

---

## 3. Core Principles & Guarantees

### 3.1 100% Offline-First Operation
Emergency access relies entirely on local persistence (`AppDatabase` via Drift SQLite and `PreferencesRepository`). No remote HTTP requests, DNS resolution, or backend authorization tokens are involved. Even in airplane mode or subway transit without cellular connectivity, emergency access functions with sub-millisecond local latency.

### 3.2 Separation from Daily Override Quota
- **Ordinary Overrides**: Subject to the strict daily allowance ($Q = 2$ per local calendar day). Consumed on acceptance; cancelling does not restore the slot.
- **Emergency Access**: Marked with `isEmergency: true`. It does not increment the used ordinary override counter and can be activated even when the user has already consumed 2/2 ordinary overrides for the day.

### 3.3 Single Active Session Constraint & Duration Bounding
- If an unexpired override session (ordinary or emergency) is already active, initiating another emergency session is rejected with `ValidationFailure('An active override session is already in progress.')`.
- The maximum duration for an emergency session is clamped to 30 minutes (`OverridePolicyEngine.maxOverrideDurationMinutes`).
- When the 30-minute duration expires, the enforcement engine automatically re-evaluates the schedule and restores restriction policies if study sessions are still scheduled.

### 3.4 Early Expiration on Schedule Completion
Emergency access is designed to temporarily suspend active enforcement. If all underlying scheduled occurrences end while an emergency session is running, the emergency session is automatically expired early by `EnforcementController` during reconciliation, preventing lingering overrides from bleeding into future, unassociated scheduled blocks.

---

## 4. Privacy Guarantees & Telemetry

OKOA SEM enforces strict privacy guidelines:

| Field | Captured in Audit? | Description / Privacy Guarantee |
| :--- | :---: | :--- |
| **`id`** | Yes | Unique pseudo-random or epoch identifier |
| **`eventCategory`** | Yes | Categorical string: `'emergency_activated'` |
| **`timestamp`** | Yes | ISO-8601 UTC timestamp of activation |
| **`duration`** | Yes | Duration granted (e.g. 30 minutes) |
| **`outcome`** | Yes | Execution outcome (e.g. `'granted'`) |
| **`serviceOperational`** | Yes | Boolean flag indicating accessibility service health |
| **Call Logs / Phone Numbers** | **NO** | Strictly excluded; never accessed or captured |
| **Message Contents / SMS** | **NO** | Strictly excluded; never inspected or logged |
| **App Screen Text / OCR** | **NO** | Strictly excluded; no window tree text logged |
| **GPS / Location Data** | **NO** | Strictly excluded; zero location permissions |

Audit events are stored in a bounded FIFO ring buffer (maximum 50 events) in encrypted or private local application storage, accessible only for diagnostic inspection.

---

## 5. State Machine & Lifecycle Recovery

```mermaid
stateDiagram-v2
    [*] --> Idle: App Boot

    state "Ordinary Enforcement" as ActiveEnforcement {
        [*] --> RestrictionsActive
        RestrictionsActive: Package blocking active
    }

    state "Emergency Session" as EmergencyAccess {
        [*] --> EmergencyActive
        EmergencyActive: Restrictions suspended (R = ∅)
        EmergencyActive --> Expired: 30 min timer elapsed
        EmergencyActive --> Expired: Scheduled occurrence ended
    }

    RestrictionsActive --> EmergencyActive: User confirms Break-Glass
    Expired --> RestrictionsActive: Schedule still active
    Expired --> Idle: Schedule ended
```

### Lifecycle & Reboot Recovery:
- **App Backgrounding**: When the app is paused, the hardware countdown timer continues.
- **App Resume (`AppLifecycleState.resumed`)**: `EnforcementController` re-queries `OverrideRepository.getActiveOverride(currentTime: now)`. If `now >= expiresAt`, it marks the record `'expired'` in SQLite and re-engages package blocking immediately.
- **Device Reboot**: On reboot, the persisted `expiresAt` UTC timestamp in SQLite is compared against the newly booted device clock, ensuring emergency access cannot be prolonged by restarting the device.
