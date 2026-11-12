# OKOA SEM — Admin Portal Architecture

> **Branch:** `feature/admin-portal-offline-sync`
> **Last Updated:** 2026-11-12
> **Status:** Production-ready (all tests passing)

---

## 1. Overview

The OKOA SEM Admin Portal is a **private, server-side-rendered executive dashboard** accessible only to provisioned administrators. It is built within the existing monorepo alongside the public marketing website, sharing infrastructure but completely isolated at the routing level.

```
┌─────────────────────────────────────────────────────────┐
│                   apps/web (Next.js 15)                 │
│                                                         │
│  /(public routes)          /admin/* routes              │
│  ┌───────────────┐         ┌─────────────────────────┐  │
│  │ Public Website│         │  Admin Portal           │  │
│  │ (marketing)   │         │  (private / guarded)    │  │
│  └───────────────┘         └────────────┬────────────┘  │
│                                         │               │
└─────────────────────────────────────────┼───────────────┘
                                          │ HTTPS + HttpOnly Cookies
                                          ▼
┌─────────────────────────────────────────────────────────┐
│                   apps/api (NestJS)                     │
│                                                         │
│  /auth/admin/*    Admin Auth & Token Rotation           │
│  /admin/dashboard/*  Telemetry & KPIs                   │
│  /admin/users/*      User Directory & Profile           │
│  /admin/tasks/*      Task Inspector                     │
│  /admin/restrictions/* Restriction Events               │
│  /admin/payments/*   Daraja Override Ledger             │
│  /admin/sync/*       Sync Health Telemetry              │
│  /admin/audit-logs/* Immutable Audit Trail              │
│  /admin/reports/export  Excel Report Builder            │
└──────────────────────────┬──────────────────────────────┘
                           │ Prisma ORM
                           ▼
┌─────────────────────────────────────────────────────────┐
│          PostgreSQL  (okoa_sem_postgres)                 │
│                                                         │
│  User · AdminSession · AdminAuditLog                    │
│  Task · TaskCompletion · Schedule                       │
│  RestrictionEvent · PaymentTransaction                  │
│  SyncProcessedMutation · SyncBatchLog                   │
└─────────────────────────────────────────────────────────┘
```

---

## 2. Public Website Isolation

The public marketing website (`/`, `/download`, `/features`, `/support`) is **completely isolated** from admin routes.

### Mechanism

- `apps/web/src/app/layout.tsx` wraps `<PublicNavWrapper>` and `<PublicFooterWrapper>` around page content.
- Both wrappers are client components that call `usePathname()` and suppress navbar/footer rendering when the path starts with `/admin`.
- **No route groups** (`(public)`) were needed; isolation is achieved purely through pathname detection.
- Zero admin links appear in the public navbar or footer (verified by `admin-portal.test.tsx`).

---

## 3. Authentication Flow

### 3.1 Provisioning

Admin accounts are created via a one-time CLI command — never through the web UI:

```bash
npm run admin:provision
# Prompts: email, name, password
# Creates User with role=ADMIN, hashes password with bcrypt (12 rounds)
# Logs: provision event in AdminAuditLog
```

**Zero hardcoded credentials.** The script lives at `apps/api/src/admin/provision-admin.ts`.

### 3.2 Login

```
POST /auth/admin/login
Body: { email, password }

1. AdminAuthService.login() → verify bcrypt hash
2. Check user.role === ADMIN and user.status !== SUSPENDED
3. Record failed attempt count / lock after threshold
4. Issue access token (15 min) + refresh token (7 days)
5. Set HttpOnly SameSite=Lax cookies:
     okoa_admin_access   (15 min)
     okoa_admin_refresh  (7 days)
6. Set double-submit CSRF cookie:
     okoa_admin_csrf     (readable by JS, same-origin only)
7. Create AdminSession record (IP, user-agent, issuedAt, expiresAt)
8. Log LOGIN event in AdminAuditLog
```

### 3.3 Session Refresh

