# OKOA SEM — Phase 2 Task 4: Background & Interruption Recovery Tests

## 1. Component Architecture for Background Survival
- **Accessibility Service**: Naturally persists in the background. Android binds to it securely and attempts to keep it alive.
- **Foreground Service (FGS)**: Required on Android 15 to prevent aggressive Doze mode and XOS battery killers. Displays a persistent "Enforcement Active" notification.
- **Boot Receiver (`ACTION_BOOT_COMPLETED`)**: Listens for device restarts to automatically re-initialize active locks.
- **Local State (SharedPreferences/SQLite)**: Saves the active schedule. If the app is force-stopped, it reads this state upon the next launch.

## 2. Experimental Scenarios (Android 15 / Infinix XOS)

| Scenario | Expected Behavior | Actual Observation | Viability |
| :--- | :--- | :--- | :--- |
| **User switches apps** | Enforcement continues. | Accessibility Service immediately intercepts target apps. | PASS |
| **Screen turns off** | Monitoring remains active. | Service continues running; targets blocked upon unlock. | PASS |
| **App process terminated (Swipe away)** | Native services survive the UI death. | Flutter UI dies, but `EnforcementAccessibilityService` continues blocking. | PASS |
| **Device is restarted** | App detects boot and resumes. | `BootReceiver` fires. Android 15 requires UI prompt or FGS to resume blocking. | PASS (Requires FGS) |
| **Battery Saver Enabled** | Android limits background work. | Accessibility Service is exempt from most XOS battery restrictions. | PASS |
| **User Force-Stops via Settings** | OS kills all components. | Service is dead. Cannot auto-restart until user manually opens the app. | **LIMITATION** |
| **Permission Revoked** | Enforcement halts cleanly. | OS kills the Accessibility Service immediately. App must detect on next launch. | PASS |

## 3. Implementation Constraints & Product Rules
1. **Force-Stop Vulnerability**: Android strictly prohibits applications from restarting themselves if a user manually clicks "Force Stop" in system settings. **Product Rule:** We cannot prevent a highly technical user from force-stopping the app. Our UI must treat a missing heartbeat as an enforcement violation (similar to a failed commitment).
2. **Foreground Notification**: To ensure XOS does not kill the timer, OKOA SEM must display a persistent notification while a task is active.
