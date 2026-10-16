# OKOA SEM — Phase 2 Task 3: Application Restriction Feasibility Report

## 1. Mechanisms Evaluated

| Mechanism | Permissions Required | Capabilities | Suitability for Consumer App |
| :--- | :--- | :--- | :--- |
| **Option A: Usage Monitoring** | `PACKAGE_USAGE_STATS` | Retroactive observation only. | Insufficient for pre-emptive blocking. |
| **Option B: Accessibility Service** | `BIND_ACCESSIBILITY_SERVICE` | Real-time window inspection; immediate ejection via `GLOBAL_ACTION_HOME`. | **Viable** for standard consumer APK/sideload. |
| **Option C: Device Owner (MDM)** | `BIND_DEVICE_ADMIN` / Device Owner | Full system-level package suspension. | Requires factory reset / enterprise provisioning. Unsuitable. |
| **Option D: System Alert Window** | `SYSTEM_ALERT_WINDOW` | Full-screen blocking overlay above other apps. | Effective visual gate when paired with Option B. |

## 2. Empirical Test Results (Infinix X6728B / Android 15 API 35)

1. **Interception**: When enforcement is ON, launching `com.android.chrome` triggers an immediate callback, ejecting the user to the Android Home screen and returning focus to OKOA SEM.
2. **System Navigation**: Home, Back, and Recents buttons operate normally.
3. **Notification Shade / Settings**: Notification drawer can still be accessed.
4. **Process Persistence**: The native `EnforcementAccessibilityService` remains running in the background and continues blocking target apps even if the Flutter UI is swiped away.

## 3. Product Decision & Architectural Recommendation
- **Recommended Model**: **Hybrid Consumer Enforcement (Option B + Option D)**.
  - Utilize `AccessibilityService` for zero-latency foreground detection and Home redirection.
  - Pair with a `SYSTEM_ALERT_WINDOW` lock screen that explains the commitment and offers emergency overrides.
- **Accurate Product Claims**: OKOA SEM provides **Active Friction Enforcement**. The UI will clearly explain that disabling Accessibility permissions breaks the student commitment contract.
