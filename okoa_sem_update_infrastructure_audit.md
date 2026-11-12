# OKOA SEM — Phase 1: App Update Infrastructure Audit

**Audit Date:** 2026-11-12  
**Audit Mode:** Strictly Read-Only Investigation (no source, build, config, keystore, or CI files modified)  
**Target Branch & Commit:** `main` @ `b0c8de8` (`origin/main` = `https://github.com/loscar234/okoa_sem.git`)

---

## 1. Executive Summary

OKOA SEM currently has a working Flutter + native Kotlin Android application (`apps/mobile/`), a NestJS 12 + PostgreSQL/Prisma backend (`apps/api/`), a Next.js 16 public download website (`apps/web/`), and five path-scoped GitHub Actions quality/security workflows (`.github/workflows/`), **but it does not yet have production app-release signing, release CI publishing, or an in-app update mechanism**. **[VERIFIED]**

Five critical findings shape the path to safe public distribution and seamless in-place updates:

1. **Production Release Signing Does Not Exist Yet:** `apps/mobile/android/app/build.gradle.kts` explicitly signs `release` builds with `signingConfigs.getByName("debug")`, and no release keystore, `key.properties`, or signing secrets exist in the repository or CI workflows. **[VERIFIED]**  
   **PRODUCTION SIGNING IDENTITY NOT YET VERIFIED.**
2. **Release APKs Currently Lack `INTERNET` Permission:** `android.permission.INTERNET` is declared in `apps/mobile/android/app/src/debug/AndroidManifest.xml` and `src/profile/AndroidManifest.xml`, **not** in `apps/mobile/android/app/src/main/AndroidManifest.xml`. Any release build produced today cannot access the network at all (breaking auth, sync, M-Pesa overrides, and update checks). **[VERIFIED]**
3. **In-Place Data & Enforcement Continuity Foundations Are Already Strong:** Keeping `applicationId = "com.okoasem.mobile"` and a single permanent release signing key will preserve Drift SQLite (`okoa_sem.sqlite`, schema v11 with incremental `from < 2..11` migrations), `FlutterSecureStorage`, native `SharedPreferences` (`okoa_enforcement_prefs`), and `MY_PACKAGE_REPLACED` recovery hooks (`BootReceiver` and `ScheduledNotificationBootReceiver`). However, sideloaded APKs on Android 13+ face "Restricted Settings" friction when users enable `EnforcementAccessibilityService`. **[VERIFIED]**
4. **Public Website Is Ready for Static Env Releases, Not Dynamic Release Sync:** `apps/web/src/config/release.ts` centralizes APK metadata, SHA-256 display, and download-availability gating via build-time `NEXT_PUBLIC_*` environment variables (currently empty, placing `/download` in `"Official APK Release Pending"`). Because no manifest JSON or GitHub Releases API polling exists, publishing a new APK requires updating web deployment env vars and rebuilding unless dynamic metadata fetching is added. **[VERIFIED]**
5. **No Release CI/CD or Update Client Dependencies Exist:** `.github/workflows/mobile-quality.yml` builds `--debug` APKs only and uploads no release artifacts; `apps/mobile/pubspec.yaml` lacks `package_info_plus`, `open_file`/`PackageInstaller` bridge, and `url_launcher`; and `apps/mobile/android/app/src/main/AndroidManifest.xml` lacks `REQUEST_INSTALL_PACKAGES` and `FileProvider`. **[VERIFIED]**

---

## 2. Baseline Git & Working Tree Record

Recorded at audit start and verified unchanged (except adding this report file) at audit end:

- **Active Branch:** `main` at `b0c8de8` (`[origin/main] docs: record workflow 162 and 34 verification`) **[VERIFIED]**
- **Secondary Local Branch:** `bugfix/schedule-title-no-truncation` at `cff75ee` **[VERIFIED]**
- **Git Tags:** None (`git tag -l` returned empty) **[VERIFIED]**
- **Remote:** `origin -> https://github.com/loscar234/okoa_sem.git` **[VERIFIED]**
- **Pre-Existing Local Working Tree Changes (11 files, preserved completely untouched):**
  - `M apps/api/dist/main.js`
  - `M apps/api/dist/main.js.map`
  - `M apps/api/src/main.ts`
  - `M apps/api/tsconfig.build.tsbuildinfo`
  - `M apps/mobile/.env`
  - `M apps/mobile/assets/.env`
  - `M apps/mobile/lib/core/config/env_config.dart`
  - `M apps/mobile/lib/core/platform/auth_interceptor.dart`
  - `M apps/mobile/lib/features/auth/data/remote_auth_repository_impl.dart`
  - `M apps/mobile/lib/features/schedules/presentation/screens/recurring_schedule_screen.dart`
  - `M apps/mobile/test/features/schedules/recurring_schedule_test.dart`

