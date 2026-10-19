# OKOA SEM — Phase 11: Backend & Synchronization Readiness Audit

**Document Version:** 1.0.0  
**Audit Date:** October 20, 2026  
**Status:** Complete  
**Scope:** Repository-wide inspection of backend architecture, database configuration, client-side network boundary, DevOps, and cloud synchronization readiness.

---

## 1. Executive Summary

Phase 11 initiates the server-side architecture, cloud persistence, and bidirectional offline-to-online synchronization engine for OKOA SEM. Prior phases (Phases 1 through 10) established an offline-first mobile client on Flutter/Android 15 featuring:
- Local relational database persistence using Drift SQLite (schema version 6).
- Strict local task and schedule management.
- Hardened application enforcement and native accessibility monitoring.
- Step-counter and movement-based verification.
- Emergency break-glass access and temporary academic overrides.
- Client-side authentication repository and HTTP network stack.

This audit assesses the state of `apps/api/`, client-side API integrations in `apps/mobile/`, local and CI/CD DevOps infrastructure, and outlines the step-by-step implementation roadmap for Tasks 2 through 8.

---

## 2. Workspace & Git State

- **Branch:** `main`
- **Working Tree:** Clean (verified via `git status` and `git branch --show-current`).
- **Head Commit:** Up to date with `origin/main` (`d7d4835`).
- **Monorepo Structure:**
  - `apps/mobile/`: Flutter client application (Android target).
  - `apps/api/`: NestJS backend server application.
  - `docs/`: Engineering specifications and phase audits (Phases 1–10).
  - `.github/workflows/`: CI/CD automation pipelines.

---

## 3. Backend Infrastructure Audit (`apps/api/`)

### 3.1 Overview & Architecture State
The `apps/api/` directory contains an initial NestJS v12 boilerplate skeleton initialized with TypeScript and ESM (`"type": "module"`).

| Component | Status | Existing Artifacts | Gaps & Next Steps |
| :--- | :--- | :--- | :--- |
| **Framework & Engine** | Implemented | NestJS 12.0.1, Express platform, RxJS 7.8, Node 26 runtime | Core framework runtime is functional. |
| **Database ORM & Driver** | **Missing** | None installed | No ORM (Prisma or TypeORM) or PostgreSQL driver (`pg`) is present in `package.json`. |
| **Database Migrations** | **Missing** | None | No database schema, migration files, or seed scripts exist. |
| **Domain Modules** | **Missing** | Only root `AppModule`, `AppController`, `AppService` | No modules for Auth, Users, Tasks, Schedules, Overrides, or Sync exist. |
| **Data Transfer Objects (DTOs)** | **Missing** | None | No request validation DTOs; `class-validator` and `class-transformer` are not installed. |
| **Security & Guards** | **Missing** | None | No JWT strategy, Passport integration, bcrypt password hashing, or role/auth guards exist. |
| **Test Infrastructure** | Partial | Vitest (`vitest.config.ts`, `vitest.config.e2e.ts`), 1 sample test (`app.controller.spec.ts`, `app.e2e-spec.ts`) | Testing framework configured, but no domain service, controller, or integration tests exist. |

### 3.2 Backend Dependencies Inspection
`apps/api/package.json` currently declares:
- **Runtime Dependencies:** `@nestjs/common`, `@nestjs/core`, `@nestjs/observe`, `@nestjs/platform-express`, `reflect-metadata`, `rxjs`.
- **Missing Required Dependencies:**
  - Database & ORM: `@prisma/client`, `prisma` (or `@nestjs/typeorm`, `typeorm`, `pg`).
  - Security & Crypto: `@nestjs/jwt`, `@nestjs/passport`, `passport`, `passport-jwt`, `bcrypt` (or `argon2`), `@types/bcrypt`.
  - Validation: `class-validator`, `class-transformer`.
  - Utilities: `dotenv`, `uuid`.

---

## 4. Client-Side API & Network Boundary Audit (`apps/mobile/`)

### 4.1 Implemented Foundations
Earlier mobile phases (particularly Phase 5: Authentication & Session Security) laid network and security foundations:

