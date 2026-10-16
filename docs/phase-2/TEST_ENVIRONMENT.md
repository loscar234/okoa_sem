# OKOA SEM — Phase 2: Test Environment

## 1. Test Device Specifications
- **Manufacturer**: INFINIX
- **Model**: Infinix X6728B
- **Environment Type**: Physical Device

## 2. Operating System & SDK Configuration
- **Device OS**: Android 15
- **Device API Level**: 35
- **Proposed Target SDK**: 35
- **Proposed Minimum SDK**: 24 (Standard Flutter baseline)

## 3. Sensors & Capabilities (To be validated)
- **Location**: GPS / Network expected
- **Motion**: Accelerometer / Pedometer expected
- **Google Play Services**: Expected available

## 4. Known Environment Limitations & Test Conditions
- **Manufacturer Restrictions (Infinix/XOS)**: Infinix devices employ aggressive battery optimization and background app-killing to save power. The POC must explicitly test whether the background enforcement service can survive these conditions.
- **Android 15 (API 35) Restrictions**: Strict rules govern Foreground Services, background activity launches, and permission dialogs.
