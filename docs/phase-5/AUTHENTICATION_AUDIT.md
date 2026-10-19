# OKOA SEM — Phase 5: Authentication & Onboarding Readiness Audit

**Audit Date:** October 18, 2026  
**Auditor:** Carlos Nduva  
**Target Scope:** Backend API (`apps/api/`), Mobile Application (`apps/mobile/`), and Monorepo Architecture  
**Status:** Approved & Baselined  

---

## 1. Executive Summary & Verdict

This audit provides an evidence-based assessment of the authentication and onboarding readiness for the OKOA SEM project across both the NestJS backend API and Flutter mobile client.

### Explicit Readiness Verdict:
> **The backend is NOT ready to handle real logins or user authentication.**
> 
> The NestJS backend (`apps/api`) is currently an unconfigured initial project skeleton with only a default `GET /` ("Hello World!") endpoint. It has zero authentication dependencies, zero user models, zero password hashing libraries, zero JWT handlers, and zero database connection or ORM schemas.
> 
> **Strategic Implication for Phase 5:**
> The mobile application (`apps/mobile`) **must establish the UI/UX foundation first**. Mobile development should implement onboarding screens, authentication UI (Sign In / Sign Up), local authentication state machines, route guards, and a decoupled authentication repository interface (backed initially by mock/local storage or Drift SQLite) so the user experience is fully functional and testable independently of API availability.

---

## 2. Workspace & Git State

Verification performed on October 18, 2026:
- **Active Branch**: `main` (`git branch --show-current` confirmed `main`)
- **Working Tree**: Completely clean (`git status` reported `nothing to commit, working tree clean`)
- **Remote Sync**: Fully synchronized with `origin/main` (commit `6975948`)

---

## 3. Backend API Inspection (`apps/api/`)

### 3.1 Dependencies Inspection (`package.json`)
The dependencies of `apps/api/package.json` were inspected:
```json
"dependencies": {
  "@nestjs/common": "^12.0.1",
  "@nestjs/core": "^12.0.1",
  "@nestjs/observe": "^0.3.0",
  "@nestjs/platform-express": "^12.0.1",
  "reflect-metadata": "^0.2.2",
  "rxjs": "^7.8.1"
}
```
* **Auth Dependencies**: Missing. No `@nestjs/passport`, `passport`, `@nestjs/jwt`, `jsonwebtoken`, `bcrypt`, `argon2`, or OAuth libraries.
* **Database / ORM Dependencies**: Missing. No `@prisma/client`, `prisma`, `typeorm`, `drizzle-orm`, `pg`, or database drivers installed.

### 3.2 Source Code & Architecture (`src/`)
Inspection of `apps/api/src/` revealed:
* `apps/api/src/app.controller.ts`: Single `GET /` endpoint returning `'Hello World!'`.
* `apps/api/src/app.module.ts`: Root module importing only NestJS `ObserveModule`.
* `apps/api/src/app.service.ts`: Returns string constant.
* `apps/api/src/main.ts`: Default NestJS bootstrap listening on `process.env.PORT ?? 3000`.
* **Auth Modules / Controllers / Guards**: None exist. There are no AuthController, AuthService, JwtAuthGuard, or Passport strategies.

### 3.3 Database Schemas & Migrations
* No `prisma/schema.prisma`, TypeORM entity files, or Drizzle schema definitions exist anywhere in `apps/api`.
* No database migrations exist.
* Although `apps/api/.env` contains template variables (`DATABASE_URL`, `JWT_SECRET`, `JWT_EXPIRATION`), these variables are unreferenced and unused in the codebase.

