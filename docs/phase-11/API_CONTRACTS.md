# OKOA SEM — Phase 11: Backend API Contracts & Synchronization Protocol Specification

**Document Version:** 1.0.0  
**Effective Date:** October 20, 2026  
**Status:** Approved Architectural Standard  
**Target Parties:** Backend API Engineering (`apps/api/`) & Mobile Client Engineering (`apps/mobile/`)

---

## 1. Overview & Transport Protocol

This document defines the formal RESTful API contracts, request/response DTO schemas, authentication guards, error envelopes, and batch synchronization protocol for the OKOA SEM platform.

### 1.1 Transport Protocol & Base URLs
- **Protocol:** `HTTPS` (strictly required in staging/production; plain `HTTP` permitted only for local developer loops and Android emulator loopbacks).
- **Default Base URLs:**
  - Local Host: `http://localhost:3000`
  - Android Emulator: `http://10.0.2.2:3000`
  - Production: `https://api.okoasem.com`
- **Encoding & Media Type:** `application/json; charset=utf-8`

### 1.2 Standard Headers
- **Request Headers**:
  - `Content-Type: application/json`
  - `Accept: application/json`
  - `Authorization: Bearer <accessToken>` (required on all protected endpoints)
  - `Idempotency-Key: <uuid>` (recommended on non-idempotent retryable writes)
- **Response Headers**:
  - `Content-Type: application/json; charset=utf-8`
  - `X-Request-Id: <uuid>` (tracing identifier)

---

## 2. Standard Error Envelope & Status Codes

All non-2xx responses from the API adhere to this standard envelope:

```json
{
  "statusCode": 400,
  "message": "Validation failed",
  "error": "Bad Request",
  "details": [
    "password must be at least 8 characters long",
    "email must be a valid email address"
  ],
  "timestamp": "2026-10-20T02:30:00.000Z",
  "path": "/auth/register"
}
```

### Standard Status Codes
- `200 OK`: Request succeeded; response payload returned.
- `201 Created`: Resource successfully created.
- `204 No Content`: Action succeeded; empty response payload.
- `400 Bad Request`: Validation failure or malformed payload.
- `401 Unauthorized`: Missing, expired, or invalid Bearer JWT.
- `403 Forbidden`: Authenticated user lacks permission.
- `404 Not Found`: Requested resource does not exist (or belongs to another tenant).
- `409 Conflict`: Resource conflict (e.g. duplicate email, version conflict).
- `429 Too Many Requests`: Rate limit exceeded.
- `500 Internal Server Error`: Unhandled server exception.

---

## 3. Authentication & User Management Endpoints (`/auth`)

### 3.1 Register User
- **Route:** `POST /auth/register`
- **Auth:** None (Public)
- **Description:** Registers a new user account and returns credentials.

#### Request Body:
```json
{
  "email": "student@university.edu",
  "password": "SecurePassword123!",
  "displayName": "Alex Morgan"
}
```

| Field | Type | Rules | Description |
| :--- | :--- | :--- | :--- |
| `email` | `string` | Required, email format, max 255 chars | Primary unique email identifier |
| `password` | `string` | Required, 8–64 chars, $\ge 1$ letter, $\ge 1$ digit | Plaintext password (hashed with bcrypt $\ge 12$) |
| `displayName` | `string` | Required, 2–100 chars, trimmed | Display name of the user |

#### Response: `201 Created`
```json
{
  "accessToken": "eyJhbGciOi...",
  "refreshToken": "7c9e6679-7425-40de-944b-e07fc1f90ae7",
  "tokenType": "Bearer",
  "expiresIn": 900,
  "user": {
    "id": "e4b3734a-1b15-4bf6-b519-c0c1b48b9401",
    "email": "student@university.edu",
    "displayName": "Alex Morgan",
    "createdAt": "2026-10-20T02:30:00.000Z"
  }
}
```

---

### 3.2 Login User
- **Route:** `POST /auth/login`
- **Auth:** None (Public)
- **Description:** Authenticates user credentials and issues session tokens.

