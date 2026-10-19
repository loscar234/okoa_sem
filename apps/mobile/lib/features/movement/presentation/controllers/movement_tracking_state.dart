import '../../domain/entities/movement_session_status.dart';
import '../../domain/entities/movement_task_configuration.dart';

/// Presentation state model representing the real-time status and progress
/// of a movement tracking session.
class MovementTrackingState {
  /// The active schedule occurrence identifier being monitored.
  final String? occurrenceId;

  /// The active movement task configuration parameters.
  final MovementTaskConfiguration? config;

  /// Lifecycle status of the movement session.
  final MovementSessionStatus status;

  /// Total steps verified as taken during this active session.
  final int accumulatedSteps;

  /// Target step count to achieve for session completion.
  final int targetSteps;

  /// Initial raw sensor reading captured at session start or after reconciliation.
  final int? baselineRawSteps;

  /// Most recent raw step sensor reading processed.
  final int? lastRawSteps;

  /// Timestamp when active tracking began.
  final DateTime? sessionStartTime;

  /// Optional error or diagnostic message when in degraded or unavailable states.
  final String? errorMessage;

  /// Whether hardware step counter sensor capability is confirmed on the device.
  final bool isSensorAvailable;

  /// Whether a hardware counter reset or reboot discontinuity was detected.
  final bool isCounterResetDetected;

  const MovementTrackingState({
    this.occurrenceId,
    this.config,
    this.status = MovementSessionStatus.notStarted,
    this.accumulatedSteps = 0,
    this.targetSteps = 2000,
    this.baselineRawSteps,
    this.lastRawSteps,
    this.sessionStartTime,
    this.errorMessage,
    this.isSensorAvailable = true,
    this.isCounterResetDetected = false,
  });

  /// Normalized progress percentage from 0.0 to 1.0 (clamped).
  double get progressFraction {
    if (targetSteps <= 0) return 1.0;
    final fraction = accumulatedSteps / targetSteps;
    return fraction.clamp(0.0, 1.0);
  }

  /// Steps remaining to achieve the required target.
  int get remainingSteps {
    final remaining = targetSteps - accumulatedSteps;
    return remaining > 0 ? remaining : 0;
  }

  MovementTrackingState copyWith({
    String? occurrenceId,
    MovementTaskConfiguration? config,
    MovementSessionStatus? status,
    int? accumulatedSteps,
    int? targetSteps,
    int? baselineRawSteps,
    int? lastRawSteps,
    DateTime? sessionStartTime,
    String? errorMessage,
    bool? isSensorAvailable,
    bool? isCounterResetDetected,
  }) {
    return MovementTrackingState(
      occurrenceId: occurrenceId ?? this.occurrenceId,
      config: config ?? this.config,
      status: status ?? this.status,
      accumulatedSteps: accumulatedSteps ?? this.accumulatedSteps,
      targetSteps: targetSteps ?? this.targetSteps,
      baselineRawSteps: baselineRawSteps ?? this.baselineRawSteps,
      lastRawSteps: lastRawSteps ?? this.lastRawSteps,
      sessionStartTime: sessionStartTime ?? this.sessionStartTime,
      errorMessage: errorMessage ?? this.errorMessage,
      isSensorAvailable: isSensorAvailable ?? this.isSensorAvailable,
      isCounterResetDetected:
          isCounterResetDetected ?? this.isCounterResetDetected,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MovementTrackingState &&
          runtimeType == other.runtimeType &&
          occurrenceId == other.occurrenceId &&
          config == other.config &&
          status == other.status &&
          accumulatedSteps == other.accumulatedSteps &&
          targetSteps == other.targetSteps &&
          baselineRawSteps == other.baselineRawSteps &&
          lastRawSteps == other.lastRawSteps &&
          sessionStartTime == other.sessionStartTime &&
          errorMessage == other.errorMessage &&
          isSensorAvailable == other.isSensorAvailable &&
          isCounterResetDetected == other.isCounterResetDetected;

  @override
  int get hashCode =>
      occurrenceId.hashCode ^
      config.hashCode ^
      status.hashCode ^
      accumulatedSteps.hashCode ^
      targetSteps.hashCode ^
      baselineRawSteps.hashCode ^
      lastRawSteps.hashCode ^
      sessionStartTime.hashCode ^
      errorMessage.hashCode ^
      isSensorAvailable.hashCode ^
      isCounterResetDetected.hashCode;

  @override
  String toString() {
    return 'MovementTrackingState(occurrenceId: $occurrenceId, status: ${status.name}, '
        'steps: $accumulatedSteps/$targetSteps, reset: $isCounterResetDetected)';
  }
}
