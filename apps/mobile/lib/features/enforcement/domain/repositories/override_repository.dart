import '../entities/override_session_entity.dart';

/// Abstract contract for managing persisted enforcement override records and daily allowances.
abstract class OverrideRepository {
  /// Retrieves all override sessions recorded for [localDayKey] (formatted 'YYYY-MM-DD').
  Future<List<OverrideSessionEntity>> getOverridesForDay(
    String localDayKey, {
    DateTime? currentTime,
  });

  /// Retrieves the currently active unexpired override session, or null if none is active.
  Future<OverrideSessionEntity?> getActiveOverride({DateTime? currentTime});

  /// Atomically creates and commits a new override session.
  ///
  /// Throws [ValidationFailure] if daily quota is exhausted (for ordinary overrides)
  /// or if another override is already active.
  Future<OverrideSessionEntity> createOverride({
    required String localDayKey,
    required String reason,
    String? id,
    bool isEmergency = false,
    String? occurrenceId,
    String? taskId,
    Duration duration = const Duration(minutes: 30),
    DateTime? currentTime,
  });

  /// Automatically transitions all active override sessions that have elapsed
  /// relative to [currentTime] to 'expired'.
  Future<void> expireActiveOverrides(DateTime currentTime);

  /// Transitions a specific active override session to 'expired'.
  Future<void> expireOverride(String overrideId);

  /// Manually ends or cancels an active override session early.
  ///
  /// Note: Under the Consumed on Acceptance Rule, cancelling does NOT restore
  /// the daily allowance slot.
  Future<void> cancelOverride(String overrideId);
}