---

## 3. Current Application Identity & Versioning

| Property | Value | Source & Evidence | Status |
| :--- | :--- | :--- | :--- |
| **Package / Application ID** | `com.okoasem.mobile` | `apps/mobile/android/app/build.gradle.kts` (`namespace`, `applicationId`) | **[VERIFIED]** |
| **Pubspec Package Name** | `mobile` | `apps/mobile/pubspec.yaml` (`name: mobile`) | **[VERIFIED]** |
| **Version (`versionName` + `versionCode`)** | `1.0.0+1` (`versionName = "1.0.0"`, `versionCode = 1`) | `apps/mobile/pubspec.yaml` (`version: 1.0.0+1`), `apps/mobile/android/local.properties` | **[VERIFIED]** |
| **Android Launcher Label** | `"mobile"` (main manifest) vs `"OKOA SEM"` (`strings.xml`) | `src/main/AndroidManifest.xml` (`android:label="mobile"`) vs `res/values/strings.xml` (`app_name = OKOA SEM`) | **[VERIFIED]** |
| **minSdk / targetSdk / compileSdk** | `24` (Android 7.0) / `36` (Android 16) / `36` | `build.gradle.kts` -> `FlutterExtension.kt` (`minSdkVersion = 24`, `targetSdkVersion = 36`, `compileSdkVersion = 36`) | **[VERIFIED]** |
| **NDK / Java / Kotlin / Gradle / AGP** | NDK `28.2.13676358`, Java `17`, Kotlin plugin `2.4.0`, Gradle `9.3.1`, AGP `9.1.1` | `build.gradle.kts`, `settings.gradle.kts`, `gradle-wrapper.properties`, `FlutterExtension.kt` | **[VERIFIED]** |
| **Flutter / Dart SDK** | Flutter `3.47.4` (`stable`), Dart `3.13.3` (`sdk: ^3.13.3` in `pubspec.yaml`) | `flutter --version`, `apps/mobile/pubspec.yaml` | **[VERIFIED]** |
| **Settings About Version Display** | Hardcoded literal `'1.0.0 (1)'` | `apps/mobile/lib/features/settings/presentation/settings_screen.dart` (`_AboutSection`) | **[VERIFIED]** |

### Gaps Identified in Identity & Versioning

- **Hardcoded UI Version:** `_AboutSection` in `settings_screen.dart` hardcodes `const Text('1.0.0 (1)')` instead of reading runtime package metadata via `package_info_plus`. Additionally, tapping the version row (`Key('about_version_row')`) 7 times activates `developerModeActiveProvider` (or opens `/diagnostics` when already active), so any future "Check for Updates" UI should use a dedicated button/row rather than overloading the version tap handler. **[VERIFIED]**
- **Application Label Mismatch:** `AndroidManifest.xml` sets `android:label="mobile"` instead of `@string/app_name` (`"OKOA SEM"`), which causes Android installers and launcher/system dialogs to show `"mobile"` unless corrected before public release. **[VERIFIED]**
- **Missing Update Dependencies & Permissions:**
  - `pubspec.yaml` includes `dio: ^5.11.1`, `path_provider: ^2.1.6`, `flutter_riverpod: ^3.4.3`, `go_router: ^18.1.0`, and `flutter_local_notifications: ^22.3.3`, but has **no** `package_info_plus`, `open_file` / native `FileProvider` install bridge, or `url_launcher`. **[VERIFIED]**
  - `AndroidManifest.xml` (`src/main`) is missing `<uses-permission android:name="android.permission.INTERNET" />`, `<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />`, `<provider>` (`FileProvider`), and `res/xml/file_paths.xml`. **[VERIFIED]**
  - `usesCleartextTraffic="true"` is enabled globally in `src/main/AndroidManifest.xml`, and `dioProvider` / `AuthInterceptor` / `EnvConfig` currently default to local LAN HTTP `http://10.129.134.153:3000`. Note also that `dioProvider` injects `AuthInterceptor` (which attaches `Bearer` JWTs and calls `onSessionExpired()` on certain auth failures), so update checks and APK downloads MUST use a separate, unauthenticated `Dio` instance rather than `dioProvider`. **[VERIFIED]**

---

## 4. Android Signing & Upgrade Compatibility Assessment

### Current Signing State

**PRODUCTION SIGNING IDENTITY NOT YET VERIFIED.**

