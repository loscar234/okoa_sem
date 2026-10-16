# OKOA SEM — Phase 2: Application Usage Monitoring Report

## 1. Test Overview
- **Target OS**: Android 15 (API 35)
- **Test Device**: Infinix X6728B (Physical Device)
- **Mechanism**: UsageStatsManager.queryEvents with AppOps Op 43 clearance.

## 2. Experimental Verification Results
- [x] Permission check reliably reports status via AppOpsManager.
- [x] Sideload UI restriction bypassed via system_server AppOps injection.
- [x] Foreground app detection verified with real-time polling.
- [x] Application switching (e.g., Google Chrome) accurately detected and logged with timestamps and RESUMED/PAUSED events.
- [x] Process restart and permission persistence confirmed.

## 3. Architecture & Operational Conclusions
1. **Feasibility**: UsageStatsManager reliably captures foreground application transitions on Android 15 without crashing or dropping events.
2. **Latency**: Events are detectable within 1 to 2 seconds of the user switching tasks.
3. **Boundary Consideration**: Usage monitoring is purely observational; preventing or redirecting access requires distinct enforcement mechanisms (e.g., overlay windows or accessibility intervention) to be evaluated next.
