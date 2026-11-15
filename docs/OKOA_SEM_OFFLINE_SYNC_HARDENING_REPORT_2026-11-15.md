# OKOA SEM Offline-to-Online Synchronization Hardening Report

Date: 2026-11-15
Branch: `feature/admin-portal-offline-sync`
Repository: `https://github.com/loscar234/okoa_sem.git`

## Executive result

The existing mobile synchronization architecture was extended rather than replaced. The durable Drift `LocalSyncQueue`, `SyncCoordinatorService`, secure-token authentication path, connectivity/startup/resume triggers, WorkManager callback, and backend `POST /sync` endpoint remain the system of record.

The primary defect was confirmed: the top-level WorkManager callback only logged invocation and returned success. It now constructs the existing database/preferences/secure-storage/Dio/remote-datasource/coordinator stack in the background isolate and performs real synchronization. Periodic work requires a connected network, uses a unique periodic task with keep semantics, and applies exponential WorkManager backoff for transient failures.

A durable SQLite lease was added using the existing `app_preferences` key/value table. This supplements the lifecycle coordinator's in-memory lock and protects against foreground/background overlap across isolates or processes without a schema migration. Queued mutations remain in SQLite until authoritative server acknowledgement; temporary, authentication, validation, and lock-contention failures do not delete queued data.

No payment or Daraja logic was changed. Native offline enforcement remains independent of cloud synchronization. No passwords, access tokens, PINs, raw Accessibility contents, screenshots, unrestricted app-usage history, or unrelated personal activity were added to logs, files, or requests.

## Root cause and implementation

### Background callback

`syncWorkmanagerCallbackDispatcher()` now:

1. Initializes the background Flutter binding and attempts to load the existing `.env` asset.
2. Opens the existing `AppDatabase` against the app's durable SQLite file.
3. Creates `PreferencesRepositoryImpl` over that database.
4. Creates `FlutterSecureStorage` using the existing Android options.
5. Creates a Dio client using `API_BASE_URL` when present and the existing compiled fallback otherwise.
6. Creates `SyncRemoteDataSourceImpl`, which reads the existing secure access-token key and sends authenticated `POST /sync` requests.
7. Invokes `SyncCoordinatorService.synchronize()`.
8. Returns success for successful synchronization and durable auth/validation/lease states; returns retry (`false`) for network/platform failures so WorkManager applies its configured backoff.
9. Closes the background database in `finally`.

The worker does not create a parallel queue or bypass backend idempotency.

### WorkManager scheduling

The lifecycle coordinator now registers:

- Unique task name: `okoa-sem-periodic-sync`.
- Task name: `com.okoasem.sync.periodic`.
- Frequency: one hour (subject to Android WorkManager scheduling limits).
- Constraint: `NetworkType.connected`.
- Backoff: exponential, 15-minute base delay.
- Existing periodic work policy: `ExistingPeriodicWorkPolicy.keep`.

Registration failure is logged as a non-fatal condition; existing foreground triggers remain active. The exact `workmanager` 0.10.10 API was checked against the package source, including the periodic-policy enum.

### Cross-isolate serialization

`SyncCoordinatorService` now claims an expiring five-minute lease in `app_preferences` with an atomic SQLite conditional upsert. A competing coordinator receives `SyncBusyFailure` and leaves the queue untouched. Lease release deletes only the exact owner value, preventing an older worker from deleting a newer worker's lease after expiry.

The in-memory `_isSyncing` lifecycle flag remains useful for duplicate foreground triggers, while the SQLite lease handles the boundary it could not cover: WorkManager and foreground/background isolates.

### Queue durability and retries

- `PENDING` mutations remain durable until `applied` or `duplicates` are returned by the server.
- Temporary/network failures retain mutations and allow bounded coordinator retries followed by WorkManager retry.
- Authentication and validation failures retain mutations for a later authenticated/manual run.
- Server-rejected mutations remain recorded as `FAILED` with the server reason; they are excluded from the pending count but are not silently erased.
- Each attempted pending mutation now records `lastAttemptAt` and increments `retryCount`.
- Existing chronological queue ordering, partial response handling, delta ingestion, cursor updates, and backend idempotency are preserved.
- No `SYNCING` transition was introduced because the existing implementation never claimed rows into that state; the durable lease prevents concurrent processors without adding a stale-row migration.

## Files changed

- `apps/mobile/lib/core/errors/failures.dart` — added `SyncBusyFailure`.
- `apps/mobile/lib/features/sync/data/services/sync_coordinator_service.dart` — added SQLite lease acquisition/release, attempt metadata, pending-count filtering, and durable failure behavior.
- `apps/mobile/lib/features/sync/presentation/services/sync_lifecycle_coordinator.dart` — implemented the real WorkManager callback and constrained unique periodic registration.
- `apps/mobile/test/features/sync/sync_coordinator_test.dart` — added queue-retention/attempt-metadata and concurrent-coordinator lease tests.
- `docs/OKOA_SEM_OFFLINE_SYNC_HARDENING_REPORT_2026-11-15.md` — this report.

