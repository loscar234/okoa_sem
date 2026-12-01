import 'package:drift/drift.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';

/// Predictable, reusable test fixtures for OKOA SEM tasks.
class TaskFixtures {
  static final DateTime staticUtcDate = DateTime.utc(2026, 10, 18, 12, 0, 0);

  /// Standard valid task entity for baseline testing.
  static TaskEntity standardTask({
    String id = 'task-fixture-1',
    String title = 'Complete OKOA SEM Phase 3',
    String description = 'Implement robust SQLite migrations and fixtures',
    TaskType taskType = TaskType.time,
    bool isArchived = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? durationMinutes,
    int? targetSteps,
    bool enforceWithTime = false,
  }) {
    final now = createdAt ?? staticUtcDate;
    // For TIME and APPLICATION tasks, default to 30 minutes if not specified
    final effectiveDuration =
        durationMinutes ??
        ((taskType == TaskType.time || taskType == TaskType.application)
            ? 30
            : null);

    return TaskEntity(
      id: id,
      title: title,
      description: description,
      taskType: taskType,
      isArchived: isArchived,
      durationMinutes: effectiveDuration,
      targetSteps: targetSteps,
      enforceWithTime: enforceWithTime,
      createdAt: now,
      updatedAt: updatedAt ?? now,
    );
  }

  /// Secondary valid task entity for multi-item list and ordering tests.
  static TaskEntity secondaryTask({
    String id = 'task-fixture-2',
    String title = 'Review Accessibility Permissions',
    String description = 'Validate Android Kotlin service integration',
    TaskType taskType = TaskType.application,
    bool isArchived = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? durationMinutes,
    int? targetSteps,
    bool enforceWithTime = false,
  }) {
    final date = createdAt ?? staticUtcDate.add(const Duration(hours: 1));
    // For TIME and APPLICATION tasks, default to 30 minutes if not specified
    final effectiveDuration =
        durationMinutes ??
        ((taskType == TaskType.time || taskType == TaskType.application)
            ? 30
            : null);

    return TaskEntity(
      id: id,
      title: title,
      description: description,
      taskType: taskType,
      isArchived: isArchived,
      durationMinutes: effectiveDuration,
      targetSteps: targetSteps,
      enforceWithTime: enforceWithTime,
      createdAt: date,
      updatedAt: updatedAt ?? date,
    );
  }

  /// Drift [LocalTasksCompanion] fixture for direct database testing.
  static LocalTasksCompanion standardCompanion({
    String id = 'task-fixture-1',
    String title = 'Complete OKOA SEM Phase 3',
    String description = 'Implement robust SQLite migrations and fixtures',
    String taskType = 'time',
    bool isArchived = false,
    bool synced = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final now = createdAt ?? staticUtcDate;
    return LocalTasksCompanion.insert(
      id: id,
      title: title,
      description: Value(description),
      taskType: Value(taskType),
      isArchived: Value(isArchived),
      synced: Value(synced),
      createdAt: now,
      updatedAt: updatedAt ?? now,
    );
  }
}
