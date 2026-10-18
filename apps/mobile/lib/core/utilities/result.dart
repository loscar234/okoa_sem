import '../errors/failures.dart';

/// A type-safe monadic container representing either a successful outcome [Success]
/// with data [T], or a failure [FailureResult] holding a domain [Failure].
///
/// Designed to force callers at the domain/presentation boundary to explicitly
/// handle both success and failure cases without relying on unhandled runtime exceptions.
sealed class Result<T> {
  const Result();

  /// Creates a successful result containing [value].
  const factory Result.success(T value) = Success<T>;

  /// Creates a failure result containing [failure].
  const factory Result.failure(Failure failure) = FailureResult<T>;

  /// Returns `true` if this result represents a successful operation.
  bool get isSuccess => this is Success<T>;

  /// Returns `true` if this result represents a failed operation.
  bool get isFailure => this is FailureResult<T>;

  /// Returns the underlying data if successful, or `null` otherwise.
  T? get dataOrNull => switch (this) {
    Success<T>(:final value) => value,
    FailureResult<T>() => null,
  };

  /// Returns the underlying failure if failed, or `null` otherwise.
  Failure? get failureOrNull => switch (this) {
    Success<T>() => null,
    FailureResult<T>(:final failure) => failure,
  };

  /// Dispatches execution to [onSuccess] or [onFailure] based on outcome.
  R when<R>({
    required R Function(T data) onSuccess,
    required R Function(Failure failure) onFailure,
  }) {
    return switch (this) {
      Success<T>(:final value) => onSuccess(value),
      FailureResult<T>(:final failure) => onFailure(failure),
    };
  }

  /// Transforms the successful value [T] into [R], keeping failure intact.
  Result<R> map<R>(R Function(T value) transform) {
    return switch (this) {
      Success<T>(:final value) => Result.success(transform(value)),
      FailureResult<T>(:final failure) => Result.failure(failure),
    };
  }

  /// Unwraps the value if successful, or returns [defaultValue] on failure.
  T getOrElse(T Function(Failure failure) defaultValue) {
    return switch (this) {
      Success<T>(:final value) => value,
      FailureResult<T>(:final failure) => defaultValue(failure),
    };
  }
}

/// Concrete successful outcome containing [value].
final class Success<T> extends Result<T> {
  final T value;

  const Success(this.value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Success<T> && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Result.success($value)';
}

/// Concrete failure outcome containing [failure].
final class FailureResult<T> extends Result<T> {
  final Failure failure;

  const FailureResult(this.failure);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FailureResult<T> && other.failure == failure);

  @override
  int get hashCode => failure.hashCode;

  @override
  String toString() => 'Result.failure($failure)';
}