- `apps/mobile/android/app/build.gradle.kts` (`buildTypes.release`) configures `signingConfig = signingConfigs.getByName("debug")` with the default Flutter template `TODO` comment. No `release` `signingConfigs` block exists. **[VERIFIED]**
- No `.jks`, `.keystore`, or `key.properties` files exist in the repository working tree or Git history; root `.gitignore` ignores `*.jks`, `*.keystore`, and `local.properties`. **[VERIFIED]**
- The only compiled APK on disk is a local universal debug build (`apps/mobile/build/app/outputs/apk/debug/app-debug.apk` and `flutter-apk/app-debug.apk`, 182,441,029 bytes, built `2026-11-12 09:40:18`). Verification via `apksigner.bat verify --print-certs` confirmed it is signed only by the ephemeral machine-local Android Debug certificate:
  - `Signer #1 certificate DN: C=US, O=Android, CN=Android Debug` **[VERIFIED]**
  - `Signer #1 certificate SHA-256 digest: 66de342fb661ad169f3a6ebb988b868e23c7d00daaee5a16158d0828d9707a89` **[VERIFIED]**
  - (`C:\Users\Hp\.android\debug.keystore` exists locally.) **[VERIFIED]**

### Why Signing Continuity Is Mission-Critical for OKOA SEM

Android enforces signature matching on every package upgrade (`INSTALL_FAILED_UPDATE_INCOMPATIBLE` if mismatched):

1. **Same `applicationId` + Same Release Certificate = In-Place Update Preserves All Data:** Future releases signed with the same production keystore will upgrade `com.okoasem.mobile` smoothly when `newVersionCode >= installedVersionCode` (monotonically increasing).
2. **Debug Key or Changed Key = Forced Uninstall & Total Data Loss:** If any early user installs an APK signed with a temporary/debug key (or if the production keystore is later lost or replaced), Android will **refuse** in-place upgrades. Users would be forced to **uninstall first**, which permanently wipes:
   - Local Drift SQLite database (`okoa_sem.sqlite`: offline tasks, schedules, unplanned-day state, unsynced mutations in `LocalSyncQueue`),
   - `FlutterSecureStorage` JWT tokens and cached offline session profile (`auth_access_token`, `auth_refresh_token`, `auth_user_profile`),
   - Native `okoa_enforcement_prefs`,
   - Granted special Android permissions (`AccessibilityService`, `PACKAGE_USAGE_STATS`, `SYSTEM_ALERT_WINDOW`, battery optimization exemption).
3. **Never Publish Debug Builds:** `app-debug.apk` (~182 MB) includes debug symbols, Dart VM service/observatory, different `debug.keystore` keys per developer machine, and must never be distributed publicly (`apps/web/src/config/release.ts` already explicitly blocks `app-debug.apk` URLs).

### Signing Strategy Options (Requires User Decision)

- **Recommended for Direct APK Website + GitHub Releases Distribution:** Generate a dedicated local upload/release keystore (RSA 2048/4096 or ECDSA, long validity e.g. 25+ years) **outside the repo**, record its public SHA-256 certificate fingerprint on the website/docs, back up the keystore + passwords securely offline, and configure `android/key.properties` (local, gitignored) + Base64-encoded GitHub Actions Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) — **keeping `Gitleaks` clean**. **[REQUIRES USER CONFIRMATION]**
- **Future Google Play Store Consideration:** Note that **Play App Signing** re-signs Play-distributed APKs with Google's app-signing key while you upload with your upload key. If you simultaneously distribute APKs via GitHub/website *and* later Google Play with Play App Signing enabled, the Play certificate and website APK certificate would differ unless the website serves a Play-signed universal APK or only distributes Play Store links. This decision must be finalized before issuing v1.0.0 to public users. **[REQUIRES USER CONFIRMATION]**

---

## 5. Public Website (`apps/web`) Findings

- **Stack & Location:** Standalone Next.js `16.4.6` (App Router) + React `19.3.0` + Tailwind CSS `4.3.3` + Vitest `5.1.0` application in `apps/web/`. Routes are strictly public: `/`, `/features`, `/how-it-works`, `/download`, `/privacy`, `/support`, `/robots.ts`, `/sitemap.ts`. **[VERIFIED]**
- **Admin Portal Isolation:** Zero `/admin` routes, layouts, or admin auth endpoints exist anywhere in `apps/web/` or `apps/api/`. Future work must preserve this separation. **[VERIFIED]**
- **Current APK & Release Metadata Mechanism:**
  - `apps/web/src/config/release.ts` (`getApkReleaseConfig()`) reads `NEXT_PUBLIC_APK_DOWNLOAD_URL`, `NEXT_PUBLIC_APP_VERSION` (default `"1.0.0"`), `NEXT_PUBLIC_APP_VERSION_CODE` (default `"1"`), `NEXT_PUBLIC_RELEASE_DATE`, `NEXT_PUBLIC_APK_SIZE`, `NEXT_PUBLIC_MIN_ANDROID_VERSION` (default `"Android 7.0 (API 24)+"`), `NEXT_PUBLIC_APK_SHA256`, `NEXT_PUBLIC_RELEASE_NOTES`, and `NEXT_PUBLIC_SUPPORT_EMAIL`. **[VERIFIED]**
  - `sanitizeDownloadUrl()` rejects empty values, `example.com`, `placeholder`, `app-debug.apk`, and non-`http:`/`https:` protocols. **[VERIFIED]**
  - `apps/web/.env.example` leaves `NEXT_PUBLIC_APK_DOWNLOAD_URL=` and `NEXT_PUBLIC_APK_SHA256=` blank, so `DownloadCard` and `DownloadButton` currently display **"Release Pending" / "Official APK Release Pending"**. **[VERIFIED]**
  - `apps/web/next.config.ts` sets only `{ images: { unoptimized: true } }`; no static export (`output: 'export'`) is forced, and no hosting platform config (`vercel.json`, `netlify.toml`, `firebase.json`) is committed yet. Deployment target (`Vercel` vs Node host) **[REQUIRES USER CONFIRMATION]**.
