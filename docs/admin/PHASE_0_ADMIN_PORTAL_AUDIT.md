# OKOA SEM — Phase 0 Codebase Audit Report (Admin Portal & Offline-First Sync)

**Branch:** `feature/admin-portal-offline-sync` (branched from `main` at `b0c8de8`)  
**Database Status:** PostgreSQL (`okoa_sem_postgres` / `localhost:5432/okoa_sem`), 5 Prisma migrations applied and up to date prior to additive Admin/Sync schema extension.

---

## 1. Existing Architecture Summary

- **Web (`apps/web/`):** Next.js `16.4.6` (React 19, Tailwind CSS v4, Vitest `5.1.0`) currently serving only the public marketing & APK download website (`/`, `/features`, `/how-it-works`, `/download`, `/privacy`, `/support`). Uses a global `RootLayout` rendering `Navbar` and `Footer`. Zero `/admin` routes exist prior to this implementation.
- **Backend API (`apps/api/`):** NestJS `^12.0.1` ESM application (`@prisma/client ^6.19.3`, `bcrypt ^6.0.0`, `@nestjs/jwt ^12.0.3`, `@nestjs/throttler ^6.7.1`, `vitest ^4.1.2`). Global `ValidationPipe` (`whitelist: true`, `forbidNonWhitelisted: true`, `transform: true`), global `ThrottlerGuard` (`ttl: 60000`, `limit: 100`), CORS configured via `CORS_ORIGINS` (`credentials: true`), JSON/urlencoded body limits `1mb`, and request `LoggerMiddleware`.
- **Mobile (`apps/mobile/`):** Flutter `3.47.4` / Dart `3.13.3` with Drift SQLite (`schemaVersion = 11`), `dio`, `flutter_riverpod`, `flutter_secure_storage`, `go_router`, plus native Android Kotlin enforcement services (`EnforcementForegroundService`, `EnforcementAccessibilityService`, `DailyLockdownReceiver`, `BootReceiver`, `EnforcementPolicyValidator`).

---

## 2. Available Database Records & Timestamp Distinction

### Existing Prisma Models (`apps/api/prisma/schema.prisma`)

| Model | Primary Records Stored | Existing Timestamps |
|---|---|---|
| `User` | Student identity (`email`, `passwordHash`, `displayName`, `phoneNumber`, `timezone`) | `createdAt`, `updatedAt` |
| `RefreshToken` | SHA-256 hashed rotating mobile refresh tokens | `expiresAt`, `revokedAt`, `createdAt` |
| `Task` | Tasks (`title`, `description`, `enforcementType`, `status`, `version`) | `createdAt`, `updatedAt` |
| `ScheduleTemplate` | Recurrence patterns, restricted package lists, target steps | `createdAt`, `updatedAt` |
| `ScheduleOccurrence` | Scheduled instances (`startTime`, `endTime`, `status`, `version`) | `startTime`, `endTime`, `actualStartTime` *(nullable, previously unused by sync)*, `actualEndTime` *(nullable)*, `createdAt`, `updatedAt` |
| `CompletionRecord` | Step/time completion logs (`stepsRecorded`, `targetSteps`, `outcome`, `idempotencyKey`) | `completedAt`, `createdAt` |
| `OverrideRecord` | Focus overrides (`overrideType`, `windowMinutes`, `amountKes`, `idempotencyKey`) | `expiresAt`, `createdAt` |
| `PaymentTransaction` | M-Pesa Daraja transactions (`amountKes`, `phoneNumber`, `status`, `checkoutRequestId`, `mpesaReceiptNumber`, `resultCode`, `resultDesc`) | `createdAt` *(initiation)*, `consumedAt`, `updatedAt` *(missing explicit `confirmedAt`)* |
| `AuditLog` | Basic student action audit entries | `createdAt` |

### Critical Timestamp Distinctions Established

1. **Scheduled vs. Actual vs. Server Sync Timestamps:**
   - **Task Creation Time:** `Task.createdAt` (and UTC device origin preserved via sync).
   - **Scheduled Window:** `ScheduleOccurrence.startTime` and `ScheduleOccurrence.endTime`.
   - **Actual Activity Window:** `ScheduleOccurrence.actualStartTime`, `ScheduleOccurrence.actualEndTime`, and `CompletionRecord.completedAt`.
   - **Sync Ingestion Time:** `receivedAt` / `processedAt` on `SyncBatchLog`, `SyncProcessedMutation`, and `RestrictionEvent` (strictly distinct from device-side `occurredAt`).
   - **Payment Lifecycle Times:** `PaymentTransaction.createdAt` (STK push initiated), `PaymentTransaction.confirmedAt` *(new additive field — populated on callback/query confirmation)*, and `PaymentTransaction.consumedAt` (override consumed).

