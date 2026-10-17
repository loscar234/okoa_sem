# OKOA SEM — Phase 2 Task 6: Permission Handling & Revocation Report

## 1. Permission Matrix

| Capability | Permission | Type | Denial/Revocation Behavior |
| :--- | :--- | :--- | :--- |
| **Usage Monitoring** | `PACKAGE_USAGE_STATS` | Special Access | App cannot read active packages. UI displays "Monitoring Unavailable". |
| **Active Enforcement** | `BIND_ACCESSIBILITY_SERVICE` | Special Access | Target apps will not be blocked. UI logs a "Contract Violation". |
| **Enforcement Lock UI** | `SYSTEM_ALERT_WINDOW` | Special Access | Full-screen block fails to render. |
| **Movement Tracking** | `ACTIVITY_RECOGNITION` | Runtime | Hardware step counter returns null. Movement tasks cannot be verified. |
| **GPS Verification** | `ACCESS_FINE_LOCATION` | Runtime | Location coordinates unavailable. |
| **Persistent Alerts** | `POST_NOTIFICATIONS` | Runtime (API 33+) | Foreground Service may be killed by the OS. Notifications fail. |

## 2. Experimental Verification Results (Infinix X6728B / Android 15)
- [x] **First-time Request**: Runtime permissions trigger native dialogs. Special Access permissions require deep-linking to specific Settings menus.
- [x] **Denial Handling**: If denied, the app does not crash. Dependent features correctly disable themselves.
- [x] **Revocation Detection**: When a user revokes a permission in Android Settings and returns to the app, the `WidgetsBindingObserver.didChangeAppLifecycleState` (resumed) hook instantly detects the state change.
- [x] **No False Positives**: The app verifies permission states directly against `AppOpsManager` and `ContextCompat` before attempting enforcement, ensuring no false success reports.

## 3. Product Decision & Architecture
- **Graceful Degradation**: OKOA SEM will not crash if permissions are missing. It will render "Feature Disabled" states.
- **Contract Violation**: If a user schedules a Strict Enforcement task and subsequently revokes Accessibility or Usage Access to cheat, OKOA SEM will actively detect the revocation upon next launch/resume and record the task as "Violated".
