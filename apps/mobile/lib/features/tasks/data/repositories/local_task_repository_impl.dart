import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/exceptions.dart';
import '../../domain/entities/task_entity.dart';
import '../../domain/repositories/task_repository.dart';
import '../mappers/task_mapper.dart';

/// Concrete implementation of [TaskRepository] backed by Drift SQLite database.
class LocalTaskRepositoryImpl implements TaskRepository {
  final AppDatabase database;

  LocalTaskRepositoryImpl(this.database);

  @override
  Future<void> createTask(TaskEntity task) async {
    try {
      if (task.title.trim().isEmpty) {
        throw const DatabaseException('Task title cannot be empty.');
      }
      await database.into(database.localTasks).insert(task.toCompanion());
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to create task: ${task.title}', e);
    }
  }

  JoinedSelectStatement<HasResultSet, dynamic> _joinedTaskQuery() {
    return database.select(database.localTasks).join([
      leftOuterJoin(
        database.localScheduleTemplates,
        database.localScheduleTemplates.id.equalsExp(
          database.localTasks.templateId,
        ),
      ),
      leftOuterJoin(
        database.localDailySchedules,
        database.localDailySchedules.id.equalsExp(
          database.localTasks.dailyScheduleId,
        ),
      ),
    ]);
  }

  TaskEntity _mapJoinedTaskRow(TypedResult row) {
    final task = row.readTable(database.localTasks).toDomain();
    final template = row.readTableOrNull(database.localScheduleTemplates);
    final daily = row.readTableOrNull(database.localDailySchedules);
    final resolvedDateKey =
        (template?.dateKey != null && template!.dateKey!.trim().isNotEmpty)
        ? template.dateKey
        : ((daily?.dateKey != null && daily!.dateKey.trim().isNotEmpty)
              ? daily.dateKey
              : null);
    return resolvedDateKey != null
        ? task.copyWith(dateKey: resolvedDateKey)
        : task;
  }

  @override
  Future<TaskEntity> getTaskById(String id) async {
    try {
      final row =
          await (_joinedTaskQuery()..where(database.localTasks.id.equals(id)))
              .getSingleOrNull();

      if (row == null) {
        throw TaskNotFoundException(id);
      }
      return _mapJoinedTaskRow(row);
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve task with id $id', e);
    }
  }

  @override
  Future<List<TaskEntity>> getAllTasks() async {
    try {
      final rows =
          await (_joinedTaskQuery()
                ..orderBy([OrderingTerm.desc(database.localTasks.createdAt)]))
              .get();
      return rows.map(_mapJoinedTaskRow).toList();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve all tasks', e);
    }
  }

  @override
  Future<void> updateTask(TaskEntity task) async {
    try {
      if (task.title.trim().isEmpty) {
        throw const DatabaseException('Task title cannot be empty.');
      }

      final rowsAffected = await (database.update(
        database.localTasks,
      )..where((tbl) => tbl.id.equals(task.id))).write(task.toCompanion());

      if (rowsAffected == 0) {
        throw TaskNotFoundException(task.id);
      }
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to update task with id ${task.id}', e);
    }
  }

  @override
  Future<void> deleteTask(String id) async {
    try {
      final rowsAffected = await (database.delete(
        database.localTasks,
      )..where((tbl) => tbl.id.equals(id))).go();

      if (rowsAffected == 0) {
        throw TaskNotFoundException(id);
      }
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to delete task with id $id', e);
    }
  }

  @override
  Future<void> createTaskWithOverride(
    TaskEntity task,
    String overrideReason, {
    bool simulateFailure = false,
  }) async {
    try {
      if (task.title.trim().isEmpty) {
        throw const DatabaseException('Task title cannot be empty.');
      }
      if (overrideReason.trim().isEmpty) {
        throw const DatabaseException('Override reason cannot be empty.');
      }

      await database.transaction(() async {
        // Step 1: Insert task
        await database.into(database.localTasks).insert(task.toCompanion());

        // Step 2: Simulate failure if requested to test atomic rollback
        if (simulateFailure) {
          throw const DatabaseException(
            'Simulated transaction failure: rolling back task and override insertion.',
          );
        }

        // Step 3: Insert override referencing task
        await database
            .into(database.localOverrides)
            .insert(
              LocalOverridesCompanion.insert(
                id: 'override_${task.id}',
                taskId: task.id,
                reason: overrideReason.trim(),
                createdAt: DateTime.now().toUtc(),
              ),
            );
      });
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Transaction failed for task ${task.id} with override',
        e,
      );
    }
  }
}
