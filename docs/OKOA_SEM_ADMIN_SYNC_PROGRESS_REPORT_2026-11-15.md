# OKOA SEM Admin Portal Crash Fix and Live Sync Progress Report

Date: 2026-11-15

## Executive result

The three reported Admin Portal runtime crashes were reproduced from the source contracts and fixed at the API boundary. The backend pagination helper returns `{ data, total, page, limit, totalPages }`, while the web client expected page-specific properties such as `users`, `restrictions`, and `logs`. Those properties were therefore `undefined`, and the pages crashed when calling `.length` or `.map`.

The fix now normalizes the shared backend pagination envelope into the page-specific client shape. Malformed list responses become controlled API errors and render the existing error state rather than crashing the page. The users directory also displays authoritative synchronization metadata from the existing `SyncBatchLog` model, including status, processed/total counts, stage, and a real-data progress bar. It polls every three seconds only while at least one returned user has an `IN_PROGRESS` batch.

No credentials, tokens, payment secrets, private raw device activity, or sensitive logs were added.

## Root cause and fix

| Page | Undefined value | Root cause | Fix |
|---|---|---|---|
| `/admin/users` | `res.users`, then `users` | Backend `AdminUsersService` uses the shared `buildPaginatedResult`, which returns `data`; the client expected `users`. | Normalize `{ data, ...pagination }` at `adminApi.getUsers`, then return the page contract `{ users, meta }`. The page retains explicit loading, empty, and error states. |
| `/admin/restrictions` | `res.restrictions`, then `restrictions` | Backend restriction listing also returns shared `data`; the client expected `restrictions`. | Normalize at `adminApi.getRestrictions`, then return `{ restrictions, meta }`. Added a functional Retry action. |
| `/admin/audit-logs` | `res.logs`, then `logs` | The audit service returned `{ data, total, page, limit, totalPages }`, unlike the client’s expected `{ logs, meta }`. | Standardized the backend audit service on `buildPaginatedResult` and normalized at the API boundary. Added a functional Retry action. |

The same confirmed mismatch was corrected for tasks, payments, and sync-batch list clients. Search parameters were also aligned with the backend pagination DTO: the web client now sends `q`, not `search`.

## Admin page state handling

Affected list pages initialize their list state to an empty array, render a loading row before accessing list data, render intentional zero-record states, and show a controlled error state. The shared API normalizer rejects a missing or non-array list instead of silently converting a server contract failure into a misleading empty database state.

The following route-level behavior is covered by source review and focused component tests:

- `/admin/users`: loading, empty data, error/retry, populated rendering, pagination, and sync status display.
- `/admin/restrictions`: loading, empty data, error/retry, populated rendering, and pagination.
- `/admin/audit-logs`: loading, empty data, error/retry, populated rendering, and pagination.
- `/admin/tasks` and `/admin/payments`: their list contracts are normalized and their error states have Retry actions.
- Existing dashboard, settings, reports, detail routes, authentication guard, and responsive shell were not redesigned.

## Synchronization architecture

The implementation extends the existing durable synchronization path; it does not create a parallel queue or make enforcement depend on the Admin Portal.

```text
Mobile enforcement
    ↓
Local SQLite queue (durable while offline)
    ↓
Connectivity restored / existing coordinator starts POST /sync
    ↓
Backend creates or resumes SyncBatchLog as IN_PROGRESS
    ↓
Each mutation is processed transactionally with existing idempotency and partial-batch handling
    ↓
SyncBatchLog records processedItems, successfulItems, failedItems, currentStage, and updatedAt
    ↓
Backend finalizes COMPLETED, PARTIAL_SUCCESS, or FAILED with completedAt and error category summary
    ↓
Admin users endpoint returns the latest batch metadata per user
    ↓
Users directory polls only while an IN_PROGRESS batch is visible and renders actual progress
```

Progress is calculated from server-recorded counts:

```text
progressPercentage = processedItems / max(1, totalItems) * 100
```

There is no timer-driven or fake percentage animation. A zero-item batch is represented safely with zero processed items and no division-by-zero behavior. The status metadata is task-scoped synchronization metadata only; it does not expose raw usage history, accessibility contents, passwords, tokens, PINs, or private device logs.

### Batch fields added

The existing `SyncBatchLog` model was extended additively with:

- `status`: `IN_PROGRESS`, `COMPLETED`, `PARTIAL_SUCCESS`, or `FAILED`.
- `startedAt`, `updatedAt`, and `completedAt`.
- `totalItems`, `processedItems`, `successfulItems`, and `failedItems`.
- `currentStage`.