- **Website Update Gap:** Because `NEXT_PUBLIC_*` variables are baked in at Next.js build time, publishing a new GitHub Release will **not** automatically update `apps/web` unless either:
  1. `apps/web` fetches live release metadata at runtime / via ISR (`fetch` with `next: { revalidate: 300 }` against GitHub Releases API or a published `latest.json` manifest URL), OR
  2. GitHub Actions triggers a website deploy hook / PR updating release metadata env/config on each tagged release.

---

## 6. Backend API (`apps/api`) & Release Endpoint Assessment

- **Stack & Architecture:** NestJS `12` (`@nestjs/common: ^12.0.1`, `@nestjs/core: ^12.0.1`), Prisma `^6.19.3`, PostgreSQL `16` (`docker-compose.yml`), global `ThrottlerGuard` (`100` req / `60s`), `@nestjs/terminus` health checks (`/health/live`, `/health/ready`). **[VERIFIED]**
- **Existing Controllers (`apps/api/src/`):**
  - `AppController` (`GET /`)
  - `HealthController` (`GET /health/live`, `GET /health/ready`)
  - `AuthController` (`@Controller('auth')`: `@Public()` `register`, `login`, `refresh`, `forgot-password`, `reset-password`; `@UseGuards(JwtAuthGuard)` `logout`, `me`, `sessions`)
  - `TasksController`, `ScheduleTemplatesController`, `SyncController`, `PaymentsController` (`/payments/*`, `/daraja/callback`), `UsersController` (`DELETE /users/me`) **[VERIFIED]**
- **Release / Version Endpoints:** None exist (`NOT FOUND`). Static APK hosting is not configured in `apps/api`. **[VERIFIED]**
- **Production Hosting Status:** `apps/api/src/main.ts` currently defaults CORS to `http://localhost:3000,http://10.129.134.153:3000` and listens on `0.0.0.0:3000`; mobile `.env` defaults point to `http://10.129.134.153:3000`. No public HTTPS production domain for `apps/api` is verified in the repo. **[REQUIRES USER CONFIRMATION]**

### Evaluation of Metadata & APK Hosting Options

| Option | Pros | Cons / Risks | Recommendation |
| :--- | :--- | :--- | :--- |
| **A. GitHub Releases (APK) + Static `latest.json` (on GitHub Releases asset or CDN/`apps/web` public)** | Zero backend infra cost or uptime dependency; CDN-backed HTTPS downloads; works even when `apps/api` is local/offline or undergoing maintenance; CI-native (`softprops/action-gh-release`); supports SHA-256 verification and split/universal release APKs cleanly. | Cannot enforce per-user staged rollouts or backend DB logging without adding a small endpoint later. | **Recommended (Primary)** — simplest, most reliable, matches public download website architecture. |
| **B. NestJS Public Endpoint (`GET /app-version` or `GET /releases/latest`) + GitHub Releases APK** | Dynamic server-controlled force-update flags / minimum `versionCode` without redeploying client/web. | Tightly couples update availability to `apps/api` public HTTPS hosting (which is not yet deployed in production); blocked if API is unreachable. | **Optional Phase 2 Addition** (only after `apps/api` has public HTTPS hosting), or keep static `latest.json` as primary fallback. |
| **C. Serving ~25–60 MB APKs directly from NestJS (`apps/api`) or `apps/web/public/*.apk`** | Single origin. | Bloats Git repo / Next.js deployment bundle limits (Vercel/Git limits), wastes Node/API bandwidth, risks `ThrottlerGuard` interference, poor range/resume CDN performance. | **Not Recommended.** |

---

## 7. GitHub Actions & CI/CD Findings

All five existing workflows under `.github/workflows/` are quality/security gates only:

