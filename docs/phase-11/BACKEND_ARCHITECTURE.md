# OKOA SEM — Phase 11: Backend Architecture Specification

**Document Version:** 1.0.0  
**Status:** Approved Architectural Standard  
**Target Platform:** NestJS 12 (Node.js 26 ESM) & PostgreSQL 16+ (Prisma ORM)  
**Author:** Antigravity (Google DeepMind Agentic Pair Programmer)

---

## 1. Executive Overview & System Topology

The OKOA SEM backend API provides cloud persistence, identity management, and bidirectional delta synchronization for the OKOA SEM mobile application. The backend is designed around an **Offline-First, Server-Authoritative Synchronization** paradigm:

1. **Client Independence**: The mobile app functions with full autonomy offline using its local Drift SQLite database (Phases 1–10).
2. **Deterministic Delta Sync**: When connectivity is available, the mobile client exchanges delta mutations with the backend via atomic batches (`POST /sync`).
3. **Tenant / User Isolation**: Every database entity is strictly scoped to an authenticated user (`userId`). Cross-tenant data leakage is prevented at both the service layer and database query level.
4. **Structured Clean Layering**: Controllers handle HTTP route dispatch, serialization, and status codes; domain services encapsulate business logic and invariants; repositories interact with PostgreSQL exclusively via Prisma ORM.

```
+-----------------------------------------------------------------------------------+
|                                 MOBILE CLIENT                                     |
|  Flutter 3.47 / Android 15                                                        |
|  - Drift SQLite (Local Source of Truth)                                           |
|  - Offline Mutation Queue                                                         |
|  - Dio HTTP Client + AuthInterceptor                                              |
+-----------------------------------------+-----------------------------------------+
                                          |
                                          | HTTPS / JSON (Bearer JWT)
                                          v
+-----------------------------------------------------------------------------------+
|                                NESTJS BACKEND API                                 |
|                                                                                   |
|  +--------------------+  +----------------------+  +---------------------------+  |
|  |    Global Pipes    |  |     Global Guards    |  |     Exception Filters     |  |
|  |  ValidationPipe    |  |     JwtAuthGuard     |  |   HttpExceptionFilter     |  |
|  +--------------------+  +----------------------+  +---------------------------+  |
|                                                                                   |
|  +-----------------------------------------------------------------------------+  |
|  |                            CONTROLLER LAYER                                 |  |
|  |  AuthController | TasksController | SchedulesController | SyncController     |  |
|  |  HistoryController | HealthController                                      |  |
|  +-----------------------------------------------------------------------------+  |
|                                         |                                         |
|  +-----------------------------------------------------------------------------+  |
|  |                             SERVICE LAYER                                   |  |
|  |  AuthService | TasksService | SchedulesService | SyncEngineService          |  |
|  |  HistoryService | HealthService                                            |  |
|  +-----------------------------------------------------------------------------+  |
|                                         |                                         |
|  +-----------------------------------------------------------------------------+  |
|  |                           PERSISTENCE LAYER                                 |  |
|  |  PrismaService (Client Connection Pool, Migrations, Multi-tenant Scoping)   |  |
|  +-----------------------------------------------------------------------------+  |
+-----------------------------------------+-----------------------------------------+
                                          |
                                          | PostgreSQL TCP
                                          v
+-----------------------------------------------------------------------------------+
|                             POSTGRESQL 16+ DATABASE                               |
|  - Users | Tasks | ScheduleTemplates | ScheduleOccurrences                         |
|  - CompletionRecords | OverrideRecords | SyncAuditLogs                             |
+-----------------------------------------------------------------------------------+
```

---

## 2. Core NestJS Module Structure

The backend application is divided into five cohesive feature modules, one infrastructure database module, and one diagnostics module:

```
apps/api/src/
|-- app.module.ts
|-- main.ts
|-- common/
|   |-- decorators/            # @CurrentUser(), @Public()
|   |-- filters/               # Global HttpExceptionFilter
|   |-- guards/                # JwtAuthGuard
|   |-- interceptors/          # TransformInterceptor, LoggingInterceptor
|   `-- pipes/                 # Custom validation pipes
|-- modules/
|   |-- prisma/                # PrismaClient singleton & lifecycle management
|   |-- auth/                  # Identity, registration, JWT tokens, bcrypt
|   |-- tasks/                 # Task definitions (time, app, movement)
|   |-- schedules/             # Recurrence templates and occurrences
|   |-- history/               # Completion verification & override audit logs
|   |-- sync/                  # Bidirectional sync engine & conflict resolution
|   `-- health/                # Liveness, readiness, database health checks
`-- prisma/
    |-- schema.prisma          # Authoritative PostgreSQL schema definition
    `-- migrations/            # Versioned SQL migrations
```

