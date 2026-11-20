import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/failures.dart';
import '../../../sync/data/services/sync_coordinator_service.dart';
import '../../../sync/domain/entities/sync_mutation.dart';
import '../../domain/entities/override_session_entity.dart';
import '../../domain/repositories/override_repository.dart';
import '../../domain/services/override_policy_engine.dart';
import '../mappers/override_session_mapper.dart';

/// Concrete Drift SQLite implementation of [OverrideRepository].
///
/// Enforces transactional allowance checks and the "Consumed on Acceptance" rule.
class LocalOverrideRepositoryImpl implements OverrideRepository {
  final AppDatabase database;
  final SyncCoordinatorService? syncCoordinator;

  LocalOverrideRepositoryImpl(this.database, [this.syncCoordinator]);

  @override
  Future<List<OverrideSessionEntity>> getOverridesForDay(
    String localDayKey, {
    DateTime? currentTime,
  }) async {
    final nowUtc = (currentTime ?? DateTime.now()).toUtc();
    await expireActiveOverrides(nowUtc);

    final rows =
        await (database.select(database.localOverrideRecords)
              ..where((t) => t.localDayKey.equals(localDayKey))
              ..orderBy([
                (t) => OrderingTerm(
                  expression: t.createdAt,
                  mode: OrderingMode.asc,
                ),
              ]))
            .get();

    return rows.map((r) => r.toDomain()).toList();
  }

  @override
  Future<OverrideSessionEntity?> getActiveOverride({
    DateTime? currentTime,
  }) async {
    final nowUtc = (currentTime ?? DateTime.now()).toUtc();
    await expireActiveOverrides(nowUtc);

    final row =
        await (database.select(database.localOverrideRecords)
              ..where(
                (t) =>
                    t.status.equals('active') &
                    t.createdAt.isSmallerOrEqualValue(nowUtc) &
                    t.expiresAt.isBiggerThanValue(nowUtc),
              )
              ..orderBy([
                (t) => OrderingTerm(
                  expression: t.createdAt,
                  mode: OrderingMode.desc,
                ),
              ])
              ..limit(1))
            .getSingleOrNull();

    return row?.toDomain();
  }

  @override
  Future<void> expireActiveOverrides(DateTime currentTime) async {
    final nowUtc = currentTime.toUtc();
    await (database.update(database.localOverrideRecords)..where(
          (t) =>
              t.status.equals('active') &
              t.expiresAt.isSmallerOrEqualValue(nowUtc),
        ))
        .write(const LocalOverrideRecordsCompanion(status: Value('expired')));
  }

  @override
  Future<OverrideSessionEntity> createOverride({
    required String localDayKey,
    required String reason,
    String? id,
    bool isEmergency = false,
    String? occurrenceId,
    String? taskId,
    Duration duration = const Duration(
      minutes: OverridePolicyEngine.maxOverrideDurationMinutes,
    ),
    DateTime? currentTime,
  }) async {
    return await database.transaction(() async {
      final nowUtc = (currentTime ?? DateTime.now()).toUtc();

      // 1. Stale override cleanup
      await (database.update(database.localOverrideRecords)..where(
            (t) =>
                t.status.equals('active') &
                t.expiresAt.isSmallerOrEqualValue(nowUtc),
          ))
          .write(const LocalOverrideRecordsCompanion(status: Value('expired')));

      // 2. Duplicate active override check
      final activeRow =
          await (database.select(database.localOverrideRecords)
                ..where(
                  (t) =>
                      t.status.equals('active') &
                      t.expiresAt.isBiggerThanValue(nowUtc),
                )
                ..limit(1))
              .getSingleOrNull();

      if (activeRow != null) {
        if (isEmergency && !activeRow.isEmergency) {
          // Emergency access supersedes an ordinary override session
          await (database.update(
            database.localOverrideRecords,
          )..where((t) => t.id.equals(activeRow.id))).write(
            const LocalOverrideRecordsCompanion(status: Value('expired')),
          );
        } else {
          throw const ValidationFailure(
            'An active override session is already in progress.',
          );
        }
      }

      // 3. Daily quota check (max 2 per calendar day for ordinary overrides)
      if (!isEmergency) {
        final ordinaryCountExp = database.localOverrideRecords.id.count();
        final ordinaryCountRow =
            await (database.selectOnly(database.localOverrideRecords)
                  ..addColumns([ordinaryCountExp])
                  ..where(
                    database.localOverrideRecords.localDayKey.equals(
                          localDayKey,
                        ) &
                        database.localOverrideRecords.isEmergency.equals(false),
                  ))
                .getSingle();
        final ordinaryCount = ordinaryCountRow.read(ordinaryCountExp) ?? 0;

        if (ordinaryCount >= OverridePolicyEngine.maxDailyOverrides) {
          throw const ValidationFailure(
            'Daily override allowance exhausted (max 2 per day).',
          );
        }
      }

      // 4. Duration bounding (max 30 minutes)
      final effectiveDuration =
          duration >
              const Duration(
                minutes: OverridePolicyEngine.maxOverrideDurationMinutes,
              )
          ? const Duration(
              minutes: OverridePolicyEngine.maxOverrideDurationMinutes,
            )
          : (duration.isNegative || duration.inSeconds <= 0
                ? const Duration(
                    minutes: OverridePolicyEngine.maxOverrideDurationMinutes,
                  )
                : duration);

      final expiresAt = nowUtc.add(effectiveDuration);
      final recordId =
          id ??
          (isEmergency
              ? 'emergency_${nowUtc.millisecondsSinceEpoch}'
              : 'override_${nowUtc.millisecondsSinceEpoch}');

      final companion = LocalOverrideRecordsCompanion.insert(
        id: recordId,
        occurrenceId: occurrenceId != null
            ? Value(occurrenceId)
            : const Value.absent(),
        taskId: taskId != null ? Value(taskId) : const Value.absent(),
        createdAt: nowUtc,
        expiresAt: expiresAt,
        localDayKey: localDayKey,
        status: const Value('active'),
        isEmergency: Value(isEmergency),
        reason: Value(reason.trim()),
      );

      await database.into(database.localOverrideRecords).insert(companion);

      await syncCoordinator?.queueMutation(
        entityId: recordId,
        entityType: SyncEntityType.override,
        action: SyncAction.upsert,
        payload: {
          'occurrenceId': occurrenceId,
          'taskId': taskId,
          'createdAt': nowUtc.toIso8601String(),
          'expiresAt': expiresAt.toIso8601String(),
          'localDayKey': localDayKey,
          'status': 'ACTIVE',
          'isEmergency': isEmergency,
          'reason': reason.trim(),
        },
      );

      return OverrideSessionEntity(
        id: recordId,
        createdAt: nowUtc,
        expiresAt: expiresAt,
        reason: reason.trim(),
        isEmergency: isEmergency,
        occurrenceId: occurrenceId,
        taskId: taskId,
      );
    });
  }

  @override
  Future<void> expireOverride(String overrideId) async {
    await (database.update(database.localOverrideRecords)
          ..where((t) => t.id.equals(overrideId)))
        .write(const LocalOverrideRecordsCompanion(status: Value('expired')));
  }

  @override
  Future<void> cancelOverride(String overrideId) async {
    await (database.update(database.localOverrideRecords)
          ..where((t) => t.id.equals(overrideId)))
        .write(const LocalOverrideRecordsCompanion(status: Value('cancelled')));
  }
}
