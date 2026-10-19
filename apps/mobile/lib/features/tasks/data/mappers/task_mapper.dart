import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/task_entity.dart';

/// Extension methods for mapping between pure domain [TaskEntity]
/// and Drift SQLite database models ([LocalTask], [LocalTasksCompanion]).
extension TaskEntityMapper on TaskEntity {
  /// Converts a pure domain [TaskEntity] into a Drift [LocalTasksCompanion] for insertion or update.
  LocalTasksCompanion toCompanion() {
    return LocalTasksCompanion.insert(
      id: id,
      title: title.trim(),
      description: Value(description.trim()),
      taskType: Value(taskType.name),
      restrictedApps: Value(jsonEncode(restrictedApps)),
      permittedApps: Value(jsonEncode(permittedApps)),
      isArchived: Value(isArchived),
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

    return TaskEntity(
      id: id,
      title: title,
      description: description,
      taskType: TaskType.fromString(taskType),
      restrictedApps: decodeApps(restrictedApps),
      permittedApps: decodeApps(permittedApps),
      isArchived: isArchived,
      createdAt: createdAt.toUtc(),
      updatedAt: updatedAt.toUtc(),
    );
  }
}