---

### 2.1 Users & Auth Module (`AuthModule` & `UsersModule`)
Responsible for student identity, credential hashing, and session tokens conforming to the Phase 5 Authentication Contract (`docs/phase-5/AUTHENTICATION_CONTRACT.md`).

- **Key Responsibilities**:
  - User registration (`POST /auth/register`) with uniqueness constraints on email.
  - Secure credential verification (`POST /auth/login`) using `bcrypt` (work factor $\ge 12$).
  - Token issuance:
    - **Access Token**: Short-lived (15 minutes), signed RS256 or HS256 JWT containing `{ sub: userId, email: string }`.
    - **Refresh Token**: High-entropy cryptographically secure random token (7 days), stored in PostgreSQL hashed with SHA-256 for rotation and revocation.
  - Silent token refresh (`POST /auth/refresh`) implementing single-use refresh token rotation.
  - Clean logout (`POST /auth/logout`) which revokes the active refresh token family.
  - Profile retrieval (`GET /auth/me`) scoped to the authenticated user.

---

### 2.2 Tasks & Schedules Module (`TasksModule` & `SchedulesModule`)
Maintains the master catalogue of student tasks, schedule templates, and scheduled occurrences.

- **Key Responsibilities**:
  - Validation of three distinct task types:
    - `TaskType.time`: Dedicated time block (no app restrictions, no movement tracking).
    - `TaskType.application`: Focus block with whitelisted/blacklisted packages (`restrictedApps: string[]`, `permittedApps: string[]`).
    - `TaskType.movement`: Physical activity verification block (`movementConfig: { targetStepDelta, timeLimitMinutes, requireContinuousTracking, rebootReconciliationPolicy }`).
  - Schedule template authoring (`startTime`, `endTime`, `recurrenceRules: number[]`, `timezonePolicy`).
  - Dynamic occurrence expansion and status reconciliation (`pending`, `active`, `completed`, `missed`, `cancelled`).
  - Optimistic locking using integer `version` columns to prevent concurrent overwrites.

---

### 2.3 Synchronization Module (`SyncModule`)
The core bidirectional delta synchronization engine powering offline-first reliability.

- **Key Responsibilities**:
  - Single atomic batch endpoint: `POST /sync`.
  - Ingestion of client mutation payloads containing creates, updates, and deletes for tasks, templates, occurrences, completions, and overrides.
  - Conflict Resolution Strategy:
    - **Last-Write-Wins (LWW)** with UTC microsecond timestamps (`clientTimestamp` vs. `updatedAt`).
    - Integer entity versioning: mutations against older versions are evaluated against server state.
    - Soft Deletion (`deletedAt` timestamp) for tombstones so deletions propagate across all client devices.
  - Emission of server delta changes that occurred since the client's `clientSyncTimestamp`.
  - Idempotency key tracking via client-provided transaction IDs to ensure network retries do not duplicate state.

---

### 2.4 History Module (`HistoryModule`)
Maintains completion outcomes, override logs, and audit trails while enforcing data minimization.

- **Key Responsibilities**:
  - Persistence of task completion records (`status`, `isVerifiedBySystem`, `recordedAt`).
  - Tracking of academic overrides and break-glass emergency access sessions (`localDayKey`, `reason`, `isEmergency`, `createdAt`, `expiresAt`).
  - Zero-Knowledge Privacy Guarantee: Audit records strictly exclude raw screen content, SMS bodies, phone numbers, or GPS coordinates.
  - Bounded telemetry retention policies.

---

### 2.5 Health & Diagnostics Module (`HealthModule`)
Provides liveness, readiness, and subsystem telemetry for container orchestrators and monitoring tools.

- **Key Responsibilities**:
  - Liveness probe (`GET /health/live`): Confirms the HTTP server process is running and event loop is responsive.
  - Readiness probe (`GET /health/ready`): Executes a lightweight query against PostgreSQL (`SELECT 1`) to ensure database connectivity.
  - Detailed system metrics (`GET /health`): Reports database connection pool statistics, memory utilization, and uptime.

---

## 3. Separation of Concerns & Request Pipeline

Every incoming HTTP request traverses a strictly ordered NestJS pipeline:

