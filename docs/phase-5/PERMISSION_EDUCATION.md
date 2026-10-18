# Permission Education & Recovery Architecture

## Overview

Modern Android operating systems treat capabilities such as Accessibility Services and Usage Statistics with high security scrutiny. OKOA SEM adheres to a strict "Truth in Advertising" architecture: educational screens inform users regarding the purpose and boundaries of permissions, deep-link to native Android Settings panels, and dynamically query system services to reflect actual system authorization states rather than declaring false operational readiness.

---

## 1. Architectural Separation: Education vs. Native System Dialogues

```
+-------------------------------------------------------------+
|                      Mobile UI Layer                        |
|  - PermissionEducationScreen                                |
|  - CapabilitiesStateNotifier                                |
+------------------------------+------------------------------+
                               | MethodChannel: dev.okoa.sem/capabilities
                               v
+-------------------------------------------------------------+
|                     Android Native Layer                    |
|  - MainActivity.kt (MethodCallHandler)                      |
|  - AppOpsManager / AccessibilityManager                     |
+------------------------------+------------------------------+
                               | Intent (FLAG_ACTIVITY_NEW_TASK)
                               v
+-------------------------------------------------------------+
|                   Android System Settings                   |
|  - Settings.ACTION_ACCESSIBILITY_SETTINGS                   |
|  - Settings.ACTION_USAGE_ACCESS_SETTINGS                    |
+-------------------------------------------------------------+
```

### Educational Layer (`PermissionEducationScreen`)
1. **Purpose-Driven Disclosures**:
   For each specialized permission, the interface explains:
   - What data is monitored (e.g., app usage duration, window state events).
   - What is strictly protected (no keystroke logging, no credential recording).
   - Why the permission is necessary to deliver automated safety and incident prevention.

2. **No Premature System Dialogues**:
   The application does not attempt to invoke non-standard dialog popups or hijack user interaction. Instead, it guides the user with a direct "Open Settings" CTA.

---

## 2. Platform Capability Bridge

Communication between the Flutter UI and Android platform services is mediated by `PlatformCapabilityService` (`MethodChannelCapabilityService`):

### Native Methods (`MainActivity.kt`)

1. **`requestCapabilityEnvironment`**:
   Dispatches explicit intents with `FLAG_ACTIVITY_NEW_TASK` to open the relevant Android settings screen:
   - `"ACCESSIBILITY_SERVICE"` -> `Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)`
   - `"USAGE_STATS"` -> `Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)`

2. **`checkCapabilityAvailability`**:
   Inspects the true OS authorization status:
   - **Accessibility**: Queries `AccessibilityManager.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)` to verify if `OkoaAccessibilityService` is enabled.
   - **Usage Stats**: Queries `AppOpsManager.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName) == AppOpsManager.MODE_ALLOWED`.

---

## 3. Dynamic State Refresh & Lifecycle Management

When a user taps "Open Settings", the operating system transitions OKOA SEM into the background (`AppLifecycleState.paused`). Upon granting or denying the permission and pressing back, the app returns to the foreground (`AppLifecycleState.resumed`).

- The `PermissionEducationScreen` registers as a `WidgetsBindingObserver`.
- In `didChangeAppLifecycleState`, when state transitions to `AppLifecycleState.resumed`, the screen immediately triggers a capability re-check:
  ```dart
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(capabilitiesStateNotifierProvider.notifier).refreshCapabilities();
    }
  }
  ```
- The UI reacts immediately, updating status pills from "Action Required" to "Granted".

---

## 4. Truth in Advertising Principle

The application strictly forbids false assertions of enforcement:
- **No False Positives**: If an Accessibility Service is not enabled in OS settings, the status displays **Action Required** or **Unavailable**. It never reports "Active" or "Protected".
- **Clear Demarcation**: Educational text clearly indicates that safety mitigations are dormant until system authorization is confirmed by the OS.