#### Request Body:
```json
{
  "email": "student@university.edu",
  "password": "SecurePassword123!"
}
```

#### Response: `200 OK`
Payload matches 3.1 Response (`accessToken`, `refreshToken`, `tokenType`, `expiresIn`, `user`).

---

### 3.3 Silent Token Refresh
- **Route:** `POST /auth/refresh`
- **Auth:** None (Public / Token-Authenticated)
- **Description:** Consumes a valid refresh token and issues a new access token and rotated refresh token.

#### Request Body:
```json
{
  "refreshToken": "7c9e6679-7425-40de-944b-e07fc1f90ae7"
}
```

#### Response: `200 OK`
```json
{
  "accessToken": "eyJhbGciOi...",
  "refreshToken": "8d0f7780-8536-41ef-a55c-f18gd2g01bf8",
  "tokenType": "Bearer",
  "expiresIn": 900
}
```

---

### 3.4 Logout User
- **Route:** `POST /auth/logout`
- **Auth:** Bearer JWT (`JwtAuthGuard`)
- **Description:** Revokes the user's active refresh token session.

#### Request Body (Optional):
```json
{
  "refreshToken": "8d0f7780-8536-41ef-a55c-f18gd2g01bf8"
}
```

#### Response: `200 OK`
```json
{
  "success": true,
  "message": "Logged out successfully"
}
```

---

### 3.5 Get Current User Profile
- **Route:** `GET /auth/me`
- **Auth:** Bearer JWT (`JwtAuthGuard`)
- **Description:** Returns the authenticated user's profile.

#### Response: `200 OK`
```json
{
  "id": "e4b3734a-1b15-4bf6-b519-c0c1b48b9401",
  "email": "student@university.edu",
  "displayName": "Alex Morgan",
  "createdAt": "2026-10-20T02:30:00.000Z",
  "updatedAt": "2026-10-20T02:30:00.000Z"
}
```

---

## 4. Tasks Endpoints (`/tasks`)

### 4.1 List User Tasks
- **Route:** `GET /tasks`
- **Auth:** Bearer JWT
- **Query Parameters**:
  - `taskType` (optional): `time` | `application` | `movement`
  - `isArchived` (optional): `true` | `false` (default: `false`)
  - `page` (optional): integer (default: 1)
  - `limit` (optional): integer (default: 50, max: 100)

#### Response: `200 OK`
```json
{
  "data": [
    {
      "id": "task_app_1",
      "userId": "e4b3734a-1b15-4bf6-b519-c0c1b48b9401",
      "title": "Distraction-Free Study",
      "description": "Deep work session",
      "taskType": "application",
      "restrictedApps": ["com.instagram.android", "com.tiktok.android"],
      "permittedApps": [],
      "movementConfig": null,
      "isArchived": false,
      "version": 1,
      "createdAt": "2026-10-19T10:00:00.000Z",
      "updatedAt": "2026-10-19T10:00:00.000Z"
    }
  ],
  "meta": {
    "total": 1,
    "page": 1,
    "limit": 50,
    "totalPages": 1
  }
}
```

---

### 4.2 Create Task
- **Route:** `POST /tasks`
- **Auth:** Bearer JWT
- **Description:** Creates a new task definition.

#### Request Body:
```json
{
  "id": "task_app_1",
  "title": "Distraction-Free Study",
  "description": "Deep work session",
  "taskType": "application",
  "restrictedApps": ["com.instagram.android", "com.tiktok.android"],
  "permittedApps": [],
  "movementConfig": null
}
```

| Field | Type | Rules | Description |
| :--- | :--- | :--- | :--- |
| `id` | `string` | Optional, UUID or client ID | Client-generated ID for offline-first reconciliation |
| `title` | `string` | Required, 1–255 chars, trimmed | Task title |
| `description` | `string` | Optional, default `""` | Task notes |
| `taskType` | `string` | Required, enum: `time`, `application`, `movement` | Operational mode |
| `restrictedApps` | `string[]` | Optional, default `[]` | Android package names to block (system whitelist enforced) |
| `permittedApps` | `string[]` | Optional, default `[]` | Android package names permitted during block |
| `movementConfig` | `object` | Optional, validated if `movement` | Step tracking config |

