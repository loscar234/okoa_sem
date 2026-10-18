# Onboarding Flow & Persistence Architecture

## Overview

OKOA SEM features a 4-step progressive onboarding sequence designed to orient the user, articulate privacy and security commitments, configure visual appearance, and introduce Android platform capabilities before the user enters the core application.

---

## 1. Onboarding Progression

The flow is implemented as a horizontal `PageView` in `OnboardingScreen` (`apps/mobile/lib/features/onboarding/presentation/screens/onboarding_screen.dart`), consisting of the following four structured pages:

```
+--------------------+   +--------------------+   +--------------------+   +--------------------+
|       Step 1       |   |       Step 2       |   |       Step 3       |   |       Step 4       |
|  Welcome & Vision  |-->| Safety Commitments |-->| Appearance Config  |-->| Device Permissions|
|                    |   |                    |   |                    |   |                    |
| - App mission      |   | - Local-first      |   | - Accent color     |   | - Accessibility svc|
| - Core capabilities|   | - Zero credential  |   |   picker           |   | - Usage stats      |
|                    |   |   logging          |   | - Instant preview  |   | - Educational only |
+--------------------+   +--------------------+   +--------------------+   +--------------------+
```

### Step 1: Welcome & Vision
- Introduces OKOA SEM (Safety, Evidence, Monitoring).
- Presents the core mission of providing privacy-focused device safety, automated monitoring, and incident mitigation.
- Uses standard `AppCard` and `AppButton` components.

### Step 2: Safety & Privacy Commitments
- Explicitly states the local-first security stance:
  - Encryption at rest via hardware Keystore.
  - Zero plaintext credential retention.
  - Telemetry and incident logs remain on-device unless explicitly exported.
- Establishes user trust before any capability or credential requests.

### Step 3: Appearance Configuration
- Integrates the reusable `AppearanceSettingsSection` directly into the onboarding page.
- Enables the user to personalize the primary accent color (`#FF2D55` Crimson, Emerald, Cyan, Violet, Amber) with instant theme application.
- Persistence is handled immediately by `ThemeNotifier` and stored in Drift SQLite `AppPreferences`.

### Step 4: Device Permissions & Capability Education
- Explains why the app requires specialized Android capabilities (Accessibility Service, Usage Access).
- Adheres strictly to the educational standard: explains capabilities without triggering premature system permission dialogues or claiming active enforcement.
- Displays a final "Get Started" action that marks onboarding as complete.

---

## 2. Persistence via Drift SQLite (`AppPreferences`)

Completion status must persist across cold starts, app updates, and device reboots:

1. **Storage Schema**:
   The `PreferencesRepository` interacts with the underlying Drift SQLite `AppPreferences` table via the key:
   ```dart
   static const String onboardingCompletedKey = 'onboarding_completed';
   ```

2. **Repository Contract**:
   ```dart
   Future<bool> hasCompletedOnboarding();
   Future<void> setOnboardingCompleted(bool isCompleted);
   ```

3. **Controller (`OnboardingController`)**:
   - Implemented as a Riverpod `AsyncNotifier<bool>` (`onboardingControllerProvider`).
   - `build()` queries `PreferencesRepository.hasCompletedOnboarding()`.
   - `completeOnboarding()` writes `'true'` to Drift SQLite and updates its internal state to `AsyncData(true)`.

---

## 3. Router Integration & Navigation Guards

The application router (`apps/mobile/lib/app/router/app_router.dart`) listens reactively to `onboardingControllerProvider`:

- **First Run**:
  If `hasCompletedOnboarding == false`, any navigation target is redirected to `/onboarding`.
- **Completion**:
  Calling `completeOnboarding()` triggers a router re-evaluation via `ref.listen`. The user is immediately redirected to `/login` (or `/home` if already authenticated).
- **Subsequent Runs**:
  On subsequent application launches, `hasCompletedOnboarding == true` is loaded from SQLite, bypassing the onboarding screens entirely.
