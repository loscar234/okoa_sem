import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/preferences_repository.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/utilities/result.dart';
import '../../domain/entities/sync_mutation.dart';
import '../datasources/sync_remote_data_source.dart';
import '../models/sync_request_dto.dart';
import '../models/sync_response_dto.dart';

/// Central coordinator managing offline mutations, network sync transactions,
/// conflict reconciliation, and local delta ingestion.
class SyncCoordinatorService {
  final AppDatabase database;
  final PreferencesRepository preferencesRepository;
  final SyncRemoteDataSource remoteDataSource;
  final Future<void> Function(Duration) delayFn;
  final int Function(int max)? jitterFn;

  static const _uuid = Uuid();
  static const _syncLeaseKey = 'sync_coordinator_lease';
  static const _syncLeaseDuration = Duration(minutes: 5);

  SyncCoordinatorService({
    required this.database,
    required this.preferencesRepository,
    required this.remoteDataSource,
    Future<void> Function(Duration)? delayFn,
    this.jitterFn,
  }) : delayFn = delayFn ?? Future.delayed;

  /// Enqueues an offline mutation into the local SQLite [LocalSyncQueue] table.
  /// Survives application restarts and remains durable until authoritative server confirmation.
  Future<String> queueMutation({
    required String entityId,
    required SyncEntityType entityType,
    required SyncAction action,
    int baseVersion = 0,
    required Map<String, dynamic> payload,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    await database
        .into(database.localSyncQueue)
        .insert(
          LocalSyncQueueCompanion.insert(
            id: id,
            entityId: entityId,
            entityType: entityType.wireName,
            action: action.wireName,
            baseVersion: Value(baseVersion),
            payload: jsonEncode(payload),
            createdAt: now,
          ),
        );

    AppLogger.instance.info(
      'Enqueued sync mutation: $id (entity: ${entityType.wireName}, id: $entityId, action: ${action.wireName})',
    );
    return id;
  }

  /// Retrieves all pending mutations ordered chronologically.
  Future<List<SyncMutation>> getPendingMutations({int limit = 100}) async {
    final rows =
        await (database.select(database.localSyncQueue)
              ..where((t) => t.status.equals('PENDING'))
              ..orderBy([
                (t) => OrderingTerm(
                  expression: t.createdAt,
                  mode: OrderingMode.asc,
                ),
              ])
              ..limit(limit))
            .get();

    return rows
        .map(
          (row) => SyncMutation.fromDatabase(
            id: row.id,
            entityId: row.entityId,
            entityType: row.entityType,
            action: row.action,
            baseVersion: row.baseVersion,
            payload: row.payload,
            createdAt: row.createdAt,
          ),
        )
        .toList();
  }

  /// Returns count of mutations currently waiting in [LocalSyncQueue].
  Future<int> getPendingCount() async {
    final countExp = database.localSyncQueue.id.count();
    final query = database.selectOnly(database.localSyncQueue)
      ..addColumns([countExp])
      ..where(database.localSyncQueue.status.equals('PENDING'));
    final result = await query.map((row) => row.read(countExp)).getSingle();
    return result ?? 0;
  }

  /// Executes bidirectional synchronization against the OKOA SEM cloud API.
  /// Applies bounded exponential backoff with jitter on network/transient failures.
  /// Never retries on non-recoverable failures (401 Unauthorized, 400 Bad Request).
  Future<Result<SyncResponseDto>> synchronize({int maxRetries = 3}) async {
    final leaseOwner = _uuid.v4();
    if (!await _acquireSyncLease(leaseOwner)) {
      return const Result.failure(
        SyncBusyFailure(
          'Another synchronization is already processing the local queue.',
        ),
      );
    }

    int attempt = 0;

    try {
      while (true) {
        attempt++;
        try {
          final pending = await getPendingMutations();
          final pendingCount = await getPendingCount();
          final lastSyncTimestamp = await preferencesRepository
              .getLastSyncTimestamp();

          await _recordAttempt(pending);

          final request = SyncRequestDto(
            batchId: _uuid.v4(),
            lastSyncTimestamp: lastSyncTimestamp,
            pendingQueueCount: pendingCount,
            mutations: pending,
          );

          final result = await remoteDataSource.sync(request);

          if (result.isSuccess) {
            final response = (result as Success<SyncResponseDto>).value;
            await _applySyncSuccess(response);
            return Result.success(response);
          }

          final failure = (result as FailureResult<SyncResponseDto>).failure;

          // Never retry permanent authentication or validation failures.
          // The queued mutations remain durable for a later authenticated run.
          if (failure is AuthFailure || failure is ValidationFailure) {
            AppLogger.instance.warning(
              'Non-retryable sync failure encountered: ${failure.message}',
            );
            return Result.failure(failure);
          }

          // Retry transient network failures with bounded exponential backoff.
          if (attempt <= maxRetries) {
            final delay = _calculateBackoffDelay(attempt);
            AppLogger.instance.info(
              'Transient sync failure. Retrying attempt $attempt/$maxRetries in ${delay.inMilliseconds}ms...',
            );
            await delayFn(delay);
            continue;
          }

          return Result.failure(failure);
        } catch (e, st) {
          AppLogger.instance.error(
            'Unexpected exception during sync execution',
            e,
            st,
          );
          return Result.failure(PlatformFailure(e.toString(), e));
        }
      }
    } finally {
      await _releaseSyncLease(leaseOwner);
    }
  }

  /// Uses the existing key/value table as a cross-isolate/process lease.
  /// The conditional SQLite upsert is atomic, so an in-memory Dart flag is not
  /// the only protection when WorkManager and the foreground isolate overlap.
  Future<bool> _acquireSyncLease(String owner) async {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final expiresAt = now + _syncLeaseDuration.inMicroseconds;
    final leaseValue = '$expiresAt:$owner';

    await database.customStatement('''
      INSERT INTO app_preferences (key, value)
      VALUES ('$_syncLeaseKey', '$leaseValue')
      ON CONFLICT(key) DO UPDATE SET value = excluded.value
      WHERE CAST(substr(app_preferences.value, 1,
        instr(app_preferences.value, ':') - 1) AS INTEGER) <= $now
    ''');

    final current = await preferencesRepository.getString(_syncLeaseKey);
    return current == leaseValue;
  }

  Future<void> _releaseSyncLease(String owner) async {
    final current = await preferencesRepository.getString(_syncLeaseKey);
    if (current == null || !current.endsWith(':$owner')) return;
    // Delete only the exact lease acquired by this coordinator. This avoids
    // removing a newer lease if an unusually long sync outlives its expiry.
    await database.customStatement('''
      DELETE FROM app_preferences
      WHERE key = '$_syncLeaseKey' AND value = '$current'
    ''');
  }

  Future<void> _recordAttempt(List<SyncMutation> mutations) async {
    if (mutations.isEmpty) return;
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      for (final mutation in mutations) {
        final row = await (database.select(
          database.localSyncQueue,
        )..where((t) => t.id.equals(mutation.id))).getSingleOrNull();
        if (row == null) continue;
        await (database.update(
          database.localSyncQueue,
        )..where((t) => t.id.equals(mutation.id))).write(
          LocalSyncQueueCompanion(
            retryCount: Value(row.retryCount + 1),
            lastAttemptAt: Value(now),
          ),
        );
      }
    });
  }

  String _jsonStringList(dynamic value, {String fallback = '[]'}) {
    if (value is List) {
      return jsonEncode(value.map((item) => item.toString()).toList());
    }
    return fallback;
  }

  String? _jsonMovementConfig(dynamic value, {String? fallback}) {
    if (value is Map) return jsonEncode(Map<String, dynamic>.from(value));
    if (value is String) return value;
    return fallback;
  }

  Duration _calculateBackoffDelay(int attempt) {
    // Base 500ms * 2^(attempt-1), capped at 30,000ms
    final exp = pow(2.0, attempt - 1).toDouble();
    final delayMs = (500 * exp).round().clamp(500, 30000);

    int jitter = 0;
    if (jitterFn != null) {
      jitter = jitterFn!(max(1, delayMs ~/ 4));
    } else {
      jitter = Random().nextInt(max(1, delayMs ~/ 4));
    }

    return Duration(milliseconds: min(30000, delayMs + jitter));
  }

  /// Atomically commits server reconciliation: deletes applied queue items,
  /// upserts deltas in dependency order, and updates lastSyncTimestamp.
  Future<void> _applySyncSuccess(SyncResponseDto response) async {
    await database.transaction(() async {
      // 1. Delete applied and duplicate mutations from local queue
      final acknowledged = [...response.applied, ...response.duplicates];
      for (final acknowledgedId in acknowledged) {
        // The current API returns local entity IDs for applied/duplicate
        // entries. Remove exactly one matching queue row per acknowledgement;
        // deleting by entityId in bulk could discard newer offline edits for
        // the same entity.
        final row =
            await (database.select(database.localSyncQueue)
                  ..where(
                    (t) =>
                        t.status.equals('PENDING') &
                        (t.id.equals(acknowledgedId) |
                            t.entityId.equals(acknowledgedId)),
                  )
                  ..orderBy([
                    (t) => OrderingTerm(
                      expression: t.createdAt,
                      mode: OrderingMode.asc,
                    ),
                  ])
                  ..limit(1))
                .getSingleOrNull();
        if (row != null) {
          await (database.delete(
            database.localSyncQueue,
          )..where((t) => t.id.equals(row.id))).go();
        }
      }

      // 1b. Mark server-rejected mutations as failed so they don't block
      if (response.rejected.isNotEmpty) {
        for (final rej in response.rejected) {
          final targetId = rej.mutationId ?? rej.localId;
          final row =
              await (database.select(database.localSyncQueue)
                    ..where(
                      (t) =>
                          t.status.equals('PENDING') &
                          (t.id.equals(targetId) | t.entityId.equals(targetId)),
                    )
                    ..orderBy([
                      (t) => OrderingTerm(
                        expression: t.createdAt,
                        mode: OrderingMode.asc,
                      ),
                    ])
                    ..limit(1))
                  .getSingleOrNull();
          if (row != null) {
            await (database.update(
              database.localSyncQueue,
            )..where((t) => t.id.equals(row.id))).write(
              LocalSyncQueueCompanion(
                status: const Value('FAILED'),
                lastError: Value(rej.reason),
                lastAttemptAt: Value(DateTime.now().toUtc()),
              ),
            );
          }
        }
      }

      // 2. Ingest Tasks Deltas
      for (final taskMap in response.deltas.tasks) {
        final id = taskMap['id'] as String?;
        if (id == null) continue;

        final isDeleted = taskMap['deletedAt'] != null;
        if (isDeleted) {
          await (database.update(database.localTasks)
                ..where((t) => t.id.equals(id)))
              .write(const LocalTasksCompanion(isArchived: Value(true)));
        } else {
          final existing = await (database.select(
            database.localTasks,
          )..where((t) => t.id.equals(id))).getSingleOrNull();

          // Deltas are partial updates. An omitted field is not an explicit
          // clear and must not erase the local policy used by enforcement.
          final hasRestrictedApps = taskMap.containsKey('restrictedApps');
          final restrictedJson =
              hasRestrictedApps && taskMap['restrictedApps'] is List
              ? _jsonStringList(taskMap['restrictedApps'])
              : existing?.restrictedApps ??
                    (existing == null && taskMap['allowedPackages'] is List
                        ? _jsonStringList(taskMap['allowedPackages'])
                        : '[]');
          final permittedJson =
              taskMap.containsKey('permittedApps') &&
                  taskMap['permittedApps'] is List
              ? _jsonStringList(taskMap['permittedApps'])
              : existing?.permittedApps ?? '[]';
          final stepCount =
              (taskMap['targetStepCount'] as num?)?.toInt() ??
              (taskMap['targetSteps'] as num?)?.toInt() ??
              existing?.targetSteps;
          final movementConfig = taskMap.containsKey('movementConfig')
              ? _jsonMovementConfig(taskMap['movementConfig'])
              : (stepCount != null
                    ? jsonEncode({'targetSteps': stepCount})
                    : existing?.movementConfig);
          final durationMinutes =
              (taskMap['targetDurationMinutes'] as num?)?.toInt() ??
              (taskMap['durationMinutes'] as num?)?.toInt() ??
              existing?.durationMinutes;
          final enforceWithTime = taskMap.containsKey('enforceWithTime')
              ? taskMap['enforceWithTime'] as bool?
              : existing?.enforceWithTime;
          final templateId = taskMap.containsKey('templateId')
              ? taskMap['templateId'] as String?
              : existing?.templateId;
          final dailyScheduleId = taskMap.containsKey('dailyScheduleId')
              ? taskMap['dailyScheduleId'] as String?
              : existing?.dailyScheduleId;
          final status = taskMap.containsKey('status')
              ? taskMap['status'] as String?
              : existing?.status;
          final createdAt =
              DateTime.tryParse(taskMap['createdAt'] as String? ?? '')
                  ?.toUtc() ??
              existing?.createdAt ??
              DateTime.now().toUtc();
          final updatedAt =
              DateTime.tryParse(taskMap['updatedAt'] as String? ?? '')
                  ?.toUtc() ??
              existing?.updatedAt ??
              DateTime.now().toUtc();

          await database
              .into(database.localTasks)
              .insertOnConflictUpdate(
                LocalTasksCompanion.insert(
                  id: id,
                  title: taskMap.containsKey('title')
                      ? taskMap['title'] as String? ?? 'Task'
                      : existing?.title ?? 'Task',
                  description: Value(
                    taskMap.containsKey('description')
                        ? taskMap['description'] as String? ?? ''
                        : existing?.description ?? '',
                  ),
                  taskType: Value(
                    (taskMap['taskType'] as String? ??
                            existing?.taskType ??
                            'time')
                        .toLowerCase(),
                  ),
                  templateId: Value(templateId),
                  dailyScheduleId: Value(dailyScheduleId),
                  restrictedApps: Value(restrictedJson),
                  permittedApps: Value(permittedJson),
                  movementConfig: Value(movementConfig),
                  targetSteps: Value(stepCount),
                  durationMinutes: Value(durationMinutes),
                  startTime: Value(
                    taskMap.containsKey('startTime')
                        ? taskMap['startTime'] as String?
                        : existing?.startTime,
                  ),
                  enforceWithTime: Value(enforceWithTime ?? false),
                  isArchived: Value(
                    taskMap.containsKey('isArchived')
                        ? taskMap['isArchived'] as bool? ?? false
                        : existing?.isArchived ?? false,
                  ),
                  overrideCount: Value(existing?.overrideCount ?? 0),
                  status: Value(status ?? 'PENDING'),
                  synced: const Value(true),
                  createdAt: createdAt,
                  updatedAt: updatedAt,
                ),
              );
        }
      }

      // 3. Ingest Schedule Templates Deltas
      for (final tmpl in response.deltas.scheduleTemplates) {
        final id = tmpl['id'] as String?;
        final taskId = tmpl['taskId'] as String?;
        if (id == null || taskId == null) continue;

        // Ensure parent task exists before inserting foreign key
        final taskExists = await (database.select(
          database.localTasks,
        )..where((t) => t.id.equals(taskId))).getSingleOrNull();

        if (taskExists == null) {
          // Insert minimal placeholder task to preserve FK integrity
          await database
              .into(database.localTasks)
              .insertOnConflictUpdate(
                LocalTasksCompanion.insert(
                  id: taskId,
                  title: 'Task $taskId',
                  synced: const Value(true),
                  createdAt: DateTime.now().toUtc(),
                  updatedAt: DateTime.now().toUtc(),
                ),
              );
        }

        final existingTemplate = await (database.select(
          database.localScheduleTemplates,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        final days = tmpl['daysOfWeek'];
        final recurrenceJson = days is List
            ? jsonEncode(days)
            : existingTemplate?.recurrenceRules ?? jsonEncode([1, 2, 3, 4, 5]);

        await database
            .into(database.localScheduleTemplates)
            .insertOnConflictUpdate(
              LocalScheduleTemplatesCompanion.insert(
                id: id,
                name: Value(
                  tmpl['name'] as String? ?? existingTemplate?.name ?? '',
                ),
                taskId: Value(taskId),
                dateKey: Value(
                  tmpl.containsKey('dateKey')
                      ? tmpl['dateKey'] as String?
                      : existingTemplate?.dateKey,
                ),
                startTime:
                    tmpl['startTime'] as String? ??
                    existingTemplate?.startTime ??
                    '08:00',
                endTime:
                    tmpl['endTime'] as String? ??
                    existingTemplate?.endTime ??
                    '17:00',
                recurrenceRules: recurrenceJson,
                timezonePolicy:
                    tmpl['timezone'] as String? ??
                    existingTemplate?.timezonePolicy ??
                    'UTC',
              ),
            );
      }

      // 4. Ingest Schedule Occurrences Deltas
      for (final occ in response.deltas.scheduleOccurrences) {
        final id = occ['id'] as String?;
        final templateId = occ['templateId'] as String?;
        if (id == null || templateId == null) continue;

        // Ensure parent template exists
        final tmplExists = await (database.select(
          database.localScheduleTemplates,
        )..where((t) => t.id.equals(templateId))).getSingleOrNull();

        if (tmplExists == null) {
          await database
              .into(database.localScheduleTemplates)
              .insertOnConflictUpdate(
                LocalScheduleTemplatesCompanion.insert(
                  id: templateId,
                  taskId: const Value('placeholder-task'),
                  startTime: '08:00',
                  endTime: '17:00',
                  recurrenceRules: jsonEncode([1, 2, 3, 4, 5]),
                  timezonePolicy: 'UTC',
                ),
              );
        }

        final existingOccurrence = await (database.select(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        final scheduledDate =
            DateTime.tryParse(occ['scheduledDate'] as String? ?? '')?.toUtc() ??
            existingOccurrence?.scheduledDate;
        if (scheduledDate == null) continue;
        final actualStartTime = occ.containsKey('actualStartTime')
            ? DateTime.tryParse(occ['actualStartTime'] as String? ?? '')
                  ?.toUtc()
            : existingOccurrence?.actualStartTime;
        final actualEndTime = occ.containsKey('actualEndTime')
            ? DateTime.tryParse(occ['actualEndTime'] as String? ?? '')?.toUtc()
            : existingOccurrence?.actualEndTime;

        await database
            .into(database.localScheduleOccurrences)
            .insertOnConflictUpdate(
              LocalScheduleOccurrencesCompanion.insert(
                id: id,
                templateId: templateId,
                scheduledDate: scheduledDate,
                actualStartTime: Value(actualStartTime),
                actualEndTime: Value(actualEndTime),
                status: Value(
                  (occ['status'] as String? ??
                          existingOccurrence?.status ??
                          'pending')
                      .toLowerCase(),
                ),
              ),
            );
      }

      // 5. Ingest Completion Records Deltas
      for (final comp in response.deltas.completionRecords) {
        final id = comp['id'] as String?;
        final occurrenceId = comp['occurrenceId'] as String?;
        if (id == null || occurrenceId == null) continue;

        // Ensure parent occurrence exists
        final occExists = await (database.select(
          database.localScheduleOccurrences,
        )..where((t) => t.id.equals(occurrenceId))).getSingleOrNull();

        if (occExists == null) {
          continue; // Cannot insert completion without valid occurrence
        }

        await database
            .into(database.localCompletionRecords)
            .insertOnConflictUpdate(
              LocalCompletionRecordsCompanion.insert(
                id: id,
                occurrenceId: occurrenceId,
                status: 'completed',
                isVerifiedBySystem: const Value(true),
                recordedAt:
                    DateTime.tryParse(comp['completedAt'] as String? ?? '')
                        ?.toUtc() ??
                    DateTime.now().toUtc(),
              ),
            );
      }

      // 6. Ingest Override Records Deltas
      for (final ov in response.deltas.overrideRecords) {
        final id = ov['id'] as String?;
        if (id == null) continue;

        final createdAt =
            DateTime.tryParse(ov['createdAt'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc();
        final expiresAt =
            DateTime.tryParse(ov['expiresAt'] as String? ?? '')?.toUtc() ??
            createdAt.add(const Duration(minutes: 15));

        final localDayKey =
            ov['localDayKey'] as String? ??
            createdAt.toIso8601String().substring(0, 10);

        await database
            .into(database.localOverrideRecords)
            .insertOnConflictUpdate(
              LocalOverrideRecordsCompanion.insert(
                id: id,
                occurrenceId: Value(ov['occurrenceId'] as String?),
                taskId: Value(ov['taskId'] as String?),
                createdAt: createdAt,
                expiresAt: expiresAt,
                localDayKey: localDayKey,
                status: Value(
                  (ov['status'] as String? ?? 'active').toLowerCase(),
                ),
                isEmergency: Value(ov['isEmergency'] as bool? ?? false),
                reason: Value(ov['reason'] as String? ?? ''),
              ),
            );
      }

      // 7. Update Last Sync Cursor
      await preferencesRepository.setLastSyncTimestamp(
        response.serverTimestamp,
      );
    });

    AppLogger.instance.info(
      'Synchronization completed: applied ${response.applied.length} mutations, ingested ${response.deltas.tasks.length} tasks, ${response.deltas.scheduleTemplates.length} templates.',
    );
  }
}