| Workflow | Triggers | Key Steps | Artifacts / Signing / Release | Status |
| :--- | :--- | :--- | :--- | :--- |
| `mobile-quality.yml` | Push/PR to `main` (`apps/mobile/**`), `workflow_dispatch` | Java 21, Flutter `stable`, `flutter pub get`, `dart format`, `flutter analyze --no-fatal-infos`, `flutter test`, `flutter build apk --debug` (3-attempt retry) | No release build, no signing, no artifact upload, no version bump/tag check | **[VERIFIED]** |
| `android-quality.yml` | Push/PR to `main` (`apps/mobile/android/**`), `workflow_dispatch` | Java 21, Flutter `stable`, `./gradlew :app:assembleDebug`, `lintDebug`, `testDebugUnitTest` | Debug only; no release signing | **[VERIFIED]** |
| `backend-quality.yml` | Push/PR to `main` (`apps/api/**`), `workflow_dispatch` | Node `26.x`, `npm ci`, `format`, `lint`, `tsc --noEmit`, `npm run test`, `npm run build` | None | **[VERIFIED]** |
| `web-quality.yml` | Push/PR to `main` (`apps/web/**`), `workflow_dispatch` | Node `22`, `npm ci`, `eslint`, `typecheck`, `npm test`, `npm run build` | Build passes with empty `NEXT_PUBLIC_APK_*` env vars | **[VERIFIED]** |
| `security.yml` | Push/PR to `main`, `workflow_dispatch` | `gitleaks/gitleaks-action@v2` (`fetch-depth: 0`), `npm audit --audit-level=high --omit=dev` in `apps/api` | Strictly blocks any committed keys/secrets (`.gitleaks.toml` allowlists `docs/.*` only) | **[VERIFIED]** |

### Gaps Identified in CI/CD

- **No Release Workflow (`NOT FOUND`):** No workflow triggers on Git tags (`v*.*.*`) or `workflow_dispatch` release parameters, decodes keystore secrets, builds `--release` APK(s) + computes SHA-256 + `latest.json`, verifies APK certificate/metadata, or publishes GitHub Releases (`permissions: contents: write`). **[VERIFIED]**
- **Workflow Runner Notes:** `mobile-quality.yml` uses `ubuntu-latest`, `java-version: '21'`, and `flutter-action@v2` (`channel: 'stable'`), which already works with Gradle `9.3.1` / AGP `9.1.1`. Release builds in CI will additionally need `INTERNET` in `src/main/AndroidManifest.xml`, proper `--release` signing via env/properties, and verification of bundled `.env` / production `API_BASE_URL` strategy (note: debug CI currently checks out `apps/mobile/assets/.env` — sensitive values like `DARAJA_*` must never be committed or leaked into public release APKs or `Gitleaks`-scanned commits!). **[VERIFIED]**

---

## 8. Data Preservation, Enforcement Continuity & Security Risks

### Storage & Session Continuity Across Updates

An in-place APK update (`MY_PACKAGE_REPLACED` with matching `com.okoasem.mobile` and matching signing certificate) preserves the Android app sandbox (`filesDir`, `shared_prefs`, Keystore entries):

1. **Drift SQLite Database (`okoa_sem.sqlite`):** Stored at `getApplicationDocumentsDirectory()/okoa_sem.sqlite` (`apps/mobile/lib/core/database/app_database.dart`), also accessed directly by Kotlin via `File(context.filesDir.parentFile, "app_flutter/okoa_sem.sqlite")` (`EnforcementPolicyValidator.kt`). Current `schemaVersion = 11`, with full sequential `onUpgrade` blocks (`from < 2` through `from < 11`) and `PRAGMA foreign_keys = ON`. Schema v11 preserves all 9 tables (`AppPreferences`, `LocalDailySchedules`, `LocalTasks`, `LocalOverrides`, `LocalScheduleTemplates`, `LocalScheduleOccurrences`, `LocalCompletionRecords`, `LocalOverrideRecords`, `LocalSyncQueue`). **Rule:** Every future schema change must increment `schemaVersion` and add an idempotent `if (from < N)` block—never destructive reset. **[VERIFIED]**
2. **Secure Auth Storage (`FlutterSecureStorage`):** Stores `auth_access_token`, `auth_refresh_token`, `auth_user_profile` (`AuthInterceptor`, `RemoteAuthRepositoryImpl`, `AuthController`). Preserved across valid in-place upgrades. Note: `AndroidOptions(resetOnError: true)` means any Android Keystore decryption exception wipes stored auth keys (triggering re-login cleanly without corrupting SQLite). **[VERIFIED]**
3. **Native Enforcement State (`SharedPreferences` `"okoa_enforcement_prefs"`):** Stores `restricted_packages`, `is_enforcement_active`, `scheduled_tasks_json`, `override_expires_at`, `active_task_title`, `active_window_end_ms`, `is_total_lockdown`, `total_lockdown_day_key`, `is_user_authenticated` (`EnforcementPolicyValidator.kt`). Preserved across updates. **[VERIFIED]**
4. **Upgrade Recovery Hooks (`MY_PACKAGE_REPLACED`):** Both `BootReceiver` and `ScheduledNotificationBootReceiver` register for `android.intent.action.MY_PACKAGE_REPLACED` in `AndroidManifest.xml`. `BootReceiver.onReceive` re-evaluates `EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(...)`, reschedules `DailyLockdownReceiver.scheduleNextAlarms(...)`, and restarts `EnforcementForegroundService.start(...)`. **Caveat to verify in Phase 2:** `BootReceiver` restarts `EnforcementForegroundService`, while `TaskStartReceiver` alarms should also be checked/re-scheduled on `MY_PACKAGE_REPLACED` because Android cancels pending `AlarmManager` alarms on package replacement/force-stop. **[PARTIALLY VERIFIED]**