##### Movement Config Schema (`movementConfig`):
```json
{
  "targetStepDelta": 500,
  "timeLimitMinutes": 30,
  "requireContinuousTracking": true,
  "rebootReconciliationPolicy": "preserve_progress"
}
```

#### Response: `201 Created`
Returns the created task entity with `version: 1`.

---

### 4.3 Get Task by ID
- **Route:** `GET /tasks/:id`
- **Auth:** Bearer JWT
- **Response:** `200 OK` (or `404 Not Found` if non-existent or owned by another user).

---

### 4.4 Update Task
- **Route:** `PATCH /tasks/:id`
- **Auth:** Bearer JWT
- **Description:** Updates task properties and increments `version`.
- **Response:** `200 OK` with updated entity.

---

### 4.5 Delete Task
- **Route:** `DELETE /tasks/:id`
- **Auth:** Bearer JWT
- **Description:** Soft-deletes task (`deletedAt = now()`) and archives associated schedules.
- **Response:** `204 No Content`.

---

## 5. Schedule Templates & Occurrences Endpoints (`/schedules`)

### 5.1 List Schedule Templates
- **Route:** `GET /schedules/templates`
- **Auth:** Bearer JWT
- **Response: `200 OK`**
```json
{
  "data": [
    {
      "id": "tpl_1",
      "userId": "e4b3734a-1b15-4bf6-b519-c0c1b48b9401",
      "taskId": "task_app_1",
      "startTime": "10:00",
      "endTime": "11:00",
      "recurrenceRules": [2, 4],
      "timezonePolicy": "Africa/Nairobi",
      "version": 1,
      "createdAt": "2026-10-19T10:00:00.000Z",
      "updatedAt": "2026-10-19T10:00:00.000Z"
    }
  ]
}
```

---

### 5.2 Create Schedule Template
- **Route:** `POST /schedules/templates`
- **Auth:** Bearer JWT

#### Request Body:
```json
{
  "id": "tpl_1",
  "taskId": "task_app_1",
  "startTime": "10:00",
  "endTime": "11:00",
  "recurrenceRules": [2, 4],
  "timezonePolicy": "Africa/Nairobi"
}
```

| Field | Type | Rules | Description |
| :--- | :--- | :--- | :--- |
| `taskId` | `string` | Required, must reference active task owned by user | Associated task ID |
| `startTime` | `string` | Required, format `HH:mm` (24h) | Occurrence start time |
| `endTime` | `string` | Required, format `HH:mm`, must be after `startTime` | Occurrence end time |
| `recurrenceRules` | `number[]` | Required, integers 1–7 (Monday=1, Sunday=7) | Days of week |
| `timezonePolicy` | `string` | Required, valid IANA timezone identifier | User local timezone |

#### Response: `201 Created`

---

### 5.3 List Schedule Occurrences
- **Route:** `GET /schedules/occurrences`
- **Auth:** Bearer JWT
- **Query Parameters**:
  - `startDate` (ISO8601): start of query window
  - `endDate` (ISO8601): end of query window
  - `status` (optional): `pending` | `active` | `completed` | `missed` | `cancelled`

#### Response: `200 OK`
```json
{
  "data": [
    {
      "id": "occ_1",
      "userId": "e4b3734a-1b15-4bf6-b519-c0c1b48b9401",
      "templateId": "tpl_1",
      "scheduledDate": "2026-10-20T10:00:00.000Z",
      "actualStartTime": "2026-10-20T10:00:05.000Z",
      "actualEndTime": "2026-10-20T11:00:00.000Z",
      "status": "completed",
      "version": 2,
      "createdAt": "2026-10-20T00:00:00.000Z",
      "updatedAt": "2026-10-20T11:00:00.000Z"
    }
  ]
}
```

