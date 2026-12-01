import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/validators/task_duration_validator.dart';
import '../../../sync/data/services/sync_coordinator_service.dart';
import '../../../sync/domain/entities/sync_mutation.dart';
import '../../domain/entities/task_entity.dart';
import '../../domain/repositories/task_repository.dart';
import '../mappers/task_mapper.dart';

/// Concrete implementation of [TaskRepository] backed by Drift SQLite database.
class LocalTaskRepositoryImpl implements TaskRepository {
  final AppDatabase database;
  final SyncCoordinatorService? syncCoordinator;

  LocalTaskRepositoryImpl(this.database, [this.syncCoordinator]);

  @override
  Future<void> createTask(TaskEntity task) async {
    try {
      if (task.title.trim().isEmpty) {
        throw const DatabaseException('Task title cannot be empty.');
      }
      // Validate duration for time-based tasks
      if (task.taskType != TaskType.movement || task.enforceWithTime) {
        if (!TaskDurationValidator.isValidDurationMinutes(
          task.durationMinutes,
        )) {
          throw const DatabaseException(TaskDurationValidator.errorMessage);
        }
      }
      await database.into(database.localTasks).insert(task.toCompanion());
      await syncCoordinator?.queueMutation(
        entityId: task.id,
        entityType: SyncEntityType.task,
        action: SyncAction.upsert,
        payload: {
          'title': task.title,
          'description': task.description,
          'taskType': task.taskType.name.toUpperCase(),
          'targetDurationMinutes': task.durationMinutes,
          'targetStepCount': task.targetSteps,
          'allowedPackages': task.permittedApps,
          'isArchived': task.isArchived,
          'templateId': task.templateId,
        },
      );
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

      // Validate duration for time-based tasks
      if (task.taskType != TaskType.movement || task.enforceWithTime) {
        if (!TaskDurationValidator.isValidDurationMinutes(
          task.durationMinutes,
        )) {
          throw const DatabaseException(TaskDurationValidator.errorMessage);
        }
      }

      final rowsAffected = await (database.update(
        database.localTasks,
      )..where((tbl) => tbl.id.equals(task.id))).write(task.toCompanion());

      if (rowsAffected == 0) {
        throw TaskNotFoundException(task.id);
      }

      await syncCoordinator?.queueMutation(
        entityId: task.id,
        entityType: SyncEntityType.task,
        action: SyncAction.upsert,
        payload: {
          'title': task.title,
          'description': task.description,
          'taskType': task.taskType.name.toUpperCase(),
          'targetDurationMinutes': task.durationMinutes,
          'targetStepCount': task.targetSteps,
          'allowedPackages': task.permittedApps,
          'isArchived': task.isArchived,
          'templateId': task.templateId,
        },
      );
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to update task with id ${task.id}', e);
    }
  }

  @override
  Future<void> deleteTask(String id) async {
    try {
      await database.transaction(() async {
        final existingTask = await (database.select(
          database.localTasks,
        )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();

        if (existingTask == null) {
          throw TaskNotFoundException(id);
        }

        // Remove owned templates & occurrences so deleted tasks do not leave orphan plans
        final ownedTemplates = await (database.select(
          database.localScheduleTemplates,
        )..where((tbl) => tbl.taskId.equals(id))).get();

        if (ownedTemplates.isNotEmpty) {
          final ownedIds = ownedTemplates.map((t) => t.id).toList();
          final ownedOccs = await (database.select(
            database.localScheduleOccurrences,
          )..where((tbl) => tbl.templateId.isIn(ownedIds))).get();
          final ownedOccIds = ownedOccs.map((o) => o.id).toList();
          if (ownedOccIds.isNotEmpty) {
            await (database.delete(
              database.localCompletionRecords,
            )..where((tbl) => tbl.occurrenceId.isIn(ownedOccIds))).go();
            await (database.delete(
              database.localScheduleOccurrences,
            )..where((tbl) => tbl.id.isIn(ownedOccIds))).go();
          }
          await (database.delete(
            database.localScheduleTemplates,
          )..where((tbl) => tbl.id.isIn(ownedIds))).go();
        }

        // Also clean up matching pending occurrence created inside a shared daily folder
        final sharedTemplateId = existingTask.templateId;
        final rawStartTime = existingTask.startTime;
        if (sharedTemplateId != null &&
            sharedTemplateId.isNotEmpty &&
            rawStartTime != null &&
            existingTask.durationMinutes != null &&
            existingTask.durationMinutes! > 0) {
          final tmpl = await (database.select(
            database.localScheduleTemplates,
          )..where((tbl) => tbl.id.equals(sharedTemplateId))).getSingleOrNull();
          final startParts = rawStartTime.trim().split(':');
          if (startParts.length == 2) {
            final startHour = int.tryParse(startParts[0]);
            final startMinute = int.tryParse(startParts[1]);
            if (startHour != null && startMinute != null) {
              DateTime baseDate = existingTask.createdAt.toLocal();
              final dateKeyParts = tmpl?.dateKey?.trim().split('-');
              if (dateKeyParts != null && dateKeyParts.length == 3) {
                final y = int.tryParse(dateKeyParts[0]);
                final m = int.tryParse(dateKeyParts[1]);
                final d = int.tryParse(dateKeyParts[2]);
                if (y != null && m != null && d != null) {
                  baseDate = DateTime(y, m, d);
                }
              }
              final actualStartUtc = DateTime(
                baseDate.year,
                baseDate.month,
                baseDate.day,
                startHour,
                startMinute,
              ).toUtc();

              await (database.delete(database.localScheduleOccurrences)..where(
                    (tbl) =>
                        tbl.templateId.equals(sharedTemplateId) &
                        tbl.status.equals('pending') &
                        tbl.actualStartTime.equals(actualStartUtc),
                  ))
                  .go();
            }
          }
        }

        await (database.delete(
          database.localOverrides,
        )..where((tbl) => tbl.taskId.equals(id))).go();

        final rowsAffected = await (database.delete(
          database.localTasks,
        )..where((tbl) => tbl.id.equals(id))).go();

        if (rowsAffected == 0) {
          throw TaskNotFoundException(id);
        }
      });

      await syncCoordinator?.queueMutation(
        entityId: id,
        entityType: SyncEntityType.task,
        action: SyncAction.delete,
        payload: {},
      );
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
