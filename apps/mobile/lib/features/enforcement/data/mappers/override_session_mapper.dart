import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/override_session_entity.dart';
import '../../domain/services/override_policy_engine.dart';

/// Extension methods for mapping between [OverrideSessionEntity] and Drift [LocalOverrideRecord].
extension OverrideSessionEntityMapper on OverrideSessionEntity {
  /// Converts a domain [OverrideSessionEntity] into a Drift [LocalOverrideRecordsCompanion] for insertion.
  LocalOverrideRecordsCompanion toCompanion({
    String? localDayKey,
    String status = 'active',
  }) {
    final effectiveDayKey =
        localDayKey ?? OverridePolicyEngine.formatCalendarDayKey(createdAt);

    return LocalOverrideRecordsCompanion.insert(
      id: id,
      occurrenceId: occurrenceId != null
          ? Value(occurrenceId!)
          : const Value.absent(),
      taskId: taskId != null ? Value(taskId!) : const Value.absent(),
      createdAt: createdAt.toUtc(),
      expiresAt: expiresAt.toUtc(),
      localDayKey: effectiveDayKey,
      status: Value(status),
      isEmergency: Value(isEmergency),
      reason: Value(reason),
    );
  }
}

extension LocalOverrideRecordMapper on LocalOverrideRecord {
  /// Converts a Drift SQLite database row [LocalOverrideRecord] into a domain [OverrideSessionEntity].
  OverrideSessionEntity toDomain() {
    return OverrideSessionEntity(
      id: id,
      createdAt: createdAt.toUtc(),
      expiresAt: expiresAt.toUtc(),
      reason: reason,
      isEmergency: isEmergency,
      occurrenceId: occurrenceId,
      taskId: taskId,
    );
  }
}