### Android Package-Installer, Security & UX Constraints

1. **No Silent Self-Updates (OS Constraint):** Because `com.okoasem.mobile` is a standard non-privileged user app (not Device Owner / Play Store system installer), Android forbids silent background installation. In-app updates MUST:
   - Declare `<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />`,
   - Download the APK over HTTPS into app-private cache/files storage,
   - Verify SHA-256 digest (and optionally signer check) before proceeding,
   - Direct user to grant "Install unknown apps" (`Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES` if `!packageManager.canRequestPackageInstalls()`),
   - Launch the system package installer via `FileProvider` `content://` URI (`ACTION_VIEW` / `ACTION_INSTALL_PACKAGE`) or `PackageInstaller` session API, where the user taps **"Update"** on Android's native confirmation sheet. **[VERIFIED]**
2. **Android 13+ (API 33+) Sideloaded "Restricted Settings" Risk:** On Android 13+, APKs sideloaded directly via standard browser/file-manager `ACTION_VIEW` are flagged by Android, which can block newly enabling Accessibility Service ("Restricted setting") unless the user opens App Info -> Allow restricted settings. An existing installation where `EnforcementAccessibilityService` is *already* enabled generally keeps its binding across `MY_PACKAGE_REPLACED`, whereas using `android.content.pm.PackageInstaller` session APIs (or documenting Restricted Settings clearly on `/download` and `/how-it-works`) minimizes friction on Android 13–16 (`targetSdk = 36`). **[PARTIALLY VERIFIED]**
3. **Production Secret & Transport Hygiene:**
   - **Bundled `assets/.env` Warning:** `pubspec.yaml` bundles `assets/.env`, and `EnvConfig` reads `DARAJA_CONSUMER_KEY`, `DARAJA_CONSUMER_SECRET`, `DARAJA_PASSKEY`. Shipping Daraja sandbox/production credentials inside a public APK asset lets anyone extract them by unzipping the APK! Public releases should route Daraja STK operations strictly through `apps/api` and strip/exclude Daraja secrets from `assets/.env` (or compile non-secret `API_BASE_URL` / update manifest URL via `--dart-define`). **[VERIFIED / SECURITY RISK]**
   - **Cleartext HTTP (`usesCleartextTraffic="true"`) & `INTERNET` Missing:** Move `INTERNET` into `src/main/AndroidManifest.xml`, remove or scope `usesCleartextTraffic` to debug builds only, and require `https://` for both `API_BASE_URL` and update manifest / APK downloads. **[VERIFIED]**
4. **Offline-First & Downgrade Protection:** Update checks MUST fail open silently (never block launch, Settings, offline tasks, or 7:00 AM lockdown when offline or timeout occurs). Update parser must compare numeric `versionCode` (`remote.versionCode > installed.versionCode`) to strictly prevent downgrades and update loops. **[VERIFIED]**

---

## 9. Risk Matrix

