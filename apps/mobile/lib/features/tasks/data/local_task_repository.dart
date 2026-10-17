import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/exceptions.dart';

/// CRUD repository wrapping the Drift SQLite database for [LocalTasks].
class LocalTaskRepository {
  final AppDatabase database;

  LocalTaskRepository(this.database);

  /// Creates a new local task in SQLite and returns the generated task ID.
  Future<int> createTask({
    required String title,
    bool isActive = false,
    DateTime? createdAt,
  }) async {
    try {
      if (title.trim().isEmpty) {
        throw const DatabaseException('Task title cannot be empty.');
      }
      return await database
          .into(database.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              title: title.trim(),
              isActive: Value(isActive),
              createdAt: createdAt != null
                  ? Value(createdAt)
                  : const Value.absent(),
            ),
          );
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to create task: $title', e);
    }
  }

  /// Retrieves a task by its primary key ID. Throws [TaskNotFoundException] if not found.
  Future<LocalTask> getTaskById(int id) async {
    try {
      final task = await (database.select(
        database.localTasks,
      )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();

      if (task == null) {
        throw TaskNotFoundException(id);
      }
      return task;
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve task with id $id', e);
    }
  }

  /// Retrieves all tasks ordered by creation date descending.
  Future<List<LocalTask>> getAllTasks() async {
    try {
      return await (database.select(
        database.localTasks,
      )..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])).get();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve all tasks', e);
    }
  }

  /// Updates an existing task's title and active state.
  Future<bool> updateTask({
    required int id,
    String? title,
    bool? isActive,
  }) async {
    try {
      // First verify the task exists
      await getTaskById(id);

      if (title != null && title.trim().isEmpty) {
        throw const DatabaseException('Task title cannot be empty.');
      }

      final companion = LocalTasksCompanion(
        title: title != null ? Value(title.trim()) : const Value.absent(),
        isActive: isActive != null ? Value(isActive) : const Value.absent(),
      );

      final rowsAffected = await (database.update(
        database.localTasks,
      )..where((tbl) => tbl.id.equals(id))).write(companion);

      return rowsAffected > 0;
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to update task with id $id', e);
    }
  }

  /// Deletes a task by its primary key ID.
  Future<bool> deleteTask(int id) async {
    try {
      final rowsAffected = await (database.delete(
        database.localTasks,
      )..where((tbl) => tbl.id.equals(id))).go();

      if (rowsAffected == 0) {
        throw TaskNotFoundException(id);
      }
      return true;
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to delete task with id $id', e);
    }
  }
}