```
POST /auth/admin/refresh
Cookie: okoa_admin_refresh=<token>
Header: x-csrf-token: <csrf>

1. Verify refresh token signature and expiry
2. Rotate: invalidate old AdminSession, issue new token pair
3. Return new HttpOnly cookies
```

### 3.4 Token Storage Security

| Location | Admin tokens stored? |
|---|---|
| `localStorage` | ❌ Never |
| `sessionStorage` | ❌ Never |
| HttpOnly cookie | ✅ Access + Refresh tokens |
| JS-readable cookie | ✅ CSRF token only (double-submit pattern) |

### 3.5 Logout

```
POST /auth/admin/logout
1. Invalidate AdminSession (mark revokedAt)
2. Clear all three cookies (Max-Age=0)
3. Log LOGOUT event in AdminAuditLog
```

---

## 4. Guards & RBAC

### AdminJwtGuard

Applied to **all** `/admin/*` routes except `/auth/admin/login`.

```typescript
// Verifies:
// 1. okoa_admin_access cookie contains valid JWT
// 2. user.role === UserRole.ADMIN
// 3. user.status !== AccountStatus.SUSPENDED
// 4. AdminSession record exists and is not revoked
```

### AdminCsrfGuard

Applied to all **mutating** admin endpoints (POST/PATCH/DELETE).

```typescript
// Verifies:
// request.cookies['okoa_admin_csrf'] === request.headers['x-csrf-token']
// Prevents CSRF from cross-origin forms
```

### Rate Limiting

- Login endpoint: **5 attempts per 15 minutes** per IP via `@nestjs/throttler`.
- API endpoints: **120 requests per minute** per admin session.

---

## 5. API Endpoint Groups

### 5.1 Dashboard — `/admin/dashboard/*`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/dashboard/stats` | Aggregate KPIs (users, tasks, payments, sync) |
| GET | `/admin/dashboard/trend?days=14` | 14-day daily activity trend |
| GET | `/admin/dashboard/recent-activity` | Last 20 cross-domain events |

### 5.2 Users — `/admin/users/*`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/users` | Paginated user directory (search, filter by status/role) |
| GET | `/admin/users/:id` | Full user profile |
| GET | `/admin/users/:id/tasks` | User's task history |
| GET | `/admin/users/:id/restrictions` | User's restriction events |
| GET | `/admin/users/:id/payments` | User's payment transactions |
| GET | `/admin/users/:id/sync-health` | User's sync telemetry |
| PATCH | `/admin/users/:id/status` | Suspend / reinstate account |

### 5.3 Tasks — `/admin/tasks/*`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/tasks` | Paginated task list (filter by status, user, date) |
| GET | `/admin/tasks/:id` | Task detail with execution windows and restricted apps |

### 5.4 Restrictions — `/admin/restrictions/*`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/restrictions` | Restriction events (filter by type, outcome, date) |
| GET | `/admin/restrictions/:id` | Event detail |

### 5.5 Payments — `/admin/payments/*`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/payments` | Daraja override ledger (paginated) |
| GET | `/admin/payments/:id` | Transaction detail |

> **KES 20 / max 3 paid overrides per occurrence** — these rules are enforced at the mobile and backend level and are not configurable from the admin portal.

### 5.6 Sync Telemetry — `/admin/sync/*`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/sync/batches` | Recent sync batch logs |
| GET | `/admin/sync/queue-health` | Per-user pending mutation counts |
| GET | `/admin/sync/mutations/:mutationId` | Idempotency record lookup |

### 5.7 Audit Logs — `/admin/audit-logs/*`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/audit-logs` | Immutable admin audit trail (filter by action, admin, date) |

> Records are **insert-only**. No UPDATE or DELETE operations are permitted on `AdminAuditLog`.

### 5.8 Reports — `/admin/reports/export`

| Method | Path | Description |
|---|---|---|
| GET | `/admin/reports/export?type=users&from=&to=` | Download `.xlsx` report |

**Available report types:**

