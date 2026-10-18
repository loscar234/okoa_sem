# OKOA SEM Error Handling, Logging, and Recovery Conventions
**Phase 3 Task 8 Architecture Specification**

---

## 1. Architectural Philosophy: Exceptions vs. Failures

OKOA SEM strictly adheres to Clean Architecture boundary isolation between lower-level platform/infrastructure exceptions and domain/presentation failure handling:

```
+-------------------------------------------------------------------------------+
|                             Presentation Layer                                |
|  - Reads AsyncValue / Result                                                  |
|  - Displays user-friendly Failure.message in SnackBars, Alerts, or Retry UI  |
+-------------------------------------------------------------------------------+
                                      ^
                                      | Domain Failures (Result<T>)
+-------------------------------------------------------------------------------+
|                                Domain Layer                                   |
|  - Sealed Failure hierarchy                                                   |
|  - Pure business logic & validations                                          |
|  - Never throws raw database or platform exceptions                           |
+-------------------------------------------------------------------------------+
                                      ^
                                      | Catches Exceptions & maps to Failures
+-------------------------------------------------------------------------------+
|                         Data / Infrastructure Layer                           |
|  - Drift SQLite, MethodChannel, SharedPreferences, File I/O                   |
|  - Catches SQLiteException, PlatformException, FileSystemException            |
|  - Logs sanitized errors via AppLogger                                        |
+-------------------------------------------------------------------------------+
```

### Key Rules
1. **Exceptions are Thrown in Data/Infrastructure Layers**:
   - Infrastructure components (Drift SQLite, Android Kotlin `MethodChannel`, file systems) throw native or Dart exceptions (e.g. `SqliteException`, `PlatformException`).
   - Repositories and data service wrappers catch these exceptions immediately at the boundary.
2. **Failures are Returned Across the Domain Boundary**:
   - Domain operations return `Result<T>` containing typed `Failure` subclasses instead of allowing unhandled exceptions to crash the UI thread or coroutine loop.

---

## 2. The 5 Core Failure Categories

All application failures inherit from the Dart 3 sealed class `Failure`:

| Failure Class | Intended Boundary & Cause | Example Context |
| :--- | :--- | :--- |
| **`ValidationFailure`** | User input or schedule entity violated domain business invariants | Title is blank, invalid cron rule, start time is after end time |
| **`DatabaseFailure`** | SQLite table read/write, disk full, lock contention, or query mismatch | Missing record in Drift DB, corrupted disk cache |
| **`PlatformFailure`** | Failed `MethodChannel` interaction with Android Kotlin services | Kotlin service timeout, IPC channel failure |
| **`PermissionFailure`** | Missing or denied Android OS capabilities/permissions | Accessibility service disabled, usage stats access denied |
| **`UnexpectedFailure`** | Fallback for unexpected, unhandled exceptions at application boundaries | Unanticipated null dereference, unhandled system signal |

---

## 3. Secure Logging Standards (`AppLogger`)

Logging in OKOA SEM must strictly preserve user privacy and data security. The `AppLogger` utility enforces automated scrubbing and redactions:

### Prohibited in Application Logs:
1. **Personally Identifiable Information (PII)**: User names, email addresses, phone numbers.
2. **Credentials & Secrets**: Passwords, encryption keys, authorization tokens.
3. **Authorization Headers**: Bearer tokens, JWT tokens, session IDs (`Bearer [REDACTED]`).
4. **Precise Geolocation**: Exact latitude and longitude coordinates (`[REDACTED_COORDS]`).

### Stack Trace Formatting
To avoid unreadable console flooding and memory pressure, stack traces logged via `AppLogger.instance.error` are automatically truncated to the top 5 relevant execution frames.

```dart
// Usage Example:
try {
  await repository.saveTask(task);
} catch (e, st) {
  AppLogger.instance.error('Failed to persist task record', e, st);
  return Result.failure(DatabaseFailure('Unable to save task locally', e));
}
```

---

## 4. UI Consumption & Recovery Foundation

The presentation layer consumes `Failure` objects through Riverpod state controllers and `Result.when(...)` pattern matching:

### Recovery Strategies by Failure Type:
- **`PlatformFailure` / `PermissionFailure`**:
  - *Presentation*: Trigger a modal banner or bottom sheet with an explicit action button directing the user to Android System Settings:
    - *Example*: "OKOA SEM requires Accessibility Permission to monitor restricted apps during active study schedules. [Open Settings]"
- **`DatabaseFailure`**:
  - *Presentation*: Display an in-line warning banner with a **Retry** button allowing the user to re-attempt the database operation without reloading the entire screen.
- **`ValidationFailure`**:
  - *Presentation*: Highlight specific input form fields with validation error text beneath the text input.
- **`UnexpectedFailure`**:
  - *Presentation*: Display a non-intrusive `SnackBar` informing the user that an unexpected error occurred and that diagnostic telemetry has been captured.