---

### 5.4 Complete Schedule Occurrence
- **Route:** `POST /schedules/occurrences/:id/complete`
- **Auth:** Bearer JWT
- **Description:** Atomically transitions occurrence to `completed` and creates a `CompletionRecord`.

#### Request Body:
```json
{
  "status": "completed",
  "isVerifiedBySystem": true,
  "recordedAt": "2026-10-20T11:00:00.000Z"
}
```

#### Response: `200 OK`
```json
{
  "occurrence": {
    "id": "occ_1",
    "status": "completed",
    "actualEndTime": "2026-10-20T11:00:00.000Z",
    "version": 2
  },
  "completionRecord": {
    "id": "comp_1",
    "occurrenceId": "occ_1",
    "status": "completed",
    "isVerifiedBySystem": true,
    "recordedAt": "2026-10-20T11:00:00.000Z"
  }
}
```

---

## 6. Overrides & Emergency Access Endpoints (`/overrides`)

### 6.1 Create Override / Emergency Session
- **Route:** `POST /overrides`
- **Auth:** Bearer JWT
- **Description:** Records an academic override (max 2/day, max 30 min) or break-glass emergency session.

#### Request Body:
```json
{
  "id": "override_1729410000000",
  "localDayKey": "2026-10-20",
  "reason": "Calculus lab research",
  "isEmergency": false,
  "durationMinutes": 30,
  "occurrenceId": "occ_1",
  "taskId": "task_app_1"
}
```

#### Response: `201 Created`
```json
{
  "id": "override_1729410000000",
  "userId": "e4b3734a-1b15-4bf6-b519-c0c1b48b9401",
  "occurrenceId": "occ_1",
  "taskId": "task_app_1",
  "createdAt": "2026-10-20T10:00:00.000Z",
  "expiresAt": "2026-10-20T10:30:00.000Z",
  "localDayKey": "2026-10-20",
  "status": "active",
  "isEmergency": false,
  "reason": "Calculus lab research"
}
```

#### Error Responses:
- `400 Bad Request`: "Daily override allowance exhausted (max 2 per day)." (for ordinary overrides).
- `400 Bad Request`: "An active override session is already in progress."

---

### 6.2 Get Active Override
- **Route:** `GET /overrides/active`
- **Auth:** Bearer JWT
- **Description:** Returns currently active unexpired override, or `200 OK` with `null`.

---

### 6.3 Cancel Active Override
- **Route:** `PATCH /overrides/:id/cancel`
- **Auth:** Bearer JWT
- **Description:** Ends an active override early. In accordance with the Consumed on Acceptance Rule, cancelling does NOT restore daily allowance quota.

---

## 7. Bidirectional Synchronization Protocol (`POST /sync`)

The core offline-first cloud sync protocol. Exchanged atomically over a single request.

- **Route:** `POST /sync`
- **Auth:** Bearer JWT (`JwtAuthGuard`)
- **Idempotency:** Driven by client-provided entity UUIDs and transaction batching.