| Risk | Severity | Likelihood | Impact | Mitigation |
| :--- | :--- | :--- | :--- | :--- |
| **Publishing APK signed with debug key or losing keystore** | Critical | High (currently configured) | Breaks all future in-place updates; forces uninstall & wipes SQLite/tokens/permissions | Create & back up single production keystore before first public release; block CI release if signed by `CN=Android Debug` |
| **Release APK built without `INTERNET` permission** | Critical | Guaranteed today | Login, sync, M-Pesa, and update checks all fail offline in `--release` | Add `<uses-permission android:name="android.permission.INTERNET" />` to `src/main/AndroidManifest.xml` |
| **Leaking Daraja/API secrets inside `assets/.env` in public APK or Git** | Critical | High | Credential theft via APK decompilation; Gitleaks CI failure | Keep secrets out of APK `assets/.env` and repo; pass public URLs via `--dart-define` / server-side Daraja proxy |
| **Clearing user SQLite DB / auth on upgrade or broken `from < N` migration** | High | Medium | Loss of schedules, sync queue, unplanned-day state | Keep `applicationId`, increment `schemaVersion` incrementally, add Drift migration tests + `MY_PACKAGE_REPLACED` test |
| **Website showing stale/pending APK after GitHub Release** | Medium | High | Users download outdated version or see "Release Pending" | Make `apps/web/src/config/release.ts` consume live manifest/GitHub Release (ISR) or CI deploy hook |
| **Notification/Alarm cancellation after `MY_PACKAGE_REPLACED`** | Medium | Medium | Missed scheduled task alarms until app reopened | Audit `BootReceiver` / `TaskStartReceiver` / `DailyLockdownReceiver` rescheduling on `MY_PACKAGE_REPLACED` |
| **Update check hijacking `dioProvider` (`AuthInterceptor`)** | Medium | Medium | Accidental JWT leakage to third-party CDN or spurious logouts on 401 | Use dedicated unauthenticated `Dio` client + HTTPS + SHA-256 verification before launching installer |
| **Android 13+ Sideload Restricted Settings friction** | Medium | High | New installers confuse Accessibility lockouts on Android 13–16 | Use `PackageInstaller` session API where helpful and document clear Android 13+ steps on `/how-it-works` |

---

## 10. Recommended Architecture

The simplest, lowest-risk, zero-cost production architecture uses **GitHub Releases** as the canonical signed binary & manifest store, read by both **OKOA SEM Mobile (dedicated unauthenticated update client)** and **OKOA SEM Web (server-side cached fetch / ISR)**, keeping `apps/api` focused purely on user/task/sync/M-Pesa data.

```mermaid
flowchart LR
    DEV["Maintainer pushes git tag vX.Y.Z"] --> GHA["GitHub Actions: release-android.yml"]

    subgraph CI["Release CI Pipeline (ubuntu-latest)"]
        GHA --> SIGN["Decode Keystore from GitHub Secrets<br/>(zero secrets committed)"]
        SIGN --> BUILD["flutter build apk --release<br/>(with INTERNET + REQUEST_INSTALL_PACKAGES + FileProvider)"]
        BUILD --> VERIFY["Verify APK Signature != Android Debug<br/>Compute SHA-256 & File Size<br/>Generate version.json manifest"]
        VERIFY --> PUB["Publish GitHub Release vX.Y.Z<br/>Assets: okoa-sem-vX.Y.Z.apk + version.json + checksums.txt"]
    end

    subgraph DIST["Distribution & Clients"]
        PUB -->|"HTTPS + ISR / Server Fetch"| WEB["OKOA SEM Public Website (apps/web)<br/>/download displays version, notes, SHA-256 & APK link"]
        PUB -->|"HTTPS GET version.json (fail-open)"| APP["OKOA SEM Android App (com.okoasem.mobile)"]
    end

    subgraph ONDEVICE["On-Device In-Place Update Flow"]
        APP -->|"versionCode > current?"| PROMPT["Optional / Required Update Prompt<br/>& Settings > About Check"]
        PROMPT -->|"Download APK + verify SHA-256"| CACHE["App-private APK cache"]
        CACHE -->|"REQUEST_INSTALL_PACKAGES + FileProvider"| OS["Android System Package Installer<br/>(User taps Update)"]
        OS -->|"MY_PACKAGE_REPLACED<br/>(Same packageId + Same Cert)"| KEEP["Preserved: okoa_sem.sqlite, SecureStorage,<br/>okoa_enforcement_prefs, Accessibility & BootReceiver"]
    end
```

---

## 11. Step-by-Step Implementation Roadmap

Each phase should be implemented cleanly in small, independently testable PRs:

