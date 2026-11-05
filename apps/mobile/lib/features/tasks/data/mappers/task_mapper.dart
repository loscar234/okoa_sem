import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../movement/domain/entities/movement_task_configuration.dart';
import '../../domain/entities/task_entity.dart';

/// Extension methods for mapping between pure domain [TaskEntity]
/// and Drift SQLite database models ([LocalTask], [LocalTasksCompanion]).
extension TaskEntityMapper on TaskEntity {
  /// Converts a pure domain [TaskEntity] into a Drift [LocalTasksCompanion] for insertion or update.
  LocalTasksCompanion toCompanion() {
    return LocalTasksCompanion.insert(
      id: id,
      templateId: Value(templateId),
      title: title.trim(),
      description: Value(description.trim()),
      taskType: Value(taskType.name),
      restrictedApps: Value(jsonEncode(restrictedApps)),
      permittedApps: Value(jsonEncode(permittedApps)),
      movementConfig: Value(movementConfig?.toJson()),
      startTime: Value(startTime),
      durationMinutes: Value(durationMinutes),
      targetSteps: Value(targetSteps),
      enforceWithTime: Value(enforceWithTime),
      isArchived: Value(isArchived),
      overrideCount: Value(overrideCount),
      status: Value(status),
      createdAt: createdAt.toUtc(),
      updatedAt: updatedAt.toUtc(),
    );
  }
}

extension LocalTaskMapper on LocalTask {
  /// Converts a Drift SQLite database row [LocalTask] into a pure domain [TaskEntity].
  TaskEntity toDomain() {
    List<String> decodeApps(String raw) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
      return const [];
    }

    MovementTaskConfiguration? decodeMovementConfig(String? raw) {
      if (raw == null || raw.trim().isEmpty) return null;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return MovementTaskConfiguration.fromMap(decoded);
        }
      } catch (_) {}
      return null;
    }

    return TaskEntity(
      id: id,
      templateId: templateId,
      title: title,
      description: description,
      taskType: TaskType.fromString(taskType),
      restrictedApps: decodeApps(restrictedApps),
      permittedApps: decodeApps(permittedApps),
      movementConfig: decodeMovementConfig(movementConfig),
      startTime: startTime,
      durationMinutes: durationMinutes,
      targetSteps: targetSteps,
      enforceWithTime: enforceWithTime,
      isArchived: isArchived,
      overrideCount: overrideCount,
      status: status,
      createdAt: createdAt.toUtc(),
      updatedAt: updatedAt.toUtc(),
    );
  }
}
