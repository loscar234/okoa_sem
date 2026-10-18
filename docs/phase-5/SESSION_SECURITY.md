# Session Security & Credential Management Specification

## Overview

The OKOA SEM mobile client implements a zero-trust, local-first session security architecture. This document details the cryptographic storage, token lifecycle management, silent refresh strategy, and strict logging redaction policies governing user authentication sessions.

---

## 1. Cryptographic Storage Foundation

All sensitive user credentials, access tokens, and refresh tokens are encrypted at rest using platform-native hardware keystores via `flutter_secure_storage`:

- **Android**: Data is encrypted using AES encryption wrapped by the Android KeyStore provider (RSA/ECB/PKCS1Padding or AES/GCM depending on API level).
- **iOS / macOS**: Stored securely within the system Keychain with `kSecAttrAccessibleAfterFirstUnlock`.
- **Linux**: Stored in Secret Service API (libsecret).
- **Windows**: Stored using Windows Credential Manager / DPAPI.

### Storage Keys

| Key | Identifier Constant | Purpose |
| :--- | :--- | :--- |
| `accessTokenKey` | `'okoa_access_token'` | Ephemeral JWT token used for authorized API requests (short-lived, 15m) |
| `refreshTokenKey` | `'okoa_refresh_token'` | Cryptographic refresh token used for renewing expired access tokens (7d) |
| `userProfileKey` | `'okoa_user_profile'` | Serialized JSON representation of the currently authenticated `UserEntity` for offline session recovery |

---

## 2. Token Lifecycle & Silent Refresh (`AuthInterceptor`)

The `AuthInterceptor` (`apps/mobile/lib/core/platform/auth_interceptor.dart`) is implemented as a Dio `QueuedInterceptor`. This queue-based design serializes concurrent requests, preventing token refresh stampedes when multiple API calls trigger simultaneous `401 Unauthorized` responses.

```
       +-----------------------+
       |   Outgoing Request    |
       +-----------+-----------+
                   |
                   v
       +-----------------------+
       | Read 'accessTokenKey' |
       | from Secure Storage   |
       +-----------+-----------+
                   |
         [Token Available?]
          /              \
        Yes               No
        /                  \
+----------------+    +----------------+
| Set Header:    |    | Forward        |
| Authorization: |    | Request        |
| Bearer <token> |    | (Unauthenticated)
+-------+--------+    +-------+--------+
        \                    /
         \                  /
          v                v
      +------------------------+
      |      Send to API       |
      +-----------+------------+
                  |
            [Response Code]
             /          \
          2xx/Other     401 Unauthorized
            /             \
      +--------+     +-------------------------------+
      | Return |     | Has request been retried?     |
      | Result |     +---------------+---------------+
      +--------+                     |
                            [isRetry == true?]
                             /              \
                           Yes               No
                           /                  \
            +--------------------+    +-------------------------------+
            | Terminate Loop &   |    | Acquire Refresh Lock          |
            | Forward Error      |    | Read 'refreshTokenKey'        |
            +--------------------+    +---------------+---------------+
                                                      |
                                          [Refresh Token Present?]
                                           /                    \
                                         Yes                     No
                                         /                        \
                        +----------------------+         +--------------------+
                        | POST /auth/refresh   |         | Clear Secure Store |
                        | via isolated Dio     |         | Notify Auth State  |
                        +----------+-----------+         +--------------------+
                                   |
                          [Refresh Success?]
                           /               \
                         Yes                No
                         /                   \
        +-----------------------+    +-----------------------+
        | Save new Access &     |    | Clear Secure Store    |
        | Refresh Tokens        |    | Notify Auth State     |
        +-----------+-----------+    +-----------------------+
                    |
        +-----------------------+
        | Retry original req    |
        | with isRetry = true   |
        +-----------------------+
```

### Key Technical Mechanisms

1. **Isolated HTTP Client for Refresh (`refreshDio`)**:
   Token renewal uses an independent `Dio` instance that does **not** register `AuthInterceptor`. This guarantees that if the refresh endpoint itself returns a `401 Unauthorized`, it cannot recursively trigger another refresh attempt.

2. **Recursive Loop Prevention**:
   Every retried request is flagged using Dio `RequestOptions.extra['isRetry'] = true`. If a retried request still fails with a 401, the interceptor terminates immediately, rejecting the request and preventing infinite retry loops.

3. **Session Invalidation on Revocation**:
   If the refresh call fails with a 401 or 403 (indicating an expired, revoked, or invalid refresh token), `AuthInterceptor` immediately purges all keys from `FlutterSecureStorage` and emits an event to notify the session controller.

---

## 3. Strict Logging & Credential Redaction Policy

To prevent credential leakage in application telemetry, log aggregates, or crash dumps:

1. **Plaintext Passwords**:
   - Plaintext passwords exist **only** as ephemeral string arguments inside memory during user input and immediate dispatch to `POST /auth/login` or `POST /auth/register`.
   - Passwords are **never** persisted to disk, cached, or written to SQLite, shared preferences, or secure storage.

2. **Log Sanitization**:
   - `AppLogger` is strictly forbidden from printing authorization headers, bearer tokens, passwords, or raw refresh tokens.
   - Any HTTP loggers configured in debug modes must redact the `Authorization` header (`Authorization: Bearer [REDACTED]`).

3. **Memory Hygiene**:
   - Text editing controllers holding user passwords are explicitly cleared or disposed when navigating away from authentication screens.

---

## 4. Offline Session Resilience

To support offline-first operation in field environments:

1. When the client launches or receives user requests without internet connectivity (`SocketException`), the `AuthController` reads the cached profile from `userProfileKey`.
2. The user remains authenticated locally (`AsyncData(UserEntity)`), allowing navigation guards to permit full access to offline features (Phase 3 telemetry, local databases, device status).
3. Network synchronization resumes seamlessly once connectivity is re-established.
