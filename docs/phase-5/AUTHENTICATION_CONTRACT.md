# OKOA SEM — Phase 5: Authentication API Contract Specification

**Document Version:** 1.0.0  
**Effective Date:** October 18, 2026  
**Status:** Approved Architecture Contract  
**Target Parties:** Mobile Client Engineering (`apps/mobile/`) & Backend API Engineering (`apps/api/`)  

---

## 1. Overview & Architectural Intent

This contract establishes the formal API specification for user authentication, session lifecycle management, and profile retrieval for the OKOA SEM project.

Because the NestJS backend API is developed concurrently, this document serves as the single source of truth for:
- Request and response payload schemas.
- HTTP status codes and error representations.
- Token refresh sequence mechanics.
- Client-side offline-first operational boundaries.

---

## 2. Transport & Common Headers

### 2.1 Transport Layer Security (TLS)
- **Protocol**: `HTTPS` strictly required in staging and production. Plain `HTTP` is prohibited except for local testing against `localhost` / `127.0.0.1`.
- **Payload Format**: `application/json` for all request bodies and response bodies.
- **Character Encoding**: UTF-8.

### 2.2 Standard Request Headers
```http
Content-Type: application/json
Accept: application/json
```

For authenticated endpoints:
```http
Authorization: Bearer <accessToken>
```

### 2.3 Standard Error Response Envelope
All non-2xx responses from the API conform to the standard error envelope:
```json
{
  "statusCode": 400,
  "message": "Validation failed",
  "error": "Bad Request",
  "details": [
    "password must be at least 8 characters long",
    "email must be a valid email address"
  ],
  "timestamp": "2026-10-18T19:30:00.000Z",
  "path": "/auth/register"
}
```

---

## 3. Endpoints & Payload Specifications

### 3.1 Register User: `POST /auth/register`
Creates a new student user account and immediately issues authentication credentials.

- **URL**: `/auth/register`
- **Method**: `POST`
- **Authentication**: None (Public)

#### Request Payload:
```json
{
  "email": "student@university.edu",
  "password": "SecurePassword123!",
  "displayName": "Alex Morgan"
}
```

| Field | Type | Validation Rules | Description |
| :--- | :--- | :--- | :--- |
| `email` | `string` | Required, valid email format, max 255 chars, trimmed, lowercased | Primary account identifier |
| `password` | `string` | Required, min 8 chars, max 64 chars, at least 1 letter and 1 number | Plaintext password (hashed by backend) |
| `displayName` | `string` | Required, min 2 chars, max 100 chars, trimmed | Student display name |

#### Successful Response: `201 Created`
```json
{
  "accessToken": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "refreshToken": "7c9e6679-7425-40de-944b-e07fc1f90ae7",
  "tokenType": "Bearer",
  "expiresIn": 900,
  "user": {
    "id": "e4b2d1c0-9a8b-4c7e-b6d5-8f3a1e2b4c5d",
    "email": "student@university.edu",
    "displayName": "Alex Morgan",
    "createdAt": "2026-10-18T19:30:00.000Z"
  }
}
```

#### Error Responses:
- `400 Bad Request`: Validation failure (weak password, invalid email format, empty fields).
- `409 Conflict`: Account already exists.
  ```json
  {
    "statusCode": 409,
    "message": "An account with this email address already exists",
    "error": "Conflict",
    "timestamp": "2026-10-18T19:30:00.000Z",
    "path": "/auth/register"
  }
  ```

---

### 3.2 Login: `POST /auth/login`
Authenticates a user with email and password, returning access and refresh tokens.

- **URL**: `/auth/login`
- **Method**: `POST`
- **Authentication**: None (Public)

#### Request Payload:
```json
{
  "email": "student@university.edu",
  "password": "SecurePassword123!"
}
```

| Field | Type | Validation Rules | Description |
| :--- | :--- | :--- | :--- |
| `email` | `string` | Required, valid email format, trimmed, lowercased | Registered user email |
| `password` | `string` | Required | User password |

