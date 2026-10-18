import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/schedule_occurrence_entity.dart';

/// Extension methods for mapping between pure domain [ScheduleOccurrenceEntity]
/// and Drift SQLite database models ([LocalScheduleOccurrence], [LocalScheduleOccurrencesCompanion]).
extension ScheduleOccurrenceEntityMapper on ScheduleOccurrenceEntity {
  /// Converts a pure domain [ScheduleOccurrenceEntity] into a Drift [LocalScheduleOccurrencesCompanion]
  /// for insertion or update. All timestamps are forced to UTC.
  LocalScheduleOccurrencesCompanion toCompanion() {
    return LocalScheduleOccurrencesCompanion.insert(
      id: id,
      templateId: templateId,
      scheduledDate: scheduledDate.toUtc(),
      actualStartTime: actualStartTime != null
          ? Value(actualStartTime!.toUtc())
          : const Value.absent(),
      actualEndTime: actualEndTime != null
          ? Value(actualEndTime!.toUtc())
          : const Value.absent(),
      status: Value(status),
    );
  }
}

extension LocalScheduleOccurrenceMapper on LocalScheduleOccurrence {
  /// Converts a Drift SQLite database row [LocalScheduleOccurrence] into a pure domain [ScheduleOccurrenceEntity].
  ScheduleOccurrenceEntity toDomain() {
    return ScheduleOccurrenceEntity(
      id: id,
      templateId: templateId,
      scheduledDate: scheduledDate.toUtc(),
      actualStartTime: actualStartTime?.toUtc(),
      actualEndTime: actualEndTime?.toUtc(),
      status: status,
    );
  }
}
