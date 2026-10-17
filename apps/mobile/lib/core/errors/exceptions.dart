/// Domain and infrastructure exceptions for OKOA SEM.
class DatabaseException implements Exception {
  final String message;
  final dynamic cause;

  const DatabaseException(this.message, [this.cause]);

  @override
  String toString() =>
      'DatabaseException: $message${cause != null ? ' (Cause: $cause)' : ''}';
}

/// Thrown when a query targeting a specific task ID finds no matching record.
class TaskNotFoundException extends DatabaseException {
  const TaskNotFoundException(Object id)
    : super('Task with ID $id was not found');
}