### 3.4 Backend Gap Matrix
| Category | Existing | Incomplete | Missing | Hard Evidence |
| :--- | :---: | :---: | :---: | :--- |
| **Auth Dependencies** | — | — | **Missing** | Zero auth packages in `package.json` |
| **User Model & DB Schema** | — | — | **Missing** | No Prisma/TypeORM/SQL schema files |
| **Password Hashing** | — | — | **Missing** | No `bcrypt` or `argon2` references |
| **JWT Generation & Verification** | — | — | **Missing** | No `@nestjs/jwt` or token service |
| **Auth Guards & Middleware** | — | — | **Missing** | No `CanActivate` guards or strategies |
| **Auth Endpoints** | — | — | **Missing** | No `/auth/login`, `/auth/register`, `/auth/refresh` |
| **Environment Configuration** | Template (`.env`) | — | — | Placeholders exist in `.env` but unread |

---

## 4. Mobile Application Inspection (`apps/mobile/`)

### 4.1 Dependencies Inspection (`pubspec.yaml`)
Inspection of `apps/mobile/pubspec.yaml` revealed the following dependencies:
```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  drift: ^2.35.2
  sqlite3_flutter_libs: ^0.6.0+eol
  path_provider: ^2.1.6
  path: ^1.9.1
  flutter_riverpod: ^3.4.3
  uuid: ^4.6.0
```
* **Secure Token Storage**: Missing. Neither `flutter_secure_storage` nor equivalent encrypted storage is present. (Note: Unencrypted key-value storage exists via Drift `AppPreferences`).
* **HTTP / Network Client**: Missing. Neither `dio` nor `http` is in `pubspec.yaml`.
* **Declarative Routing**: Missing. Neither `go_router` nor `auto_route` is present. Navigation currently relies on direct `MaterialPageRoute` and inline screen switching.

### 4.2 Feature Structure & Code Inspection (`lib/`)
Inspection of `apps/mobile/lib/` revealed:
* **Feature Directories**:
  - `lib/features/tasks/`: Full clean architecture implemented (domain entities, mappers, local Drift repository, Riverpod controller).
  - `lib/features/schedules/`: Domain entities (`ScheduleTemplateEntity`, `ScheduleOccurrenceEntity`) implemented.
  - `lib/features/enforcement/`: Domain entity (`EnforcementStateEntity`) implemented.
  - `lib/features/settings/`: Presentation component (`AppearanceSettingsSection`) implemented.
  - `lib/features/movement/`: Directory scaffolded with `.gitkeep`.
  - **`lib/features/auth/`**: **Missing**. No authentication module, controllers, or entities exist.
  - **`lib/features/onboarding/`**: **Missing**. No onboarding walkthrough or setup wizard exists.
* **Database State (`lib/core/database/app_database.dart`)**:
  - Schema contains `AppPreferences`, `LocalTasks`, `LocalOverrides`.
  - No `User` or `Session` table exists.
  - `AppPreferences` is capable of storing lightweight key-value flags (e.g. `onboarding_completed: "true"`, `auth_mode: "offline"`), but no auth keys are currently defined.
* **Application Root (`lib/main.dart`)**:
  - Directly boots into `Phase3IntegrationScreen` inside `MaterialApp(home: ...)`.
  - Zero routing guard logic, zero authentication state branching, and zero splash screen redirect.

### 4.3 Mobile Gap Matrix
| Category | Existing | Incomplete | Missing | Hard Evidence |
| :--- | :---: | :---: | :---: | :--- |
| **Secure Token Storage** | — | — | **Missing** | No `flutter_secure_storage` in `pubspec.yaml` |
| **Network Client** | — | — | **Missing** | No `dio` or `http` in `pubspec.yaml` |
| **Declarative Router** | — | — | **Missing** | No `go_router` in `pubspec.yaml`; `main.dart` uses `home:` |
| **Auth State Management** | — | — | **Missing** | No auth notifier or provider in `lib/` |
| **Login / Sign-Up UI** | — | — | **Missing** | No auth presentation screens or widgets |
| **Onboarding Flow** | — | — | **Missing** | No onboarding walkthrough screens or flags |
| **Local Preferences Storage** | `AppPreferences` (Drift) | — | — | Key-value table available for flags |
| **Design System Components** | Complete (`lib/shared/`) | — | — | `AppButton`, `AppTextField`, `AppCard` ready for forms |

---

## 5. Architectural Gap Analysis & Strategy