Existing batch rows receive a safe `COMPLETED` default through the migration. No records are deleted or rewritten by the migration.

## API contract changes

### Paginated admin lists

Before, the web client expected inconsistent shapes:

```json
{ "users": [], "meta": {} }
{ "restrictions": [], "meta": {} }
{ "logs": [], "meta": {} }
```

The backend actually uses the shared shape:

```json
{
  "data": [],
  "total": 0,
  "page": 1,
  "limit": 15,
  "totalPages": 1
}
```

The authenticated web API client now validates the shared shape and adapts it once for each existing page consumer. An invalid shape raises a controlled `502`-style client error message: `The server returned an invalid list response.`

### User synchronization metadata

The users list now additionally exposes approved synchronization metadata per user:

```json
{
  "activeSyncBatchId": "...",
  "activeSyncStatus": "IN_PROGRESS",
  "activeSyncTotalItems": 25,
  "activeSyncProcessedItems": 18,
  "activeSyncSuccessfulItems": 18,
  "activeSyncFailedItems": 0,
  "activeSyncStage": "Synchronizing task",
  "activeSyncStartedAt": "...",
  "activeSyncUpdatedAt": "..."
}
```

The endpoint remains protected by the existing admin JWT and CSRF guards.

## Files changed

- `apps/api/prisma/schema.prisma` — additive `SyncBatchStatus` enum and progress fields.
- `apps/api/prisma/migrations/20261115224000_add_sync_batch_progress/migration.sql` — additive migration; no deletion or destructive rewrite.
- `apps/api/src/sync/sync.service.ts` — creates, updates, and finalizes authoritative batch progress while retaining transactional idempotency and partial success.
- `apps/api/src/admin/users/admin-users.service.ts` — returns latest per-user batch progress metadata.
- `apps/api/src/admin/sync/admin-sync.service.ts` — safely ignores the temporary nullable outcome group in summary aggregation.
- `apps/api/src/admin/audit/admin-audit.service.ts` — aligns audit logs with the shared pagination envelope.
- `apps/web/src/lib/admin-api.ts` — shared pagination normalization, malformed-response handling, and `q` search parameter.
- `apps/web/src/lib/admin-types.ts` — progress and normalized batch types.
- `apps/web/src/app/admin/users/page.tsx` — responsive real-data status indicator, progress bar, controlled polling, and retry state.
- `apps/web/src/app/admin/audit-logs/page.tsx` — Retry action.
- `apps/web/src/app/admin/restrictions/page.tsx` — Retry action.
- `apps/web/src/app/admin/tasks/page.tsx` — Retry action.
- `apps/web/src/app/admin/payments/page.tsx` — Retry action.
- `apps/web/tests/admin-portal.test.tsx` — pagination normalizer, malformed-response, and empty-state regressions.

## Testing evidence

- Web typecheck: **PASS**.
- Web full test suite: **PASS, 20/20 tests**.
- Focused admin portal tests: **PASS, 5/5 tests**.
- Web production build: **PASS**; all existing Admin routes compiled.
- Web lint: **PASS, 0 errors, 23 existing warnings**.
- Backend TypeScript compilation: **PASS**.
- Backend focused synchronization suite: **PASS, 6/6 tests**.
- Backend full suite: **66 passed; 15 skipped; 3 PostgreSQL-backed suites could not initialize because `DATABASE_URL` was not configured**.
- Prisma schema validation with a non-production placeholder URL: **PASS**.
- Migration preflight: **NOT RUN** because it correctly requires a real `DATABASE_URL`; no database was accessed.
- Migration diff against a live shadow database: **NOT RUN** because no PostgreSQL server was available; no migration was applied.
- Flutter/Dart checks: **NOT RUN** because Flutter is not installed.
- Physical-device responsive testing: **NOT TESTED**.
- Real Safaricom payment testing and production synchronization: **NOT TESTED**.

## Safety and remaining risks

The existing historical destructive migration remains unresolved and was not run. The new sync-progress migration is additive, but it must still be applied first to a disposable PostgreSQL database and reviewed against the target database’s migration state before deployment.

The current mobile WorkManager callback limitation remains from the previous audit: the callback logs and returns success, but does not yet implement true background synchronization. Existing connectivity/startup/resume sync behavior and durable queue handling remain unchanged. Offline enforcement remains local and independent of synchronization.

The progress is real once the additive migration is deployed and the backend records are available. Until then, the new fields cannot be persisted by an un-migrated production database; deployment must therefore apply the reviewed migration before enabling the new UI behavior.

No physical device, production database, production deployment, live Safaricom callback, or real user synchronization session was accessed during this work.