No Prisma schema, Prisma migration, payment, Daraja, Android enforcement, or Admin Portal UI files were changed in this hardening pass.

## Validation evidence

### Passed

- `git diff --check`: PASS.
- Backend NestJS build, invoked directly through Node because the installed CLI shim lacks execute permission: PASS.
- Focused in-memory backend synchronization suite `test/sync.e2e-spec.ts`: PASS, 6 tests.
- Web TypeScript typecheck: PASS.
- Web full test suite: PASS, 20/20 tests.
- Web focused Admin Portal suite: PASS, 5/5 tests.
- WorkManager 0.10.10 and platform-interface 0.10.5 API signatures inspected; connected network constraint, exponential backoff, and periodic keep policy confirmed.

### Not fully executable in this environment

- Flutter/Dart: **NOT TESTED — Flutter/Dart unavailable**. Therefore `dart format --set-exit-if-changed .`, `flutter analyze`, `flutter test`, generated Drift verification, and Android compilation could not be run here.
- API PostgreSQL-backed reliability tests: **NOT TESTED — DATABASE_URL unavailable**. The in-memory sync tests passed; the two PostgreSQL reliability tests could not initialize Prisma without `DATABASE_URL`.
- Additive Prisma migration validation: **NOT TESTED — DATABASE_URL unavailable**. No migration was executed and no database was accessed.
- API lint: not completed because the installed type-aware `tsgolint` shim also lacks execute permission. No source lint error was reported before that environment-level failure.
- Physical Android execution: not tested in the sandbox.

Web lint completed with zero errors and 22 existing unused-import warnings. Those unrelated warnings were not changed.

## Privacy, authority, and safety review

The background worker reads only the existing encrypted access token from secure storage and sends the existing synchronization DTO. It does not read or upload passwords, PINs, screenshots, Accessibility event contents, unrestricted app histories, or unrelated activity. Backend payment verification remains authoritative; no local payment confirmation path was touched. Native enforcement and scheduled lockdown behavior do not depend on a successful cloud sync or internet access.

The server remains authoritative for applied/duplicate/rejected mutation results, conflict handling, timestamps, and Admin Portal batch progress. No client-side fake progress was introduced. Existing Admin Portal polling remains limited to active `IN_PROGRESS` batches at approximately three-second intervals.

## Infinix X6728B / Android 15 manual checklist

Perform this checklist on a disposable test account and test backend. Do not use production payment credentials or real private user data.

1. Install a debug/release build and confirm login succeeds; verify the access token is present only through the normal authenticated app flow.
2. Grant only the permissions required by the existing enforcement product. Confirm native enforcement still works with network disabled.
3. Create or edit a task while airplane mode is enabled. Confirm the UI succeeds locally and the mutation appears as pending after force-closing and reopening the app.
4. Reboot the phone with network disabled. Confirm the local task and enforcement state remain available and queued data is retained.
5. Enable Wi-Fi. Confirm the connectivity restoration trigger runs and the server receives the queued mutation once.
6. Disable Wi-Fi during an in-flight sync, then restore it. Confirm no mutation is silently lost and a later run completes or reports a controlled failure.
7. Switch between Wi-Fi and mobile data. Confirm WorkManager only runs when a connected network is available and queued data survives the transition.
8. Background the app, close its UI, and wait for the Android WorkManager window. Confirm the background callback performs `POST /sync` rather than only logging success.
9. Use Android Studio/logcat or backend telemetry to confirm no access token, password, PIN, or raw Accessibility content appears in logs.
10. Start a foreground/manual sync while the worker is active. Confirm one processor acquires the lease and the other exits without duplicate mutations.
11. Expire or invalidate the access token. Confirm the worker does not delete the queue and the app presents the existing sign-in-required state.
12. Make the sync API return a temporary 5xx/timeout. Confirm WorkManager retries with backoff and the queue remains intact.
13. Retry the same request or allow a network retry. Confirm backend idempotency reports duplicates rather than creating duplicate records.
14. Submit a batch containing one malformed mutation and valid mutations. Confirm partial success is retained and the malformed item is recorded with a reason.
15. Confirm the Admin Portal displays authoritative server batch status/counts and polls only while an active `IN_PROGRESS` batch is visible.
16. Test Infinix battery/background restrictions explicitly: allow the app's required background operation or document the OEM limitation if WorkManager is deferred by the device.
17. Repeat after app upgrade and reboot to verify the existing SQLite database and queued mutations remain intact.

## Remaining risks and follow-up

WorkManager timing is system-controlled; Android OEM battery policies can delay periodic work. A physical device run is required to validate the Infinix-specific behavior. Flutter formatting, analyzer, tests, and Android build must be run in CI or a machine with Flutter installed before merging.

The existing additive Prisma migration remains safe by inspection but requires a disposable PostgreSQL validation run before deployment. This report intentionally does not claim migration execution because `DATABASE_URL` was unavailable.

## Git delivery

The work was performed on `feature/admin-portal-offline-sync`, created from the remote feature branch and fast-forwarded to current `main` without rewriting either history. Final commit and remote push status are recorded after the final review.
