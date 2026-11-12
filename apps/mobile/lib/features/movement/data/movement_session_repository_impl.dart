import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/preferences_repository.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/providers/repository_providers.dart';
import '../../sync/data/services/sync_coordinator_service.dart';
import '../../sync/domain/entities/sync_mutation.dart';
import '../../enforcement/domain/services/enforcement_policy_engine.dart';
import '../../schedules/data/mappers/schedule_occurrence_mapper.dart';
import '../../schedules/data/mappers/schedule_template_mapper.dart';
import '../../tasks/data/mappers/completion_record_mapper.dart';
import '../../tasks/data/mappers/task_mapper.dart';
import '../../tasks/data/repositories/local_task_repository_impl.dart';
import '../../tasks/domain/entities/completion_record_entity.dart';
import '../../tasks/domain/entities/task_entity.dart';
import '../domain/entities/movement_checkpoint.dart';
import '../domain/repositories/movement_session_repository.dart';

/// Concrete implementation of [MovementSessionRepository] backed by Drift SQLite
/// and [PreferencesRepository].
class LocalMovementSessionRepositoryImpl implements MovementSessionRepository {
  final AppDatabase database;
  final PreferencesRepository preferences;
  final SyncCoordinatorService? syncCoordinator;

  LocalMovementSessionRepositoryImpl({
    required this.database,
    required this.preferences,
    this.syncCoordinator,
  });

  static String _checkpointKey(String occurrenceId) =>
      'movement_checkpoint_$occurrenceId';

  @override
  Future<void> saveCheckpoint(MovementCheckpoint checkpoint) async {
    final key = _checkpointKey(checkpoint.occurrenceId);
    await preferences.setString(key, checkpoint.toJson());
  }

