# OKOA SEM — Privacy, Retention, Device Management & Account Lifecycle

This document defines the authoritative privacy boundaries, cloud retention policies, multi-device session management, and account lifecycle controls implemented in the OKOA SEM architecture.

---

## 1. Data Classification & Processing Boundaries

OKOA SEM operates on a strict **privacy-by-design** and **edge-first** execution model. All enforcement decisions and sensor evaluation are performed locally on the user's mobile device, completely decoupled from cloud connectivity.

### A. Uploaded Cloud Data (Authoritative Sync State)
Data synchronized to the PostgreSQL cloud backend is strictly limited to functional configuration and high-level progress indicators:

| Entity Type | Synchronized Fields | Privacy Purpose |
| :--- | :--- | :--- |
| **User Identity** | Email, display name, bcrypt password hash (`cost >= 12`) | Account authentication, token signing, and tenant isolation. |
| **Refresh Tokens** | SHA-256 token hashes, creation timestamps, expiration, revocation | Secure multi-device token rotation and session termination. |
| **Tasks** | Title, optional description, type (`TIME`, `APPLICATION`, `MOVEMENT`), targets, package names | Multi-device study plan authoring and schedule synchronization. |
| **Schedule Templates** | Recurrence rules (`daysOfWeek`), start/end time windows, timezone | Generating local schedule occurrences across user devices. |
| **Schedule Occurrences** | Scheduled date (`YYYY-MM-DD`), status (`PENDING`, `ACTIVE`, `COMPLETED`, `MISSED`, `CANCELLED`) | Tracking study routine progress and deadline fulfillment. |
| **Completion Records** | Occurrence ID, completion timestamp, high-level verification status (`verified: true`) | Documenting completed tasks for academic self-monitoring. |
| **Override Records** | Start/expiry timestamps, local day key, status, emergency flag, reason | Enforcing daily override quotas and tamper auditing. |
| **Audit Logs** | Event category, outcome, timestamp | Service telemetry, security anomaly detection, and fraud defense. |

### B. Strictly Local Data (Zero Cloud Transmission)
Sensitive biometric, spatial, and continuous telemetry data **never leaves the local device**:

1. **Hardware Step-Counter Streams**:
   - The device's pedometer and physical step-sensor tick streams are processed exclusively in-memory on the phone by Android native sensor listeners (`SensorEventListener`).
   - **Zero GPS or Location Tracking**: OKOA SEM does not request or access fine or coarse device location permissions. GPS coordinates, routes, velocity trails, and spatial telemetry are never collected, logged, or transmitted.
   - **Only Derived Progress Synced**: Only the discrete binary completion outcome (e.g. `isVerifiedBySystem: true`, `completedAt: 2026-10-20T14:30:00Z`) is queued for cloud synchronization upon goal fulfillment. Raw continuous cadence or sensor timestamps remain strictly ephemeral.
2. **Foreground Package Monitoring & App Usage**:
   - Accessibility service events and `UsageStatsManager` foreground package queries remain entirely local.
   - The backend never receives logs of non-restricted applications opened by the student or unselected package activity.
3. **Local Encryption & Anti-Tamper Records**:
   - Local Drift SQLite database (`okoa_sem.sqlite`) is isolated inside the Android app-private internal storage sandbox (`/data/data/com.okoa.sem/databases/`), inaccessible to other apps or non-root adb sessions.
   - JWT tokens are encrypted using the Android Keystore-backed `EncryptedSharedPreferences` via `FlutterSecureStorage`.

---

## 2. Retention Policy & Data Archival

OKOA SEM enforces automated data lifecycle windows to avoid unnecessary retention of student activity records:

1. **Rolling History Window (90 Days)**:
   - Historical `CompletionRecord`, `OverrideRecord`, and `AuditLog` rows older than 90 days are subject to automated rolling cleanup routines on the backend.
   - Summarized historical compliance metrics may be aggregated into monthly non-identifiable buckets.
2. **Expired & Revoked Session Pruning**:
   - Revoked refresh tokens are retained for 14 days solely for reuse-detection security audits, after which they are purged by automated background pruning.
   - Expired tokens past their 7-day validity window without activity are automatically pruned.
3. **Soft-Deleted Tasks & Templates**:
   - Soft-deleted tasks (`deletedAt IS NOT NULL`) are retained for 30 days to facilitate delta synchronization across offline devices before hard deletion.

---

## 3. Device Management & Session Revocation

OKOA SEM supports secure multi-device usage (e.g., student using a phone and a replacement device):

1. **Active Session Discovery (`GET /auth/sessions`)**:
   - Authenticated students can list all active devices/sessions linked to their account.
   - Returns token identifier, creation timestamp, and expiration timestamp.
2. **Granular Device Revocation (`DELETE /auth/sessions/:id`)**:
   - Allows students to immediately terminate sessions from lost, stolen, or decommissioned devices.
   - The targeted refresh token is marked `revokedAt = NOW()`.
   - Any subsequent token refresh attempt from that device is rejected with `401 Unauthorized` and triggers automatic session invalidation.
   - Strict tenant isolation prevents IDOR (a user can only list and revoke their own sessions).

---

## 4. Account Lifecycle & Permanent Deletion

Students retain complete, unconditional control over their personal data in compliance with GDPR, FERPA, and modern privacy regulations.

### A. Permanent Cascade Account Deletion (`DELETE /users/me` or `DELETE /auth/account`)
When an account deletion request is authorized via verified JWT:
1. **Atomic Cloud Purge**:
   - A single PostgreSQL database transaction executes:
     ```sql
     DELETE FROM refresh_tokens WHERE user_id = $userId;
     DELETE FROM audit_logs WHERE user_id = $userId;
     DELETE FROM override_records WHERE user_id = $userId;
     DELETE FROM completion_records WHERE user_id = $userId;
     DELETE FROM schedule_occurrences WHERE user_id = $userId;
     DELETE FROM schedule_templates WHERE user_id = $userId;
     DELETE FROM tasks WHERE user_id = $userId;
     DELETE FROM users WHERE id = $userId;
     ```
   - All personal data, study schedules, completion logs, and authentication tokens are irrevocably purged.
2. **Immediate Token Invalidation**:
   - Any existing in-flight JWT tokens derived from the deleted account are instantly invalidated upon arrival at `JwtStrategy.validate()`, as the user ID lookup returns `null` (HTTP `401 Unauthorized`).
3. **Local Device Data Wipe**:
   - The mobile application immediately:
     - Wipes all encrypted credentials from `FlutterSecureStorage`.
     - Clears all preferences from `PreferencesRepository` (including onboarding completion).
     - Empties all tables in the local Drift SQLite database (`okoa_sem.sqlite`).
     - Resets Riverpod controllers and redirects the interface to the Sign-In / Onboarding flow.

### B. Replacement Device Recovery & State Rehydration
When a student switches to a new or secondary phone:
1. The student logs in using their email and password (`POST /auth/login`).
2. An initial synchronization request (`POST /sync` with `lastSyncTimestamp: null`) downloads authoritative task definitions, active schedule templates, and recent occurrences.
3. Local Drift SQLite tables are populated, and local enforcement resumes seamlessly without requiring manual reconfiguration.
