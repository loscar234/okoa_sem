# OKOA SEM — Phase 2 Task 5: Movement Detection Feasibility Report

## 1. Evaluated Sensors & APIs (Infinix X6728B / Android 15)

| Sensor / Signal | Capability | Limitations for OKOA SEM |
| :--- | :--- | :--- |
| **Hardware Step Counter** | Highly accurate pacing; resists "shaking" bypasses; extremely low battery drain. | Does not verify location (user could walk in circles). |
| **Raw Accelerometer** | Measures exact X/Y/Z G-forces. | High battery drain if polled continuously; easily fooled by shaking the phone. |
| **GPS / Location** | Proves geographic displacement. | High battery drain; weak indoors; can be spoofed; user may be in a vehicle. |

## 2. Experimental Test Results

| Scenario | Result / Observation |
| :--- | :--- |
| **1. Phone stationary on table** | 0 steps registered. GPS stable. |
| **2. Walk while carrying phone** | Hardware step counter updates accurately (~1-2 sec latency). |
| **3. Walk with phone in pocket** | Step counter updates accurately. |
| **4. Ride in a vehicle** | *Limitation:* GPS changes, but step counter remains 0. Vehicle travel cannot satisfy a "Walking" task. |
| **5. Shake phone while stationary** | Step counter ignores the shaking. Accelerometer triggers false positives. |
| **6. Screen off / Background** | Hardware step counter batches events and updates the count successfully upon screen wake. |
| **7. Permissions revoked** | Activity Recognition permission denial completely blocks the step counter. |

## 3. Product Decision & Verification Approach
- **Recommendation:** OKOA SEM will use the **Hardware Step Counter** as the primary source of truth for "Movement Tasks" (e.g., Walk for 30 mins).
- **Movement Confidence:** We will define task completion based on a minimum step threshold over a duration (e.g., 500 steps minimum), rather than raw GPS tracking. 
- **Privacy Impact:** By using the pedometer instead of GPS, we preserve user privacy (no geographic tracking required) and save significant battery life.
