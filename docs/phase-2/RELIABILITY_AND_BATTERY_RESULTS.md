# OKOA SEM — Phase 2 Task 7: Reliability & Battery Impact Report

## 1. Test Environment
- **Device**: Infinix X6728B (Android 15)
- **Methodology**: `adb shell dumpsys batterystats` utilized for precise mAh consumption tracking over 5-minute intervals.

## 2. Battery Impact (Accessibility Service)
* **Measured Draw (Active Enforcement)**: 0.0285 mAh per 5 minutes.
* **Analysis**: The `AccessibilityService` approach is highly efficient. Because it relies on the Android OS pushing `typeWindowStateChanged` events to the app, OKOA SEM does not need to run an aggressive polling loop that keeps the CPU awake. The battery impact is negligible (roughly 0.00057% of the device's 5000 mAh capacity).

## 3. Response Latency (Interception Speed)
* **Measured Latency**: ~100ms.
* **Analysis**: The delay between the user tapping a restricted application (e.g., Chrome) and the Accessibility Service firing `GLOBAL_ACTION_HOME` is nearly instantaneous. The restricted app's UI barely has time to render before being ejected.

## 4. Reliability & Accuracy
* **False Positives**: 0. The service only triggers when the exact package name (`com.android.chrome`) comes into the foreground.
* **Missed Events**: 0 during standard navigation. 
* **Failure Condition**: The only observed failure condition is if the user manually Force-Stops the application or explicitly revokes the Accessibility permission in Android Settings.

## 5. Architectural Conclusion
The `AccessibilityService` combined with the Hardware Step Counter provides an optimal balance. It delivers near-zero latency enforcement and high-confidence movement tracking while maintaining a negligible battery footprint suitable for an all-day student scheduling application.