1. **HTTP Client Configuration (`apps/mobile/lib/core/providers/network_providers.dart`)**:
   - `Dio` client provider (`dioProvider`) configured with default 10-second connect/receive timeouts.
   - Standard headers: `Content-Type: application/json`, `Accept: application/json`.
   - Default local loopback base URL: `http://10.0.2.2:3000` (Android emulator bridge to host).

2. **Authentication Interceptor (`apps/mobile/lib/core/platform/auth_interceptor.dart`)**:
   - Extends `QueuedInterceptor` for queue-safe request and token handling.
   - Automatically injects `Authorization: Bearer <accessToken>` header for non-public paths.
   - Intercepts HTTP 401 Unauthorized responses.
   - Performs automated silent token refresh via `POST /auth/refresh` using isolated `refreshDio`.
   - Automatically retries the original failed request upon successful refresh.
   - Purges secure storage credentials and invokes `onSessionExpired` if refresh fails or credentials become invalid.
   - Zero-knowledge security guarantee: token values are strictly omitted from log streams.

3. **Encrypted Token Storage (`apps/mobile/lib/core/providers/network_providers.dart`)**:
   - Utilizes `FlutterSecureStorage` (`secureStorageProvider`) backed by Android Keystore.
   - Stores `auth_access_token`, `auth_refresh_token`, and cached `auth_user_profile`.

4. **Remote Auth Repository (`apps/mobile/lib/features/auth/data/remote_auth_repository_impl.dart`)**:
   - Complete implementation of `AuthRepository` implementing `login`, `register`, `getCurrentUser`, and `logout`.
   - Standardized error handling converting `DioException` (400, 401, 409, 500) into domain `ValidationFailure` and `PlatformFailure`.

### 4.2 Client Synchronization Gaps

| Entity / Table | Local Drift Table | Sync Metadata in SQLite | Remote Sync Capability |
| :--- | :--- | :--- | :--- |
| **Tasks** | `LocalTasks` | `synced` (`bool`) present | Local flag exists; lacks `remoteId`, `version`, or `lastSyncedAt`. |
| **Schedule Templates** | `LocalScheduleTemplates` | **None** | Completely local; no sync flag or remote tracking. |
| **Schedule Occurrences** | `LocalScheduleOccurrences` | **None** | Completely local; status transitions (`pending`, `active`, `completed`, `missed`) are untracked for remote sync. |
| **Completion Records** | `LocalCompletionRecords` | **None** | Verification records remain isolated on the device. |
| **Override Records** | `LocalOverrideRecords` | **None** | Override and emergency sessions are local only. |
| **Sync Queue & Worker** | `None` | **None** | No offline mutation queue, sync repository, or background synchronization daemon currently exists in `apps/mobile/`. |

---

## 5. DevOps, Infrastructure, and CI/CD Audit

### 5.1 Docker & Local Containerization
- **Docker Compose:** **Missing**. No `docker-compose.yml` exists in root or `apps/api/` to orchestrate PostgreSQL, admin interfaces, or API containers.
- **Dockerfile:** **Missing**. No production or development containerfile exists for `apps/api/`.
- **Environment Configuration:**
  - `apps/api/.env` exists locally with placeholder development keys (`DATABASE_URL=postgresql://postgres:postgres@localhost:5432/okoa_sem_db`).
  - No standardized `.env.example` template exists in the repository root or `apps/api/`.

### 5.2 CI/CD Workflows (`.github/workflows/`)
Existing GitHub Actions workflows:
1. `backend-quality.yml`:
   - Triggers on push and pull requests affecting `apps/api/**`.
   - Executes `npm ci`, `npm run format`, `npm run lint` (oxlint), `npx tsc --noEmit`, `npm run test` (Vitest), and `npm run build`.
   - **Gaps:** Lacks a PostgreSQL container service (`services: postgres`), database migration step (`prisma migrate deploy` or equivalent), and integration test step.
2. `mobile-quality.yml` & `android-quality.yml`:
   - Runs Flutter analyze, format verification, and unit/widget test suites.
3. `security.yml`:
   - Runs Gitleaks secret scanning across commits.

---

## 6. Architecture & Readiness Matrix

