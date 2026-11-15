/// Base class for all domain-level failures in OKOA SEM.
///
/// Failures represent modeled failure states handled by business logic and UI,
/// containing a user-facing [message] and an optional internal [error] or cause
/// for diagnostics.
sealed class Failure implements Exception {
  final String message;
  final dynamic error;

  const Failure(this.message, [this.error]);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Failure &&
          other.runtimeType == runtimeType &&
          other.message == message &&
          other.error == error);

  @override
  int get hashCode => Object.hash(runtimeType, message, error);

  @override
  String toString() =>
      '$runtimeType(message: "$message"${error != null ? ', error: $error' : ''})';
}

/// Represents invalid business rules, malformed inputs, or validation errors.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message, [super.error]);
}

/// Represents local SQLite or database persistence failures.
final class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message, [super.error]);
}

/// Represents failures communicating with platform-specific native Kotlin/Android channels.
final class PlatformFailure extends Failure {
  const PlatformFailure(super.message, [super.error]);
}

/// Represents missing or denied system permissions (e.g. Accessibility, Notification, Usage Stats).
final class PermissionFailure extends Failure {
  const PermissionFailure(super.message, [super.error]);
}

/// Represents authentication or authorization failures (e.g., token expired, unauthorized 401).
final class AuthFailure extends Failure {
  const AuthFailure(super.message, [super.error]);
}

/// Represents network connectivity, timeouts, or remote server unreachable failures.
final class NetworkFailure extends Failure {
  const NetworkFailure(super.message, [super.error]);
}

/// Indicates that another foreground or background synchronization owns the
/// durable SQLite lease. The caller should skip this cycle rather than retry
/// immediately; queued mutations remain untouched.
final class SyncBusyFailure extends Failure {
  const SyncBusyFailure(super.message, [super.error]);
}

/// Represents unanticipated or unhandled exceptions safely caught at boundary layers.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure([
    super.message = 'An unexpected error occurred. Please try again.',
    super.error,
  ]);
}
