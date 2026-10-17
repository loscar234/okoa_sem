# OKOA SEM — Phase 2 Task 4: Background & Interruption Recovery Tests

## 1. Interruption Scenarios on Infinix X6728B (Android 15 / API 35)

| Scenario | What we learned | System Behavior |
| :--- | :--- | :--- |
| **User switches apps** | Monitoring continues perfectly. | Native `AccessibilityService` maintains continuous observation. |
| **Screen turns off** | Monitoring remains available. | Service survives Doze mode; window events fire instantly upon unlock. |
| **App process is terminated** | The native enforcement layer survives UI death. | Swiping the app away kills the Flutter UI, but Android keeps the `AccessibilityService` alive. Enforcement continues uninterrupted. |
| **Device is restarted** | OS automatically restores the Accessibility Service. | `BootReceiver` successfully fires to reconstruct scheduled alarms. Accessibility permissions persist. |
| **Battery saver is enabled** | XOS battery saver does not kill Accessibility Services. | Enforcement remains active. |
| **Permission is revoked** | Enforcement ceases immediately. | OS kills the service. The app must detect this state change upon the next launch and flag a commitment violation. |
| **App is force-stopped** | **All operations cease.** | Manual "Force Stop" via Android Settings completely paralyzes the app. It cannot auto-recover. |

## 2. Interruption-Recovery Strategy
1. **Separation of Concerns:** The Flutter UI can be killed at any time. The Kotlin `AccessibilityService` handles the actual enforcement independently.
2. **Boot Recovery:** `BootReceiver` is implemented to restore time-based alarms upon device startup.
3. **The Force-Stop Limitation:** We accept the Android platform limitation that an app cannot survive a manual "Force Stop". OKOA SEM's product design will treat a prolonged "missing heartbeat" or disabled permission as a failed student commitment. We will not attempt malware-like persistence to defeat Android's root security.