| Dimension | Current Status | Required Action for Phase 11 |
| :--- | :--- | :--- |
| **Backend Framework** | Functional Skeleton | Expand NestJS structure into modular architecture. |
| **Database & Persistence** | Not Provisioned | Provision PostgreSQL via Docker; set up Prisma ORM and define models. |
| **Authentication Module** | Mobile contract only | Implement NestJS `/auth/register`, `/auth/login`, `/auth/refresh`, and `/auth/logout` endpoints with bcrypt and JWT. |
| **Domain CRUD APIs** | Not Implemented | Create Tasks, Schedules, and Overrides controllers, services, and repositories. |
| **Sync Protocol** | Defined conceptually | Implement `POST /sync` batch endpoint supporting bidirectional deltas and conflict resolution. |
| **Mobile Sync Engine** | Offline database only | Add sync metadata columns to Drift tables, build offline mutation queue, and wire sync repository. |
| **Containerization** | Not Provisioned | Create `docker-compose.yml` and `apps/api/Dockerfile`. |
| **CI/CD Automation** | Lint & unit test only | Add PostgreSQL container service and migration validation to `backend-quality.yml`. |

---

## 7. Phase 11 Implementation Roadmap (Tasks 2 – 8)

The remaining tasks for Phase 11 are sequenced to establish server foundations, containerize dependencies, implement domain APIs, and integrate the mobile sync engine:

```mermaid
flowchart TD
    T1["Task 1: Audit & Readiness (Complete)"] --> T2["Task 2: Architecture, Schema & Sync Contract Design"]
    T2 --> T3["Task 3: Docker & PostgreSQL Containerization"]
    T3 --> T4["Task 4: NestJS Authentication & Security Guards"]
    T4 --> T5["Task 5: Domain Services & REST APIs (Tasks, Schedules, Completions)"]
    T5 --> T6["Task 6: Bidirectional Cloud Sync Engine (POST /sync)"]
    T6 --> T7["Task 7: Mobile Client Sync Worker & SQLite Migration"]
    T7 --> T8["Task 8: End-to-End Integration, Security Tests & Phase Sign-Off"]
```

### Task Sequencing Breakdown:
- **Task 2 — Architecture, Schema, and Sync Contract Design**:
  - Model PostgreSQL schema (Users, Tasks, Schedules, Occurrences, CompletionRecords, Overrides, SyncLogs).
  - Select and initialize ORM (Prisma recommended for type-safe schema modeling and migrations).
  - Draft formal OpenAPI / JSON sync protocol specification (`docs/phase-11/SYNC_PROTOCOL_SPEC.md`).
- **Task 3 — Containerization & Local Infrastructure**:
  - Create `docker-compose.yml` with PostgreSQL 16+ and optional pgAdmin / Redis.
  - Create multi-stage `Dockerfile` for `apps/api`.
  - Provide root `.env.example` with zero secrets.
- **Task 4 — NestJS Authentication & Security**:
  - Implement `AuthModule` and `UsersModule`.
  - Secure passwords with bcrypt (cost factor $\ge 12$).
  - Issue short-lived JWT access tokens (15 minutes) and cryptographically secure refresh tokens (7 days).
  - Implement `JwtAuthGuard` and validation pipes.
- **Task 5 — Domain Services & REST APIs**:
  - Build modules for Tasks, Schedules, Occurrences, and Completion Records.
  - Implement pagination, filtering by user ownership, and strict DTO validation.
- **Task 6 — Cloud Synchronization Engine**:
  - Build `SyncModule` featuring `POST /sync` endpoint.
  - Process client mutation batches (creates, updates, deletes) inside atomic database transactions.
  - Apply Last-Write-Wins (LWW) resolution based on UTC timestamps.
  - Return server deltas since client's `lastSyncTimestamp`.
- **Task 7 — Mobile Client Sync Integration**:
  - Migrate Drift SQLite schema (bump to version 7) adding sync metadata (`remoteId`, `synced`, `lastSyncedAt`).
  - Implement offline sync queue and network connectivity listener.
  - Connect mobile `SyncRepository` to `dioProvider` and trigger automatic sync upon reconnect or task mutations.
- **Task 8 — Security, Performance, and Verification**:
  - Verify complete end-to-end sync across offline and online transitions.
  - Run security and penetration checks (prevent IDOR, unauthorized access, and credential leakage).
  - Verify full test suite passing in mobile and backend CI workflows.