### 7.1 Batch Sync Request Schema
```json
{
  "clientSyncTimestamp": "2026-10-20T08:00:00.000Z",
  "clientTransactionId": "a1b2c3d4-e5f6-7a8b-9c0d-1e2f3a4b5c6d",
  "mutations": {
    "tasks": [
      {
        "action": "upsert",
        "clientTimestamp": "2026-10-20T09:30:00.000Z",
        "data": {
          "id": "task_app_1",
          "title": "Distraction-Free Study",
          "description": "Updated notes",
          "taskType": "application",
          "restrictedApps": ["com.instagram.android"],
          "permittedApps": [],
          "movementConfig": null,
          "isArchived": false,
          "version": 2
        }
      }
    ],
    "templates": [
      {
        "action": "upsert",
        "clientTimestamp": "2026-10-20T09:30:00.000Z",
        "data": {
          "id": "tpl_1",
          "taskId": "task_app_1",
          "startTime": "10:00",
          "endTime": "11:00",
          "recurrenceRules": [2, 4],
          "timezonePolicy": "Africa/Nairobi",
          "version": 1
        }
      }
    ],
    "occurrences": [
      {
        "action": "upsert",
        "clientTimestamp": "2026-10-20T10:00:00.000Z",
        "data": {
          "id": "occ_1",
          "templateId": "tpl_1",
          "scheduledDate": "2026-10-20T10:00:00.000Z",
          "actualStartTime": "2026-10-20T10:00:05.000Z",
          "actualEndTime": "2026-10-20T11:00:00.000Z",
          "status": "completed",
          "version": 2
        }
      }
    ],
    "completions": [
      {
        "action": "upsert",
        "clientTimestamp": "2026-10-20T11:00:00.000Z",
        "data": {
          "id": "comp_1",
          "occurrenceId": "occ_1",
          "status": "completed",
          "isVerifiedBySystem": true,
          "recordedAt": "2026-10-20T11:00:00.000Z"
        }
      }
    ],
    "overrides": [
      {
        "action": "upsert",
        "clientTimestamp": "2026-10-20T10:05:00.000Z",
        "data": {
          "id": "override_1729410000000",
          "occurrenceId": "occ_1",
          "taskId": "task_app_1",
          "createdAt": "2026-10-20T10:05:00.000Z",
          "expiresAt": "2026-10-20T10:35:00.000Z",
          "localDayKey": "2026-10-20",
          "status": "expired",
          "isEmergency": false,
          "reason": "Calculus lab research"
        }
      }
    ]
  }
}
```

---

### 7.2 Batch Sync Response Schema
```json
{
  "serverSyncTimestamp": "2026-10-20T11:05:00.000Z",
  "applied": {
    "tasks": ["task_app_1"],
    "templates": ["tpl_1"],
    "occurrences": ["occ_1"],
    "completions": ["comp_1"],
    "overrides": ["override_1729410000000"]
  },
  "conflicts": [],
  "deltas": {
    "tasks": {
      "upserted": [],
      "deleted": []
    },
    "templates": {
      "upserted": [],
      "deleted": []
    },
    "occurrences": {
      "upserted": []
    },
    "completions": {
      "upserted": []
    },
    "overrides": {
      "upserted": []
    }
  }
}
```

### 7.3 Conflict Handling Rules
1. **Server-Wins on Greater Server Version**: If server entity `version > client.version`, the client mutation is rejected, recorded in `conflicts[]`, and the authoritative server version is sent in `deltas`.
2. **Last-Write-Wins on Same Version**: If versions match, the mutation with the later UTC timestamp wins.
3. **Deletions Propagate via Tombstones**: Soft-deleted entities retain an updated `deletedAt` timestamp so deltas notify other client instances to delete the record locally.
4. **Transaction Atomicity**: All mutations in a single `POST /sync` request execute inside a single PostgreSQL database transaction. If an unexpected runtime fault occurs, the transaction rolls back cleanly with `500 Internal Server Error`, ensuring zero partial state corruption.

---

## 8. Health & Diagnostics Endpoints (`/health`)

### 8.1 Liveness Probe
- **Route:** `GET /health/live`
- **Auth:** None (Public)
- **Response:** `200 OK`
```json
{
  "status": "ok"
}
```

---

### 8.2 Readiness Probe
- **Route:** `GET /health/ready`
- **Auth:** None (Public)
- **Description:** Tests database connection pool responsiveness (`SELECT 1`).
- **Response:** `200 OK`
```json
{
  "status": "ready",
  "database": "connected"
}
```
*(Returns `503 Service Unavailable` if database connection fails).*

---

### 8.3 System Health Metrics
- **Route:** `GET /health`
- **Auth:** None (Public)
- **Response:** `200 OK`
```json
{
  "status": "ok",
  "info": {
    "database": {
      "status": "up"
    }
  },
  "details": {
    "database": {
      "status": "up"
    }
  }
}
```