  @override
  Future<MovementCheckpoint?> getCheckpoint(String occurrenceId) async {
    final key = _checkpointKey(occurrenceId);
    final raw = await preferences.getString(key);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return MovementCheckpoint.fromJson(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearCheckpoint(String occurrenceId) async {
    final key = _checkpointKey(occurrenceId);
    await preferences.remove(key);
  }

  @override
  Future<void> recordCompletion({
    required String occurrenceId,
    required bool isVerifiedBySystem,
    CompletionStatus status = CompletionStatus.completed,
  }) async {
    final timestamp = DateTime.now().toUtc();
    final deterministicRecordId = 'completion_$occurrenceId';

    await database.transaction(() async {
      // 1. Check for existing completion record for this occurrence (idempotency check)
      final existingRecord =
          await (database.select(database.localCompletionRecords)
                ..where((tbl) => tbl.occurrenceId.equals(occurrenceId))
                ..limit(1))
              .getSingleOrNull();

      if (existingRecord == null) {
        await database
            .into(database.localCompletionRecords)
            .insert(
              LocalCompletionRecordsCompanion.insert(
                id: deterministicRecordId,
                occurrenceId: occurrenceId,
                status: status.name,
                isVerifiedBySystem: Value(isVerifiedBySystem),
                recordedAt: timestamp,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      // 2. Update occurrence status and actualEndTime
      final existingOccurrence = await (database.select(
        database.localScheduleOccurrences,
      )..where((tbl) => tbl.id.equals(occurrenceId))).getSingleOrNull();

      if (existingOccurrence != null) {
        await (database.update(
          database.localScheduleOccurrences,
        )..where((tbl) => tbl.id.equals(occurrenceId))).write(
          LocalScheduleOccurrencesCompanion(
            status: Value(status.name),
            actualEndTime: Value(existingOccurrence.actualEndTime ?? timestamp),
          ),
        );

        // Sync linked non-recurring task status so task-level queries also see COMPLETED
        if (status == CompletionStatus.completed) {
          final templateRow =
              await (database.select(database.localScheduleTemplates)..where(
                    (tbl) => tbl.id.equals(existingOccurrence.templateId),
                  ))
                  .getSingleOrNull();
          final isNonRecurring =
              templateRow == null || !templateRow.toDomain().isRecurring;

          if (isNonRecurring) {
            if (templateRow?.taskId != null) {
              await (database.update(
                database.localTasks,
              )..where((tbl) => tbl.id.equals(templateRow!.taskId!))).write(
                LocalTasksCompanion(
                  status: const Value('COMPLETED'),
                  updatedAt: Value(timestamp),
                ),
              );
            }
            if (templateRow != null) {
              final childTasks = await (database.select(
                database.localTasks,
              )..where((tbl) => tbl.templateId.equals(templateRow.id))).get();
              final occStart = existingOccurrence.actualStartTime?.toLocal();
              final occEnd = existingOccurrence.actualEndTime?.toLocal();
              for (final child in childTasks) {
                final childWindow = EnforcementPolicyEngine.resolveTaskWindow(
                  child.toDomain(),
                  fallbackDateKey: templateRow.dateKey,
                );
                if (child.id == templateRow.taskId ||
                    child.id == occurrenceId ||
                    (occStart != null &&
                        occEnd != null &&
                        childWindow != null &&
                        childWindow.start.isBefore(occEnd) &&
                        childWindow.end.isAfter(occStart))) {
                  await (database.update(
                    database.localTasks,
                  )..where((tbl) => tbl.id.equals(child.id))).write(
                    LocalTasksCompanion(
                      status: const Value('COMPLETED'),
                      updatedAt: Value(timestamp),
                    ),
                  );
                }
              }
            }
          }
        }
      } else if (status == CompletionStatus.completed) {
        // Fallback: if movement session used taskId directly, mark task COMPLETED
        await (database.update(
          database.localTasks,
        )..where((tbl) => tbl.id.equals(occurrenceId))).write(
          LocalTasksCompanion(
            status: const Value('COMPLETED'),
            updatedAt: Value(timestamp),
          ),
        );
      }
    });

    await syncCoordinator?.queueMutation(
      entityId: deterministicRecordId,
      entityType: SyncEntityType.completion,
      action: SyncAction.upsert,
      payload: {
        'occurrenceId': occurrenceId,
        'status': status.name.toUpperCase(),
        'isVerifiedBySystem': isVerifiedBySystem,
        'completedAt': timestamp.toIso8601String(),
      },
    );
  }

  /// Validates that [occurrenceId] (either a [LocalScheduleOccurrence] ID or
  /// direct [LocalTask] ID) is not already completed/overridden/historical and
  /// currently lies within an active enforceable DateTime window at [now].
  static Future<bool> isOccurrenceEligibleForMovement(
    AppDatabase database, {
    required String occurrenceId,
    required DateTime now,
  }) async {
    try {
      final existingCompletion =
          await (database.select(database.localCompletionRecords)
                ..where((tbl) => tbl.occurrenceId.equals(occurrenceId))
                ..limit(1))
              .getSingleOrNull();
      if (existingCompletion != null) {
        AppLogger.instance.info(
          'Movement rejected for $occurrenceId: verified completion record exists (${existingCompletion.status}).',
        );
        return false;
      }

      final taskRepo = LocalTaskRepositoryImpl(database);
      final existingOccRow = await (database.select(
        database.localScheduleOccurrences,
      )..where((tbl) => tbl.id.equals(occurrenceId))).getSingleOrNull();

      if (existingOccRow != null) {
        final occ = existingOccRow.toDomain();
        final templateRow = await (database.select(
          database.localScheduleTemplates,
        )..where((tbl) => tbl.id.equals(occ.templateId))).getSingleOrNull();

        TaskEntity? relatedTask;
        if (templateRow?.taskId != null && templateRow!.taskId!.isNotEmpty) {
          try {
            relatedTask = await taskRepo.getTaskById(templateRow.taskId!);
          } catch (_) {}
        }

        if (relatedTask == null) {
          final allTasks = await taskRepo.getAllTasks();
          final candidates = allTasks.where(
            (t) =>
                t.templateId == occ.templateId &&
                t.taskType == TaskType.movement,
          );
          final occStart = occ.actualStartTime?.toLocal();
          final occEnd = occ.actualEndTime?.toLocal();
          for (final candidate in candidates) {
            final window = EnforcementPolicyEngine.resolveTaskWindow(
              candidate,
              fallbackDateKey: templateRow?.dateKey,
            );
            if (window == null || occStart == null || occEnd == null) {
              relatedTask = candidate;
              break;
            }
            if (window.start.isBefore(occEnd) && window.end.isAfter(occStart)) {
              relatedTask = candidate;
              break;
            }
          }
        }

        return EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(
          occ,
          now,
          relatedTask: relatedTask,
        );
      }

      // Direct taskId fallback
      try {
        final task = await taskRepo.getTaskById(occurrenceId);
        return EnforcementPolicyEngine.isTaskCurrentlyEnforceable(task, now);
      } catch (_) {
        AppLogger.instance.info(
          'Movement rejected for $occurrenceId: occurrence/task not found.',
        );
        return false;
      }
    } catch (e, st) {
      AppLogger.instance.warning(
        'Movement eligibility check failed safely for $occurrenceId: $e',
        e,
        st,
      );
      return false;
    }
  }

  @override
  Future<CompletionRecordEntity?> getCompletionRecord(
    String occurrenceId,
  ) async {
    final record =
        await (database.select(database.localCompletionRecords)
              ..where((tbl) => tbl.occurrenceId.equals(occurrenceId))
              ..orderBy([
                (tbl) => OrderingTerm(
                  expression: tbl.recordedAt,
                  mode: OrderingMode.desc,
                ),
              ])
              ..limit(1))
            .getSingleOrNull();

    return record?.toDomain();
  }
}

/// Riverpod provider exposing [MovementSessionRepository].
final movementSessionRepositoryProvider = Provider<MovementSessionRepository>((
  ref,
) {
  final database = ref.watch(appDatabaseProvider);
  final preferences = ref.watch(preferencesRepositoryProvider);
  return LocalMovementSessionRepositoryImpl(
    database: database,
    preferences: preferences,
  );
});