- **Phase 2A — Release Foundations & Security Fixes (`apps/mobile`):**
  - Add `<uses-permission android:name="android.permission.INTERNET" />` and fix `android:label="@string/app_name"` in `apps/mobile/android/app/src/main/AndroidManifest.xml`.
  - Remove cleartext HTTP reliance for production (`--dart-define` / release `.env` hygiene, confirm Daraja keys are never shipped in public release APK assets).
  - Generate and securely back up the permanent production Android keystore outside the repo; wire `android/key.properties` / environment-variable `signingConfigs.create("release")` in `build.gradle.kts` (keeping debug fallback only for local debug builds); configure GitHub Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`).
  - Verify `flutter build apk --release` installs over an earlier release APK (`adb install -r`) with `okoa_sem.sqlite` and sessions intact.

- **Phase 2B — Release CI/CD Automation (`.github/workflows/release-android.yml`):**
  - Trigger on version tags `v*.*.*` (and `workflow_dispatch` dry-run).
  - Run tests & analyzer, build release APK(s), compute SHA-256 and byte size, generate machine-readable `version.json` (`versionName`, `versionCode`, `minAndroidSdk`, `sha256`, `apkUrl`, `releaseNotes`, `releasedAt`, `minSupportedVersionCode`), verify signer is NOT `Android Debug`, and publish to GitHub Releases.

- **Phase 2C — Dynamic Website Release Feed (`apps/web`):**
  - Update `apps/web/src/config/release.ts` (keeping `NEXT_PUBLIC_*` override compatibility and existing `release.test.ts` behavior) so `/download` and `/` optionally hydrate live metadata from the published `version.json` / GitHub Releases endpoint with short server revalidation (`revalidate`), falling back safely to `"Release Pending"` if invalid.

- **Phase 2D — In-App Version Checker & Self-Update Flow (`apps/mobile`):**
  - Add `package_info_plus` (plus `url_launcher` for browser fallback) and a clean Kotlin `MethodChannel` + `FileProvider` + `REQUEST_INSTALL_PACKAGES` installer helper (or `PackageInstaller` session API).
  - Wire `_AboutSection` in `settings_screen.dart` to read live `versionName (versionCode)` via `package_info_plus` and expose a `"Check for Updates"` action.
  - Implement a Riverpod update controller using a dedicated unauthenticated `Dio` client to fetch `version.json` over HTTPS (fail-open silently when offline), compare `versionCode`, download APK with progress, **verify SHA-256 checksum**, guide `canRequestPackageInstalls()` permission if needed, and launch Android's package installer.
  - Verify `BootReceiver` / `DailyLockdownReceiver` / `TaskStartReceiver` behavior on `MY_PACKAGE_REPLACED` during an active task and during unplanned-day lockdown.

- **Phase 2E — Production Infrastructure Readiness:**
  - Deploy `apps/api` on public HTTPS (replacing LAN `http://10.129.134.153:3000` in release builds), confirm public `NEXT_PUBLIC_SITE_URL` (`https://okoasem.app` or chosen host), and verify support contact email (`NEXT_PUBLIC_SUPPORT_EMAIL`).

---

## 12. Decisions Needed From Project Owner

1. **Signing & Distribution Channel Strategy:** Will OKOA SEM initially distribute strictly via Direct APK (GitHub Releases + website), or do you also plan a Google Play Store release later (which impacts Play App Signing vs APK signature compatibility)? **[REQUIRES USER CONFIRMATION]**
2. **Production Keystore Custody:** Where will the master Android release `.jks` keystore and its passwords be stored and backed up outside this repository, and are you ready to add GitHub Actions Secrets (`ANDROID_KEYSTORE_BASE64`, alias, passwords) before tagging `v1.0.0`? **[REQUIRES USER CONFIRMATION]**
3. **Production Domains & Hosting:**
   - What is the final live hosting URL for `apps/web` (`https://okoasem.app` or another domain, Vercel vs self-hosted)?
   - What is (or will be) the public HTTPS URL for `apps/api` (currently configured only for LAN `http://10.129.134.153:3000` in dev `.env`)?
   - What verified support email (`NEXT_PUBLIC_SUPPORT_EMAIL`) should be published? **[REQUIRES USER CONFIRMATION]**
4. **Update UX Policy:** Should updates on launch be non-blocking ("Update Available" banner/prompt + manual check in Settings), or should a `minSupportedVersionCode` threshold force-block outdated versions once API breaking changes occur? **[REQUIRES USER CONFIRMATION]**

---

## 13. Verification Checklist Before First Public Release

- [ ] **Signing Verified:** Release APK built using permanent production keystore (`apksigner verify --print-certs` does **not** show `CN=Android Debug`), keystore backed up in at least two secure offline locations, GitHub Secrets configured, and `Gitleaks` workflow green.
- [ ] **Manifest & Network Permissions Verified:** `<uses-permission android:name="android.permission.INTERNET" />` and `<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />` present in `src/main/AndroidManifest.xml`; `android:label="@string/app_name"` displays `"OKOA SEM"`; `FileProvider` + `file_paths.xml` configured; `usesCleartextTraffic` disabled in release builds.
- [ ] **API & Secrets Hygiene Verified:** `apps/mobile` release build targets HTTPS production `API_BASE_URL`; zero Daraja/private secrets shipped inside `assets/.env` or repository files.
- [ ] **In-Place Upgrade Test on Physical Device:** Install `v1.0.0 (1)` signed with release key, log in, create tasks/schedules/preferences, enable Accessibility & Usage permissions, then install `v1.0.1 (2)` over it without uninstalling — confirm zero data loss, preserved session, preserved theme/deadline prefs, and active `MY_PACKAGE_REPLACED` service recovery.
- [ ] **SHA-256 & Downgrade Checks Verified:** Confirm in-app updater rejects corrupted SHA-256 downloads, ignores equal/lower `versionCode`, handles offline mode silently, and `/download` on `apps/web` shows the live version, size, date, checksum, and working HTTPS download link.