```
[HTTP Request]
      |
      v
[Global Exception Filter]  <-- Captures and formats all unhandled errors
      |
      v
[Global Guards]            <-- Evaluates JwtAuthGuard (validates Bearer token)
      |
      v
[Global Validation Pipe]   <-- class-validator (whitelists, validates, transforms)
      |
      v
[Controller]               <-- Validates route params, invokes domain service
      |
      v
[Domain Service]           <-- Enforces business invariants, tenant isolation
      |
      v
[Prisma Service]           <-- Queries PostgreSQL via pooled connection
```

### 3.1 Controller Layer Guidelines
- Controllers must never execute raw SQL, construct complex ORM queries, or mutate state directly.
- Controllers accept validated DTOs, extract the authenticated user identity via the custom `@CurrentUser()` decorator, and delegate to domain services.
- Controllers return clean JSON envelopes with standard HTTP status codes (`200 OK`, `201 Created`, `204 No Content`).

### 3.2 Service Layer Guidelines
- Services contain pure business logic and transaction boundaries.
- All database queries must include `where: { userId: currentUser.id }` (except administrative or public health endpoints).
- Multi-step operations (e.g. applying a sync batch across 5 tables) must be wrapped inside a `prisma.$transaction()`.

### 3.3 Validation Pipeline Guidelines
The application configures a global `ValidationPipe` in `main.ts`:
```typescript
app.useGlobalPipes(
  new ValidationPipe({
    whitelist: true,              // Strips unexpected fields not defined in the DTO
    forbidNonWhitelisted: true,  // Rejects requests containing unrecognized properties
    transform: true,             // Automatically transforms primitive strings to DTO types
    transformOptions: {
      enableImplicitConversion: true,
    },
  }),
);
```

---

## 4. Multi-Tenancy & User Isolation Policy

OKOA SEM enforces strict logical tenant isolation:

1. **Owner-Bound Relations**:
   - Every domain table (`Task`, `ScheduleTemplate`, `ScheduleOccurrence`, `CompletionRecord`, `OverrideRecord`) includes a mandatory `userId` foreign key referencing the `User` table.
2. **Implicit Query Scoping**:
   - Repository/Service methods require `userId` as the first parameter. No read or write operation may omit user filtering.
3. **IDOR Defense (Insecure Direct Object Reference)**:
   - Requesting `GET /tasks/:id` verifies both `id: taskId` AND `userId: currentUser.id`. If a record belongs to another user, the API responds with `404 Not Found` (rather than `403 Forbidden`) to prevent resource enumeration attacks.

---

## 5. Security Architecture

| Security Domain | Implementation Standard |
| :--- | :--- |
| **Password Hashing** | `bcrypt` with minimum cost factor of `12`. Passwords are never logged or stored in plaintext. |
| **JWT Access Tokens** | Signed with HMAC-SHA256 (or RSA-SHA256). Expiration locked to `15m`. Payload contains only `sub` and `email`. |
| **Refresh Tokens** | Cryptographically secure 256-bit random strings, stored hashed (`SHA-256`) in PostgreSQL. Expiration locked to `7d`. |
| **HTTP Security Headers** | `helmet` configured for security headers (HSTS, X-Content-Type-Options, Frameguard). |
| **CORS Policy** | Whitelisted client origins for development and production. Disallows arbitrary `*` origins in production. |
| **Rate Limiting** | `@nestjs/throttler` configured on authentication endpoints (e.g., max 5 login attempts per minute per IP). |
| **Secret Management** | Loaded exclusively via environment variables (`process.env`). Zero hardcoded secrets in source control. |

---

## 6. Standard Error Envelope Specification

All non-2xx HTTP responses follow a consistent, predictable JSON error envelope:

```json
{
  "statusCode": 400,
  "message": "Validation failed",
  "error": "Bad Request",
  "details": [
    "title must be longer than or equal to 1 characters",
    "taskType must be one of the following values: time, application, movement"
  ],
  "timestamp": "2026-10-20T02:30:00.000Z",
  "path": "/tasks"
}
```

- `statusCode`: Mirror of the HTTP status code.
- `message`: High-level summary of the error.
- `error`: Standard HTTP error name (`Bad Request`, `Unauthorized`, `Conflict`, etc.).
- `details`: Array of specific field-level validation messages (present on validation failures).
- `timestamp`: UTC ISO8601 instant when the error occurred.
- `path`: The requested endpoint URL.