#### Successful Response: `200 OK`
```json
{
  "accessToken": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "refreshToken": "7c9e6679-7425-40de-944b-e07fc1f90ae7",
  "tokenType": "Bearer",
  "expiresIn": 900,
  "user": {
    "id": "e4b2d1c0-9a8b-4c7e-b6d5-8f3a1e2b4c5d",
    "email": "student@university.edu",
    "displayName": "Alex Morgan",
    "createdAt": "2026-10-18T19:30:00.000Z"
  }
}
```

#### Error Responses:
- `400 Bad Request`: Malformed JSON or missing fields.
- `401 Unauthorized` (**Anti-Enumeration Rule Applied**):
  ```json
  {
    "statusCode": 401,
    "message": "Invalid email or password",
    "error": "Unauthorized",
    "timestamp": "2026-10-18T19:30:00.000Z",
    "path": "/auth/login"
  }
  ```
  > [!IMPORTANT]
  > **Anti-Enumeration Requirement**: The backend MUST return the exact same generic error message (`"Invalid email or password"`) whether the email does not exist in the database or the password is incorrect. Timing variations must be mitigated with constant-time dummy hashing.

---

### 3.3 Refresh Token: `POST /auth/refresh`
Rotates an expired access token using an active refresh token.

- **URL**: `/auth/refresh`
- **Method**: `POST`
- **Authentication**: None (Refresh Token presented in body or HttpOnly cookie)

#### Request Payload:
```json
{
  "refreshToken": "7c9e6679-7425-40de-944b-e07fc1f90ae7"
}
```

| Field | Type | Validation Rules | Description |
| :--- | :--- | :--- | :--- |
| `refreshToken` | `string` | Required, valid UUID or opaque token | Active refresh token |

#### Successful Response: `200 OK`
```json
{
  "accessToken": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.new...",
  "refreshToken": "9d1f8872-3211-4a1b-855c-f18eb2a01de8",
  "tokenType": "Bearer",
  "expiresIn": 900
}
```
*(A new rotated refresh token is returned; the previous refresh token is immediately invalidated).*

#### Error Responses:
- `401 Unauthorized`: Expired, revoked, or invalid refresh token.
  ```json
  {
    "statusCode": 401,
    "message": "Refresh token is invalid or expired",
    "error": "Unauthorized",
    "timestamp": "2026-10-18T19:30:00.000Z",
    "path": "/auth/refresh"
  }
  ```
  *(Mobile client triggers session termination and redirects user to Sign In).*

---

### 3.4 Logout: `POST /auth/logout`
Revokes the current session and invalidates the associated refresh token.

- **URL**: `/auth/logout`
- **Method**: `POST`
- **Authentication**: `Bearer <accessToken>` required

#### Request Payload:
```json
{
  "refreshToken": "7c9e6679-7425-40de-944b-e07fc1f90ae7"
}
```
*(Optionally accepts `refreshToken` in body to invalidate a specific device session).*

#### Successful Response: `204 No Content`
Empty body.

#### Error Responses:
- `401 Unauthorized`: Missing or malformed Bearer token.
  *(Client locally purges cached tokens regardless of 401 response).*

---

### 3.5 Get Authenticated Profile: `GET /users/me`
Retrieves the profile of the currently authenticated student user.

- **URL**: `/users/me`
- **Method**: `GET`
- **Authentication**: `Bearer <accessToken>` required

#### Headers:
```http
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

#### Successful Response: `200 OK`
```json
{
  "id": "e4b2d1c0-9a8b-4c7e-b6d5-8f3a1e2b4c5d",
  "email": "student@university.edu",
  "displayName": "Alex Morgan",
  "createdAt": "2026-10-18T19:30:00.000Z",
  "updatedAt": "2026-10-18T19:30:00.000Z"
}
```

#### Error Responses:
- `401 Unauthorized`: Missing, expired, or invalid Bearer token.

---

## 4. Mobile Client Silent Refresh Flow

The mobile HTTP client (e.g., `Dio` interceptor) implements automatic silent token refreshing to avoid interrupting active user sessions:

```mermaid
sequenceDiagram
    autonumber
    participant App as Mobile App
    participant Interceptor as Auth Interceptor
    participant Storage as Secure Storage
    participant API as Backend API

    App->>Interceptor: Execute GET /users/me
    Interceptor->>API: GET /users/me (Header: Bearer expired_token)
    API-->>Interceptor: 401 Unauthorized (Token Expired)
    
    rect rgb(30, 30, 40)
        Note over Interceptor,Storage: Silent Refresh Attempt
        Interceptor->>Storage: Read refreshToken
        Storage-->>Interceptor: returns refreshToken
        Interceptor->>API: POST /auth/refresh { refreshToken }
    end

    alt Refresh Succeeded (200 OK)
        API-->>Interceptor: 200 OK { newAccessToken, newRefreshToken }
        Interceptor->>Storage: Store new tokens
        Note over Interceptor: Retry original failed request
        Interceptor->>API: GET /users/me (Header: Bearer newAccessToken)
        API-->>App: 200 OK { user profile }
    else Refresh Failed (401 Unauthorized / Token Revoked)
        API-->>Interceptor: 401 Unauthorized
        Interceptor->>Storage: Delete all stored tokens
        Interceptor->>App: Notify AuthState.unauthenticated
        Note over App: Redirect user to /login
    end
