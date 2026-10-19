import '../../../tasks/domain/entities/completion_record_entity.dart';
import '../entities/movement_checkpoint.dart';

/// Abstract repository defining persistence operations for movement session checkpoints
/// and verified completion records.
abstract class MovementSessionRepository {
  /// Persists a progress checkpoint for an in-flight movement session.
  Future<void> saveCheckpoint(MovementCheckpoint checkpoint);

  /// Retrieves the active progress checkpoint for [occurrenceId], or null if none exists.
  Future<MovementCheckpoint?> getCheckpoint(String occurrenceId);

  /// Removes the stored checkpoint for [occurrenceId] upon session finalization.
  Future<void> clearCheckpoint(String occurrenceId);

  /// Atomically records the verified completion outcome for [occurrenceId].
  Future<void> recordCompletion({
    required String occurrenceId,
    required bool isVerifiedBySystem,
    CompletionStatus status = CompletionStatus.completed,
  });

  /// Retrieves the recorded completion entry for [occurrenceId], or null.
  Future<CompletionRecordEntity?> getCompletionRecord(String occurrenceId);
}