| Type | Columns |
|---|---|
| `users` | ID, name, email, phone (masked), status, role, joined, last sync |
| `tasks` | ID, title, user, status, scheduled start/end, actual completion |
| `restrictions` | ID, user, type, outcome, reason, occurred, released |
| `payments` | ID, user, amount, type, phone (masked), initiated, confirmed, status |
| `sync-health` | User, pending mutations, last sync, failed batches, last error |
| `audit-logs` | ID, admin, action, target, IP, timestamp |

**Formula Injection Defense:**

```typescript
function sanitizeExcelValue(value: string): string {
  if (/^[=+\-@\t\r]/.test(value)) return `'${value}`;
  return value;
}
```

All string cell values pass through `sanitizeExcelValue` before being written.

---

## 6. Audit Logging

Every admin action is recorded in `AdminAuditLog`:

```typescript
interface AdminAuditLog {
  id:         string;    // UUID
  adminId:    string;    // FK → User (role=ADMIN)
  action:     string;    // e.g. 'LOGIN', 'SUSPEND_USER', 'EXPORT_REPORT'
  targetType: string?;   // e.g. 'User', 'Task'
  targetId:   string?;   // ID of affected record
  details:    Json?;     // Additional context
  ipAddress:  string;    // Admin client IP
  userAgent:  string?;
  createdAt:  DateTime;  // Immutable timestamp
}
```

`AdminAuditService.log()` is called at the **end** of every successful admin mutation (not before — avoids phantom audit records for failed operations).

---

## 7. Database Models Added

| Model | Purpose |
|---|---|
| `AdminSession` | Tracks active admin sessions; supports remote revocation |
| `AdminAuditLog` | Immutable insert-only admin action log |
| `RestrictionEvent` | Records enforcement events (type, outcome, timestamps) |
| `SyncProcessedMutation` | Server-side idempotency store (mutationId → processed) |
| `SyncBatchLog` | Per-batch sync telemetry (outcome, duration, counts) |

**Enums added:** `UserRole`, `AccountStatus`, `RestrictionEventType`, `RestrictionOutcome`, `SyncBatchOutcome`

**Migration:** `20261112080130_add_admin_portal_and_sync_telemetry`

---

## 8. Admin Portal UI Pages

| Route | Purpose |
|---|---|
| `/admin/login` | Secure login with rate-limit messaging |
| `/admin` | Executive dashboard: stat cards + 14-day trend + recent activity |
| `/admin/users` | Paginated user directory, search, status/role filter |
| `/admin/users/[id]` | Tabbed profile: Account, Tasks, Restrictions, Payments, Sync Health |
| `/admin/tasks` | Task inspector with scheduled vs actual timestamp columns |
| `/admin/tasks/[id]` | Task detail: execution windows, restricted apps list |
| `/admin/restrictions` | Restriction events with type/outcome filter |
| `/admin/payments` | Daraja override ledger (masked phone, KES amounts) |
| `/admin/reports` | 6 report cards with date range picker + direct download |
| `/admin/audit-logs` | Immutable admin audit trail with action filter |
| `/admin/settings` | Admin profile + active session manager with individual revocation |

**Styling:** Dark executive sidebar layout, Tailwind CSS, consistent with OKOA SEM brand palette.

---

## 9. Security Checklist

| Concern | Implementation |
|---|---|
| Credential storage | Bcrypt (12 rounds), never plaintext |
| Token storage | HttpOnly SameSite=Lax cookies only |
| CSRF | Double-submit cookie pattern |
| Rate limiting | 5 login attempts / 15 min per IP |
| Session revocation | Per-session `AdminSession.revokedAt`; settings page shows all active sessions |
| Audit trail | Every admin action logged immutably |
| Excel injection | `sanitizeExcelValue` on all string cells |
| Public isolation | `PublicNavWrapper` / `PublicFooterWrapper` suppress nav on `/admin/*` |
| Zero hardcoded creds | Provisioning CLI only |
| Suspended admin block | `AdminJwtGuard` checks `user.status !== SUSPENDED` |
