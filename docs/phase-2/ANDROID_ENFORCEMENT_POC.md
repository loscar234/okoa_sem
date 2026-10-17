# OKOA SEM — Phase 2: Android Enforcement POC & Final Decision Record

## 1. Feasibility Matrix

| Capability | Evidence Gathered (Infinix X6728B / Android 15) | Outcome |
| :--- | :--- | :--- |
| **Application-Usage Monitoring** | `UsageStatsManager` successfully detects foreground app changes with ~500ms latency. | **Supported** |
| **Restricting another app** | `AccessibilityService` intercepts app launches in ~100ms and fires `GLOBAL_ACTION_HOME`. | **Supported** |
| **Background operation** | Service survives app termination and Doze mode; requires Foreground Service notification to prevent XOS battery death. | **Supported** |
| **Reboot recovery** | `BootReceiver` successfully triggers after restart to rebuild schedules. | **Supported** |
| **Movement detection** | Hardware Step Counter flawlessly detects pacing while rejecting phone-shaking bypasses. | **Supported** |
| **Permission recovery** | App instantly detects settings revocations via Flutter lifecycle hooks. | **Correctly Handled** |
| **Battery performance** | Accessibility interception consumes a negligible 0.0285 mAh over 5 minutes. | **Highly Acceptable** |

## 2. Product Decision: Option C (Adaptive Enforcement)

Based on the empirical evidence gathered during Phase 2, OKOA SEM will proceed into production using **Option C — Adaptive Enforcement**, anchored by the technical mechanisms proven in **Option B (Accessibility Service)**.

*   **Primary Mechanism (Strict Mode):** We will use the `AccessibilityService` to forcefully eject users from distracting apps and return them to the OKOA SEM lock screen.
*   **Adaptive Fallback (Focus Mode):** If a user refuses to grant Accessibility permission (or revokes it), the app will adaptively fall back to purely observational `UsageStatsManager` monitoring, acting as an accountability tool rather than a strict enforcer.
*   **Movement Verification:** Task completion for physical activity will rely exclusively on the Hardware Step Counter, bypassing GPS to preserve battery and privacy.
*   **The "Force-Stop" Rule:** We accept that users can bypass enforcement by navigating to Android Settings and clicking "Force Stop". This will be treated as a "Contract Violation" in the backend rather than attempting to write malware-style persistence mechanisms.

## 3. Phase 2 Exit Status
Phase 2 is fully complete. The architectural unknowns have been resolved. The team is cleared to proceed to production implementation.
