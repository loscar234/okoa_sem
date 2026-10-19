import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/preferences_repository.dart';
import '../../../core/providers/repository_providers.dart';
import '../../tasks/data/mappers/completion_record_mapper.dart';
import '../../tasks/domain/entities/completion_record_entity.dart';
import '../domain/entities/movement_checkpoint.dart';
import '../domain/repositories/movement_session_repository.dart';

/// Concrete implementation of [MovementSessionRepository] backed by Drift SQLite
/// and [PreferencesRepository].
class LocalMovementSessionRepositoryImpl implements MovementSessionRepository {
  final AppDatabase database;
  final PreferencesRepository preferences;

  LocalMovementSessionRepositoryImpl({
    required this.database,
    required this.preferences,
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
      }
    });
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
