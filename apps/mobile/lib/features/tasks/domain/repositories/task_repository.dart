import '../entities/task_entity.dart';

/// Abstract domain repository interface for Task data management.
///
/// Follows Clean Architecture Dependency Inversion: domain layers define
/// this contract; infrastructure and data layers implement it.
abstract class TaskRepository {
  /// Persists a new [TaskEntity] to the storage engine.
  Future<void> createTask(TaskEntity task);

  /// Retrieves a task by its unique [id].
  ///
  /// Throws [TaskNotFoundException] if no matching task exists.
  Future<TaskEntity> getTaskById(String id);

  /// Retrieves all persisted tasks, typically ordered by creation date.
  Future<List<TaskEntity>> getAllTasks();

  /// Updates an existing [TaskEntity].
  ///
  /// Throws [TaskNotFoundException] if the task does not exist.
  Future<void> updateTask(TaskEntity task);

  /// Removes a task by its unique [id].
  ///
  /// Throws [TaskNotFoundException] if the task does not exist.
  Future<void> deleteTask(String id);

  /// Persists a task and an associated override record atomically within a single transaction.
  ///
  /// If [simulateFailure] is set to true, simulates an exception after the task
  /// is inserted to prove atomic transaction rollback.
  Future<void> createTaskWithOverride(
    TaskEntity task,
    String overrideReason, {
    bool simulateFailure = false,
  });
}