---

## 3. Existing Authentication & RBAC Capabilities

- Mobile student auth (`AuthController`, `JwtStrategy`) uses Bearer JWT (`15m` access token) + SHA-256 rotating `RefreshToken` (`7d`). `Register`/`Login` are throttled (`limit: 5, ttl: 60000`).
- **Missing RBAC & Admin Session Isolation:**
  - `User` has no `role` or `status` fields.
  - Zero `ADMIN` guard, zero HttpOnly cookie auth, zero CSRF protection, zero failed-login lockout counters, and zero separation between public/student auth and private admin sessions.
  - `JwtStrategy` previously fell back to `'fallback_development_secret_only'` when `JWT_SECRET` was omitted.

---

## 4. Missing Backend & Mobile Sync Capabilities Identified

1. **Admin Domain Endpoints:** No `/admin/*` endpoints exist for dashboard aggregations, user management, task/occurrence inspection, restriction event inspection, payment analytics, sync diagnostics, audit log viewer, or filtered `.xlsx` Excel generation.
2. **Offline Sync Queue Disconnect:** Although `apps/mobile` already defines `LocalSyncQueue` and `SyncCoordinatorService`, none of `LocalTaskRepositoryImpl`, `LocalScheduleRepositoryImpl`, `LocalMovementSessionRepositoryImpl`, or `LocalOverrideRepositoryImpl` call `queueMutation()`.
3. **Automatic Sync Triggers:** `connectivity_plus` / background `workmanager` / app-resume automatic synchronization triggers are not wired in `apps/mobile`.
4. **Telemetry & Idempotency Ledgers:** No `RestrictionEvent` persistence (native/Flutter or Postgres), no `SyncBatchLog`, no per-`mutationId` deduplication ledger (`SyncProcessedMutation`), and `SyncService.synchronize` aborts an entire batch inside a single `$transaction` if one mutation fails.
5. **`UsersService.deleteAccount` FK Bug:** `PaymentTransaction.occurrence` uses `onDelete: Restrict`, and `UsersService.deleteAccount()` omits `tx.paymentTransaction.deleteMany(...)` prior to deleting `scheduleOccurrence`.

---

## 5. Security Risks & Privacy Boundaries Enforced

- **No Self-Registration or Default Admin Passwords:** Admin accounts are provisioned solely via CLI (`npm run admin:provision`), never via public HTTP signup or seeded default credentials.
- **Session Storage:** Admin web portal uses `HttpOnly` + `SameSite=Lax` (`Secure` in production) cookies + double-submit `X-CSRF-Token` validation; zero tokens in `localStorage`.
- **PII & Secret Protection:** Phone numbers and M-Pesa callback payloads are redacted/never dumped verbatim into logs or default admin list tables; Daraja secrets remain backend-only.
- **Anonymized/Task-Scoped Restriction Sync Only:** Restriction events sync only event type (`TASK_BLOCK`, `MOVEMENT_GATE`, `UNPLANNED_LOCKDOWN`), outcome (`ACTIVATED`, `RELEASED`, `OVERRIDDEN`, `EXPIRED`), `taskId`/`occurrenceId`, `restrictedCount`, `localDayKey`, and UTC `occurredAt` — never unrestricted app browsing history.

---

## 6. Approved Architecture Decisions (Confirmed by User)

1. **Isolated `/admin` Route Group in `apps/web`:** Separate `(public)` layout (`Navbar`/`Footer` unchanged) and `/admin` layout shell with zero links from public pages.
2. **Additive Non-Destructive Prisma Migration:** Preserve existing PostgreSQL data in `okoa_sem_postgres`; fix `deleteAccount` cascade bug; separate `AdminAuditLog` from user cascade deletion so admin trails remain immutable.
3. **Preserved Feature Scope:** Public download site, Daraja `KES 20` / max 3 paid overrides / `FULL` vs `PARTIAL` rules, and Android 7:00 AM offline enforcement remain completely intact.
