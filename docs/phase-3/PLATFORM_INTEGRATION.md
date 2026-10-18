# OKOA SEM — Platform Integration Boundary

## 1. Executive Summary

OKOA SEM relies on Android system capabilities (such as Accessibility Services, Usage Stats, and Window Overlays) to perform distraction blocking and study session enforcement. 

To maintain system stability, testability, and cross-platform architecture integrity, Flutter code must never interact with the Android OS via ad-hoc or direct `MethodChannel` calls from UI widgets. Instead, a strict **Platform Integration Boundary** decouples presentation and business logic from native platform channels.

---

## 2. Requesting an Operation vs. Verifying Capability

A common anti-pattern in hybrid mobile development is treating native integration as a fire-and-forget method call. In Android, attempting an enforcement action when permissions are missing or hardware is unsupported leads to silent failures, application crashes, or silent OS kills.

OKOA SEM separates native integration into two distinct architectural phases:

1. **Pre-flight Capability Verification**:
   - The application proactively inspects whether the host device supports the required feature and whether the user has granted the requisite system permissions.
   - Governed by [`PlatformCapabilityService`](../../apps/mobile/lib/core/platform/platform_capability_service.dart) and returns a structured [`CapabilityStatus`](../../apps/mobile/lib/core/platform/capability_status.dart).
2. **Operation Execution**:
   - Enforcement dispatchers invoke blocking actions only when the capability is verified to be `CapabilityStatus.supported`.
   - If permissions are missing, the UI guides the student to the appropriate Android System Settings screen rather than attempting to enforce and failing silently.

---

## 3. The `CapabilityStatus` State Model

To eliminate ambiguous boolean returns and unhandled `PlatformException` crashes, all capability queries evaluate to the `CapabilityStatus` domain enumeration:

| Status | Meaning | Application Response |
| :--- | :--- | :--- |
| `supported` | Hardware supports feature and all system permissions are granted. | Green light: enforcement and monitoring may proceed. |
| `permissionRequired` | Device OS supports the feature, but user permission is needed (e.g. Accessibility Service not toggled on). | Show explanatory prompt and route student to OS settings. |
| `permissionDenied` | Permission was explicitly denied or permanently revoked by student/OS. | Transition task to non-enforced or time-only tracking mode. |
| `unsupported` | Device hardware, Android API level, or ROM lacks the capability. | Disable feature gracefully with clear user feedback. |
| `failed` | A `PlatformException` or IPC communication failure occurred. | Log diagnostic event and retry with backoff. |
| `unknown` | Native bridge returned an unrecognized status payload. | Failsafe default; treated as unsupported. |

---

## 4. Strict Architecture Boundary Rules

```
┌────────────────────────────────────────────────────────┐
│                   Presentation Layer                   │
│          (Widgets, Screens, ConsumerWidgets)           │
└───────────────────────────┬────────────────────────────┘
                            │ Reads & watches
                            ▼
┌────────────────────────────────────────────────────────┐
│                   Riverpod Providers                   │
│          (platformCapabilityServiceProvider)           │
└───────────────────────────┬────────────────────────────┘
                            │ Delegates to
                            ▼
┌────────────────────────────────────────────────────────┐
│                 Domain Service Contract                │
│              (PlatformCapabilityService)               │
└───────────────────────────┬────────────────────────────┘
                            │ Implemented by
                            ▼
┌────────────────────────────────────────────────────────┐
│             Platform Data Layer / Wrapper              │
│           (MethodChannelCapabilityService)             │
└───────────────────────────┬────────────────────────────┘
                            │ MethodChannel:
                            │ "com.okoasem/platform_capabilities"
                            ▼
┌────────────────────────────────────────────────────────┐
│                 Native Android Kotlin                  │
│           (MainActivity.kt -> OS Services)             │
└────────────────────────────────────────────────────────┘
```

### Invariants:
1. **No MethodChannel in Presentation**:
   - UI widgets, screens, and controllers must never import `package:flutter/services.dart` or invoke `MethodChannel` directly.
2. **Injectable via Riverpod**:
   - Presentation controllers consume `platformCapabilityServiceProvider`. In automated tests, the native layer is swapped with a mock or fake capability service without touching Flutter binary messengers.
3. **Defensive Error Handling**:
   - `MethodChannelCapabilityService` wraps all channel calls in `try/catch`, capturing `PlatformException` and converting IPC faults into `CapabilityStatus.failed`.

---

## 5. Native Implementation Reference

### 5.1 Channel Specification
- **Channel Identifier**: `com.okoasem/platform_capabilities`
- **Method**: `checkCapabilityAvailability`
- **Arguments**: `{"capabilityName": String}` (e.g., `"ACCESSIBILITY_SERVICE"`)
- **Native Return**: String code (`"SUPPORTED"`, `"UNSUPPORTED"`, `"PERMISSION_REQUIRED"`, `"PERMISSION_DENIED"`)

### 5.2 Kotlin Registration ([`MainActivity.kt`](../../apps/mobile/android/app/src/main/kotlin/com/okoasem/mobile/MainActivity.kt))
```kotlin
MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.okoasem/platform_capabilities").setMethodCallHandler { call, result ->
    when (call.method) {
        "checkCapabilityAvailability" -> {
            val capabilityName = call.argument<String>("capabilityName")
            if (capabilityName == "ACCESSIBILITY_SERVICE") {
                result.success("SUPPORTED")
            } else {
                result.success("UNSUPPORTED")
            }
        }
        else -> result.notImplemented()
    }
}
```