```
+-----------------------------------------------------------------------------------+
|                           CURRENT STATE ARCHITECTURE                              |
+-----------------------------------------------------------------------------------+
|  Mobile Client (apps/mobile):                                                     |
|    - Root MaterialApp -> Direct home: Phase3IntegrationScreen                    |
|    - No Routing / No Route Guards / No Auth State                                 |
|    - Purely Offline Tasks & Settings in Drift SQLite                              |
|                                                                                   |
|  Backend API (apps/api):                                                          |
|    - NestJS Default Skeleton -> GET / ('Hello World!')                            |
|    - No Auth module, No User model, No Database connection                        |
+-----------------------------------------------------------------------------------+
                                         |
                                         v
+-----------------------------------------------------------------------------------+
|                        PHASE 5 TARGET STATE ARCHITECTURE                          |
+-----------------------------------------------------------------------------------+
|  1. Declarative Routing & State Machine:                                          |
|     - Integrate `go_router` with redirect guard evaluating auth / onboarding state|
|     - Routes: `/onboarding`, `/login`, `/register`, `/home`                       |
|                                                                                   |
|  2. Decoupled Auth Repository Pattern:                                            |
|     - Domain: `AuthRepository` (login, register, logout, getSession, saveTokens)  |
|     - Data: `LocalAuthRepository` / `MockAuthRepository` (offline-first contract) |
|     - Future Data: `RemoteAuthRepository` via `dio` once NestJS API lands         |
|                                                                                   |
|  3. Secure Persistence & Flags:                                                   |
|     - Store session tokens securely via `flutter_secure_storage`                  |
|     - Store user preferences / onboarding flag via Drift `AppPreferences`         |
|                                                                                   |
|  4. Polished UI with Spatial Dark Tokens:                                         |
|     - Onboarding Carousel / Pager utilizing `AppButton` and `AppColors`           |
|     - Login & Register screens utilizing `AppTextField`, `AppCard`, validation    |
+-----------------------------------------------------------------------------------+
```

---

## 6. Actionable Implementation Plan for Phase 5

1. **Add Required Mobile Dependencies**:
   - `go_router`: For declarative routing, deep linking, and redirect-based auth guards.
   - `flutter_secure_storage`: For encrypted storage of auth/refresh tokens.
2. **Establish the Authentication Domain Layer**:
   - Create `UserEntity` (`id`, `email`, `displayName`, `createdAt`).
   - Create `AuthSessionEntity` (`token`, `refreshToken`, `expiresAt`, `user`).
   - Define abstract `AuthRepository` interface.
3. **Implement Local / Mock Auth Infrastructure**:
   - Implement `LocalAuthRepository` managing local session state and mocking API responses with simulated latency and error cases.
   - Wire `authStateProvider` (`AsyncNotifier<AuthState>`) to expose authenticated, unauthenticated, and first-time/onboarding states.
4. **Build the Onboarding Presentation Layer**:
   - Multi-slide interactive carousel introducing OKOA SEM (Focus Enforcement, Schedule Automation, Movement Tracking).
   - "Get Started" trigger setting `onboarding_completed: true` in `AppPreferences`.
5. **Build the Authentication Presentation Layer**:
   - Sign In and Sign Up forms using `AppTextField`, `AppButton`, and email/password validation rules.
   - Password visibility toggle, error handling banners, and guest / offline mode bypass.
6. **Integrate Router & Guarded Navigation**:
   - Configure `GoRouter` with refresh listener on `authStateProvider`.
   - Protect `/home` and feature routes from unauthenticated access.
   - Ensure seamless transition to main application upon successful login or onboarding.

---

## 7. Audit Sign-off

- **Mobile Readiness**: **Ready to Build UI/UX Layer** (Design system and persistence primitives ready).
- **Backend Readiness**: **Unready** (Requires dedicated backend sprint to scaffold DB, ORM, and JWT Auth).
- **Approved Next Step**: Proceed with Phase 5 Task 2 (Mobile routing, onboarding, and auth UI foundations).
