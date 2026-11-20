import 'package:uuid/uuid.dart';
import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../enforcement/domain/services/enforcement_policy_engine.dart';
import '../../../sync/data/services/sync_coordinator_service.dart';
import '../../../sync/domain/entities/sync_mutation.dart';
import '../../../tasks/data/mappers/task_mapper.dart';
import '../../domain/entities/schedule_occurrence_entity.dart';
import '../../domain/entities/schedule_template_entity.dart';
import '../../domain/repositories/schedule_repository.dart';
import '../mappers/schedule_occurrence_mapper.dart';
import '../mappers/schedule_template_mapper.dart';

/// Concrete implementation of [ScheduleRepository] backed by Drift SQLite database.
class LocalScheduleRepositoryImpl implements ScheduleRepository {
  final AppDatabase database;
  final SyncCoordinatorService? syncCoordinator;

  LocalScheduleRepositoryImpl(this.database, [this.syncCoordinator]);

  @override
  Future<void> createOneTimeSchedule(
    ScheduleTemplateEntity template,
    ScheduleOccurrenceEntity occurrence, {
    bool simulateFailure = false,
  }) async {
    try {
      await database.transaction(() async {
        // Step 1: Insert template
        await database
            .into(database.localScheduleTemplates)
            .insert(template.toCompanion());

        // Step 2: Simulate failure if requested to test atomic rollback
        if (simulateFailure) {
          throw const DatabaseException(
            'Simulated transaction failure: rolling back template and occurrence insertion.',
          );
        }

        // Step 3: Insert occurrence referencing template
        await database
            .into(database.localScheduleOccurrences)
            .insert(occurrence.toCompanion());
      });

      await syncCoordinator?.queueMutation(
        entityId: template.id,
        entityType: SyncEntityType.scheduleTemplate,
        action: SyncAction.upsert,
        payload: {
          'name': template.name,
          'dateKey': template.dateKey,
          'startTime': template.startTime,
          'endTime': template.endTime,
          'daysOfWeek': template.recurrenceRules,
          'recurrenceType': 'daily',
          'isActive': true,
        },
      );

      final dateStr = occurrence.scheduledDate.toIso8601String().substring(
        0,
        10,
      );
      await syncCoordinator?.queueMutation(
        entityId: occurrence.id,
        entityType: SyncEntityType.scheduleOccurrence,
        action: SyncAction.upsert,
        payload: {
          'templateId': template.id,
          'scheduledDate': dateStr,
          'status': occurrence.status.toUpperCase(),
          'actualStartTime': occurrence.actualStartTime
              ?.toUtc()
              .toIso8601String(),
          'actualEndTime': occurrence.actualEndTime?.toUtc().toIso8601String(),
        },
      );
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Transaction failed creating one-time schedule for task ${template.taskId}',
        e,
      );
    }
  }

  @override
  Future<void> createRecurringSchedule(
    ScheduleTemplateEntity template, {
    bool simulateFailure = false,
  }) async {
    try {
      if (simulateFailure) {
        throw const DatabaseException(
          'Simulated database failure creating recurring schedule.',
        );
      }
      await database
          .into(database.localScheduleTemplates)
          .insert(template.toCompanion());

      await syncCoordinator?.queueMutation(
        entityId: template.id,
        entityType: SyncEntityType.scheduleTemplate,
        action: SyncAction.upsert,
        payload: {
          'name': template.name,
          'dateKey': template.dateKey,
          'startTime': template.startTime,
          'endTime': template.endTime,
          'daysOfWeek': template.recurrenceRules,
          'recurrenceType': 'daily',
          'isActive': true,
        },
      );
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to create recurring schedule for task ${template.taskId}',
        e,
      );
    }
  }

  @override
  Future<void> batchInsertOccurrences(
    List<ScheduleOccurrenceEntity> occurrences,
  ) async {
    if (occurrences.isEmpty) return;
    try {
      final companions = occurrences.map((o) => o.toCompanion()).toList();
      await database.batch((batch) {
        batch.insertAll(
          database.localScheduleOccurrences,
          companions,
          mode: InsertMode.insertOrIgnore,
        );
      });

      // Queue durable idempotent mutations after the local batch succeeds.
      // This keeps generated occurrences available offline and lets retries
      // converge on the same server rows by occurrence id.
      for (final occurrence in occurrences) {
        await syncCoordinator?.queueMutation(
          entityId: occurrence.id,
          entityType: SyncEntityType.scheduleOccurrence,
          action: SyncAction.upsert,
          payload: {
            'templateId': occurrence.templateId,
            'scheduledDate': occurrence.scheduledDate
                .toUtc()
                .toIso8601String()
                .substring(0, 10),
            'status': occurrence.status.toUpperCase(),
            'actualStartTime': occurrence.actualStartTime
                ?.toUtc()
                .toIso8601String(),
            'actualEndTime': occurrence.actualEndTime
                ?.toUtc()
                .toIso8601String(),
          },
        );
      }
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to batch insert occurrences', e);
    }
  }

  @override
  Future<List<ScheduleTemplateEntity>> getAllTemplates() async {
    try {
      final rows = await database.select(database.localScheduleTemplates).get();
      return rows.map((r) => r.toDomain()).toList();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve all templates', e);
    }
  }

  String _formatScheduleTitle(int scheduleNum, DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthName = months[date.month - 1];
    return 'Schedule #$scheduleNum - $monthName ${date.day}, ${date.year}';
  }

  @override
  Future<int> getAllTimeScheduleCount() async {
    try {
      // Keep this fallback order identical to the legacy behavior, but let
      // SQLite count rows without materializing every schedule in Dart.
      final dailyCountExp = database.localDailySchedules.id.count();
      final dailyCountRow = await (database.selectOnly(
        database.localDailySchedules,
      )..addColumns([dailyCountExp])).getSingle();
      final dailyCount = dailyCountRow.read(dailyCountExp) ?? 0;
      if (dailyCount > 0) {
        return dailyCount;
      }

      final datedTemplateCountExp = database.localScheduleTemplates.id.count();
      final datedTemplateCountRow =
          await (database.selectOnly(database.localScheduleTemplates)
                ..addColumns([datedTemplateCountExp])
                ..where(database.localScheduleTemplates.dateKey.isNotNull()))
              .getSingle();
      final datedTemplateCount =
          datedTemplateCountRow.read(datedTemplateCountExp) ?? 0;
      if (datedTemplateCount > 0) {
        return datedTemplateCount;
      }

      final templateCountExp = database.localScheduleTemplates.id.count();
      final templateCountRow = await (database.selectOnly(
        database.localScheduleTemplates,
      )..addColumns([templateCountExp])).getSingle();
      final templateCount = templateCountRow.read(templateCountExp) ?? 0;
      return templateCount;
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve all-time schedule count', e);
    }
  }

  @override
  Future<ScheduleTemplateEntity> getOrCreateDailyScheduleTemplate(
    DateTime date,
  ) async {
    try {
      final y = date.year.toString().padLeft(4, '0');
      final m = date.month.toString().padLeft(2, '0');
      final d = date.day.toString().padLeft(2, '0');
      final dateKey = '$y-$m-$d';

      // 1. Check if a daily schedule template already exists for this dateKey
      final existingTemplates = await (database.select(
        database.localScheduleTemplates,
      )..where((tbl) => tbl.dateKey.equals(dateKey))).get();

      if (existingTemplates.isNotEmpty) {
        // Return existing daily template (prioritize empty taskId or systematic title)
        final preferred = existingTemplates.firstWhere(
          (t) => t.taskId == null || t.taskId!.isEmpty,
          orElse: () => existingTemplates.first,
        );
        return preferred.toDomain();
      }

      // 2. Also check if localDailySchedules has an entry for this dateKey
      final existingDaily = await (database.select(
        database.localDailySchedules,
      )..where((tbl) => tbl.dateKey.equals(dateKey))).getSingleOrNull();

      final count = await getAllTimeScheduleCount();
      final scheduleNum = existingDaily != null
          ? existingDaily.scheduleNum
          : (count + 1);
      final title = existingDaily != null
          ? existingDaily.title
          : _formatScheduleTitle(scheduleNum, date);

      final templateId = existingDaily != null
          ? existingDaily.id
          : const Uuid().v4();
      final nowUtc = DateTime.now().toUtc();

      if (existingDaily == null) {
        try {
          await database
              .into(database.localDailySchedules)
              .insert(
                LocalDailySchedulesCompanion.insert(
                  id: templateId,
                  scheduleNum: scheduleNum,
                  title: title,
                  dateKey: dateKey,
                  createdAt: nowUtc,
                  updatedAt: nowUtc,
                ),
              );
        } catch (_) {}
      }

      final newTemplate = ScheduleTemplateEntity(
        id: templateId,
        name: title,
        dateKey: dateKey,
        taskId: '',
        startTime: '07:00',
        endTime: '22:00',
        recurrenceRules: const [],
        timezonePolicy: date.timeZoneName.isNotEmpty
            ? date.timeZoneName
            : 'UTC',
      );

      await database
          .into(database.localScheduleTemplates)
          .insert(newTemplate.toCompanion());
      return newTemplate;
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to get or create daily schedule template for $date',
        e,
      );
    }
  }

  @override
  Future<ScheduleTemplateEntity> getTemplateById(String id) async {
    try {
      final row = await (database.select(
        database.localScheduleTemplates,
      )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
      if (row == null) {
        throw DatabaseException('Schedule template with id $id not found.');
      }
      return row.toDomain();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve template $id', e);
    }
  }

  @override
  Future<List<ScheduleTemplateEntity>> getTemplatesForTask(
    String taskId,
  ) async {
    try {
      final rows = await (database.select(
        database.localScheduleTemplates,
      )..where((tbl) => tbl.taskId.equals(taskId))).get();
      return rows.map((r) => r.toDomain()).toList();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to retrieve templates for task $taskId',
        e,
      );
    }
  }

  @override
  Future<List<ScheduleOccurrenceEntity>> getOccurrencesForDate(
    DateTime date,
  ) async {
    try {
      final targetDate = DateTime.utc(date.year, date.month, date.day);
      final query =
          database.select(database.localScheduleOccurrences).join([
              innerJoin(
                database.localScheduleTemplates,
                database.localScheduleTemplates.id.equalsExp(
                  database.localScheduleOccurrences.templateId,
                ),
              ),
              leftOuterJoin(
                database.localTasks,
                database.localTasks.id.equalsExp(
                  database.localScheduleTemplates.taskId,
                ),
              ),
            ])
            ..where(
              database.localScheduleOccurrences.scheduledDate.equals(
                    targetDate,
                  ) &
                  database.localScheduleOccurrences.status.isNotValue(
                    'cancelled',
                  ) &
                  (database.localTasks.isArchived.isNull() |
                      database.localTasks.isArchived.equals(false)),
            )
            ..orderBy([
              OrderingTerm(
                expression: database.localScheduleOccurrences.actualStartTime,
                mode: OrderingMode.asc,
              ),
            ]);

      final rows = await query.get();
      return rows
          .map((r) => r.readTable(database.localScheduleOccurrences).toDomain())
          .toList();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to retrieve occurrences for date $date',
        e,
      );
    }
  }

  @override
  Future<List<ScheduleOccurrenceEntity>> getValidDailyPlan(
    DateTime date,
  ) async {
    return getOccurrencesForDate(date);
  }

  @override
  Future<ScheduleOccurrenceEntity> getOccurrenceById(String id) async {
    try {
      final row = await (database.select(
        database.localScheduleOccurrences,
      )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
      if (row == null) {
        throw DatabaseException('Schedule occurrence with id $id not found.');
      }
      return row.toDomain();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to retrieve occurrence $id', e);
    }
  }

  @override
  Future<List<ScheduleOccurrenceEntity>> getOccurrencesForDateRange(
    DateTime start,
    DateTime end,
  ) async {
    try {
      final startDate = DateTime.utc(start.year, start.month, start.day);
      final endDate = DateTime.utc(end.year, end.month, end.day, 23, 59, 59);
      final rows =
          await (database.select(database.localScheduleOccurrences)
                ..where(
                  (tbl) =>
                      tbl.scheduledDate.isBiggerOrEqualValue(startDate) &
                      tbl.scheduledDate.isSmallerOrEqualValue(endDate) &
                      tbl.status.isNotValue('cancelled'),
                )
                ..orderBy([
                  (tbl) => OrderingTerm(
                    expression: tbl.scheduledDate,
                    mode: OrderingMode.asc,
                  ),
                  (tbl) => OrderingTerm(
                    expression: tbl.actualStartTime,
                    mode: OrderingMode.asc,
                  ),
                ]))
              .get();
      return rows.map((r) => r.toDomain()).toList();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to retrieve occurrences for date range',
        e,
      );
    }
  }

  @override
  Future<List<ScheduleOccurrenceEntity>> getOverlappingOccurrences(
    DateTime start,
    DateTime end,
  ) async {
    try {
      final startUtc = start.toUtc();
      final endUtc = end.toUtc();
      final rows =
          await (database.select(database.localScheduleOccurrences)..where(
                (tbl) =>
                    tbl.actualStartTime.isNotNull() &
                    tbl.actualEndTime.isNotNull() &
                    tbl.actualStartTime.isSmallerThanValue(endUtc) &
                    tbl.actualEndTime.isBiggerThanValue(startUtc) &
                    tbl.status.isNotValue('cancelled'),
              ))
              .get();
      return rows.map((r) => r.toDomain()).toList();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to get overlapping occurrences', e);
    }
  }

  @override
  Future<void> deletePendingFutureOccurrences(
    String templateId,
    DateTime fromDate,
  ) async {
    try {
      final fromDateUtc = DateTime.utc(
        fromDate.year,
        fromDate.month,
        fromDate.day,
      );
      await (database.delete(database.localScheduleOccurrences)..where(
            (tbl) =>
                tbl.templateId.equals(templateId) &
                tbl.scheduledDate.isBiggerOrEqualValue(fromDateUtc) &
                tbl.status.equals('pending'),
          ))
          .go();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to delete pending future occurrences for template $templateId',
        e,
      );
    }
  }

  @override
  Future<void> deletePendingFutureOccurrencesForTask(
    String taskId,
    DateTime fromDate,
  ) async {
    try {
      final templates = await getTemplatesForTask(taskId);
      for (final template in templates) {
        await deletePendingFutureOccurrences(template.id, fromDate);
      }
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to delete pending occurrences for task $taskId',
        e,
      );
    }
  }

  @override
  Future<void> updateRecurringSchedule(
    ScheduleTemplateEntity updatedTemplate,
  ) async {
    try {
      await database
          .update(database.localScheduleTemplates)
          .replace(updatedTemplate.toCompanion());
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to update recurring schedule template ${updatedTemplate.id}',
        e,
      );
    }
  }

  @override
  Future<void> updateOccurrence(ScheduleOccurrenceEntity occurrence) async {
    try {
      await database
          .update(database.localScheduleOccurrences)
          .replace(occurrence.toCompanion());
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to update schedule occurrence ${occurrence.id}',
        e,
      );
    }
  }

  @override
  Future<void> updateOccurrenceStatus(
    String occurrenceId,
    String status,
  ) async {
    try {
      await (database.update(database.localScheduleOccurrences)
            ..where((tbl) => tbl.id.equals(occurrenceId)))
          .write(LocalScheduleOccurrencesCompanion(status: Value(status)));
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to update status for occurrence $occurrenceId',
        e,
      );
    }
  }

  @override
  Future<List<ScheduleOccurrenceEntity>> getActiveOccurrencesAt(
    DateTime timestamp,
  ) async {
    try {
      final tsUtc = timestamp.toUtc();

      final query =
          database.select(database.localScheduleOccurrences).join([
              innerJoin(
                database.localScheduleTemplates,
                database.localScheduleTemplates.id.equalsExp(
                  database.localScheduleOccurrences.templateId,
                ),
              ),
              leftOuterJoin(
                database.localTasks,
                database.localTasks.id.equalsExp(
                  database.localScheduleTemplates.taskId,
                ),
              ),
            ])
            ..where(
              database.localScheduleOccurrences.actualStartTime.isNotNull() &
                  database.localScheduleOccurrences.actualEndTime.isNotNull() &
                  database.localScheduleOccurrences.actualStartTime
                      .isSmallerOrEqualValue(tsUtc) &
                  database.localScheduleOccurrences.actualEndTime
                      .isBiggerThanValue(tsUtc),
            )
            ..orderBy([
              OrderingTerm(
                expression: database.localScheduleOccurrences.actualStartTime,
                mode: OrderingMode.asc,
              ),
            ]);

      final rows = await query.get();
      final active = <ScheduleOccurrenceEntity>[];

      for (final row in rows) {
        final occ = row.readTable(database.localScheduleOccurrences).toDomain();
        final taskRow = row.readTableOrNull(database.localTasks);
        final linkedTask = taskRow?.toDomain();

        if (EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(
          occ,
          timestamp,
          relatedTask: linkedTask,
        )) {
          active.add(occ);
        }
      }

      return active;
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        'Failed to retrieve active occurrences at $timestamp',
        e,
      );
    }
  }

  @override
  Future<ScheduleOccurrenceEntity?> getActiveOccurrenceAt(
    DateTime timestamp,
  ) async {
    final active = await getActiveOccurrencesAt(timestamp);
    return active.firstOrNull;
  }
}
