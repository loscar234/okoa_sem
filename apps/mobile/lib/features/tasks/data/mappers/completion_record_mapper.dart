import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/completion_record_entity.dart';

/// Extension methods for mapping between pure domain [CompletionRecordEntity]
/// and Drift SQLite database models ([LocalCompletionRecord], [LocalCompletionRecordsCompanion]).
extension CompletionRecordEntityMapper on CompletionRecordEntity {
  /// Converts a pure domain [CompletionRecordEntity] into a Drift [LocalCompletionRecordsCompanion]
  /// for insertion or update. All timestamps are forced to UTC.
  LocalCompletionRecordsCompanion toCompanion() {
    return LocalCompletionRecordsCompanion.insert(
      id: id,
      occurrenceId: occurrenceId,
      status: status.name,
      isVerifiedBySystem: Value(isVerifiedBySystem),
      recordedAt: recordedAt.toUtc(),
    );
  }
}

extension LocalCompletionRecordMapper on LocalCompletionRecord {
  /// Converts a Drift SQLite database row [LocalCompletionRecord] into a pure domain [CompletionRecordEntity].
  CompletionRecordEntity toDomain() {
    return CompletionRecordEntity(
      id: id,
      occurrenceId: occurrenceId,
      status: CompletionStatus.fromString(status),
      isVerifiedBySystem: isVerifiedBySystem,
      recordedAt: recordedAt.toUtc(),
    );
  }
}