```

---

## 5. Security & Validation Rules

1. **Anti-Enumeration Rule**:
   - The `/auth/login` endpoint returns `"Invalid email or password"` for all credential failures.
   - Response times must remain balanced (backend should execute a dummy password hash if the user account is not found) to prevent timing-based user existence attacks.

2. **Password Standards**:
   - Minimum length: 8 characters; Maximum length: 64 characters.
   - Must contain at least one letter and at least one numeric character.
   - Backend hashing: Argon2id (`m=65536, t=3, p=4`) or bcrypt (`cost factor 12`).

3. **Token Lifecycles**:
   - **Access Token (`accessToken`)**: Short-lived JWT. Valid for **15 minutes** (`900` seconds).
   - **Refresh Token (`refreshToken`)**: Long-lived cryptographic random token (UUIDv4 or 64-byte hex). Valid for **30 days**. Revoked upon logout or replacement.

4. **Secure Mobile Persistence**:
   - Tokens MUST NEVER be stored in plain text or in general unencrypted shared preferences.
   - Mobile client uses hardware-backed keystore/keychain storage (`flutter_secure_storage`).

---

## 6. Offline-First Boundary & Degraded Network Handling

OKOA SEM is strictly **offline-first**. Mobile operations operate under the following architectural boundary:

```
+---------------------------------------------------------------------------------+
|                               OKOA SEM MOBILE APP                               |
|                                                                                 |
|  +---------------------------------------------------------------------------+  |
|  | OFFLINE CORE SUBSYSTEMS (100% Autonomous — Never Blocked by Auth/Network) |  |
|  |   - Local Task Creation, Editing & Completion (Drift SQLite)              |  |
|  |   - Schedule Templates & Recurring Occurrence Generation                  |  |
|  |   - Device Enforcement Subsystem (AccessibilityService / Zero-Lockdown)   |  |
|  |   - Motion / Step Counting (Sensors)                                      |  |
|  |   - Local Appearance & Custom Accent Theming (AppPreferences)             |  |
|  +---------------------------------------------------------------------------+  |
|                                        ^                                        |
|                                        | Gated by Network Availability          |
|                                        v                                        |
|  +---------------------------------------------------------------------------+  |
|  | CLOUD SUBSYSTEMS (Gated by Network & Authentication)                      |  |
|  |   - Cloud Task Synchronization                                            |  |
|  |   - Multi-Device Profile Sync                                             |  |
|  |   - Remote Study Group & Leaderboard Telemetry                            |  |
|  +---------------------------------------------------------------------------+  |
+---------------------------------------------------------------------------------+
```

### Boundary Guarantees:
1. **Network Failure Independence**:
   - Network errors (`SocketException`, `TimeoutException`, HTTP 500) MUST NOT crash the application or prevent the student from studying.
   - The mobile client treats network connectivity as an intermittent enhancement, not a prerequisite.
2. **Expired Session Resilience**:
   - An expired or invalidated session switches the sync engine to pause/offline mode.
   - The user retains uninterrupted access to their local schedule and active focus timers.
3. **Guest / Offline Mode**:
   - The application allows users to enter and utilize OKOA SEM as an offline student without requiring mandatory remote cloud registration.
