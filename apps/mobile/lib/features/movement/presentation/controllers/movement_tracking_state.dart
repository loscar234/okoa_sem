import '../../domain/entities/movement_session_status.dart';
import '../../domain/entities/movement_task_configuration.dart';
import '../../domain/services/movement_distance_calculator.dart';

export '../../domain/entities/movement_session_status.dart'
    show MovementActivityStatus, MovementTaskProgressStatus;

/// Presentation state model representing the real-time status and progress
/// of a movement tracking session.
class MovementTrackingState {
  /// The active schedule occurrence identifier being monitored.
  final String? occurrenceId;

  /// Human-readable title of the active movement task when available.
  final String? taskTitle;

  /// The active movement task configuration parameters.
  final MovementTaskConfiguration? config;

  /// Lifecycle status of the movement session.
  final MovementSessionStatus status;

  /// Real-time physical movement activity state reported by native cadence verification.
  final MovementActivityStatus activityStatus;

  /// Per-occurrence movement progress status separated from physical cadence.
  final MovementTaskProgressStatus taskProgressStatus;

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

  /// Whether a native qualifying movement lease is currently granting unlock.
  final bool isMoving;

  /// Wall-clock projection of when the current native movement lease expires.
  final DateTime? leaseExpiresAt;

  /// Qualifying steps observed inside the sliding cadence verification window.
  final int recentStepsInWindow;

  /// Remaining qualifying steps needed to verify active movement cadence.
  final int stepsNeededToVerify;

  /// Authoritative occurrence ID awaiting DB completion persistence in Flutter.
  final String? pendingCompletedOccurrenceId;

  /// Optional error or diagnostic message when in degraded or unavailable states.
  final String? errorMessage;

  /// Whether hardware step counter sensor capability is confirmed on the device.
  final bool isSensorAvailable;

  /// Whether a hardware counter reset or reboot discontinuity was detected.
  final bool isCounterResetDetected;

  const MovementTrackingState({
    this.occurrenceId,
    this.taskTitle,
    this.config,
    this.status = MovementSessionStatus.notStarted,
    this.activityStatus = MovementActivityStatus.inactive,
    this.taskProgressStatus = MovementTaskProgressStatus.notStarted,
    this.accumulatedSteps = 0,
    this.targetSteps = 2000,
    this.baselineRawSteps,
    this.lastRawSteps,
    this.sessionStartTime,
    this.isMoving = false,
    this.leaseExpiresAt,
    this.recentStepsInWindow = 0,
    this.stepsNeededToVerify = 12,
    this.pendingCompletedOccurrenceId,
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

  /// Estimated distance walked so far in kilometers.
  double get estimatedDistanceKm =>
      MovementDistanceCalculator.calculateDistanceKm(accumulatedSteps);

  /// Estimated distance equivalent of [targetSteps] in kilometers.
  double get targetDistanceKm =>
      MovementDistanceCalculator.calculateDistanceKm(targetSteps);

  MovementTrackingState copyWith({
    String? occurrenceId,
    String? taskTitle,
    MovementTaskConfiguration? config,
    MovementSessionStatus? status,
    MovementActivityStatus? activityStatus,
    MovementTaskProgressStatus? taskProgressStatus,
    int? accumulatedSteps,
    int? targetSteps,
    int? baselineRawSteps,
    int? lastRawSteps,
    DateTime? sessionStartTime,
    bool? isMoving,
    DateTime? leaseExpiresAt,
    bool clearLeaseExpiresAt = false,
    int? recentStepsInWindow,
    int? stepsNeededToVerify,
    String? pendingCompletedOccurrenceId,
    bool clearPendingCompletedOccurrenceId = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    bool? isSensorAvailable,
    bool? isCounterResetDetected,
  }) {
    return MovementTrackingState(
      occurrenceId: occurrenceId ?? this.occurrenceId,
      taskTitle: taskTitle ?? this.taskTitle,
      config: config ?? this.config,
      status: status ?? this.status,
      activityStatus: activityStatus ?? this.activityStatus,
      taskProgressStatus: taskProgressStatus ?? this.taskProgressStatus,
      accumulatedSteps: accumulatedSteps ?? this.accumulatedSteps,
      targetSteps: targetSteps ?? this.targetSteps,
      baselineRawSteps: baselineRawSteps ?? this.baselineRawSteps,
      lastRawSteps: lastRawSteps ?? this.lastRawSteps,
      sessionStartTime: sessionStartTime ?? this.sessionStartTime,
      isMoving: isMoving ?? this.isMoving,
      leaseExpiresAt: clearLeaseExpiresAt
          ? null
          : (leaseExpiresAt ?? this.leaseExpiresAt),
      recentStepsInWindow: recentStepsInWindow ?? this.recentStepsInWindow,
      stepsNeededToVerify: stepsNeededToVerify ?? this.stepsNeededToVerify,
      pendingCompletedOccurrenceId: clearPendingCompletedOccurrenceId
          ? null
          : (pendingCompletedOccurrenceId ?? this.pendingCompletedOccurrenceId),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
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
          taskTitle == other.taskTitle &&
          config == other.config &&
          status == other.status &&
          activityStatus == other.activityStatus &&
          taskProgressStatus == other.taskProgressStatus &&
          accumulatedSteps == other.accumulatedSteps &&
          targetSteps == other.targetSteps &&
          baselineRawSteps == other.baselineRawSteps &&
          lastRawSteps == other.lastRawSteps &&
          sessionStartTime == other.sessionStartTime &&
          isMoving == other.isMoving &&
          leaseExpiresAt == other.leaseExpiresAt &&
          recentStepsInWindow == other.recentStepsInWindow &&
          stepsNeededToVerify == other.stepsNeededToVerify &&
          pendingCompletedOccurrenceId == other.pendingCompletedOccurrenceId &&
          errorMessage == other.errorMessage &&
          isSensorAvailable == other.isSensorAvailable &&
          isCounterResetDetected == other.isCounterResetDetected;

  @override
  int get hashCode =>
      occurrenceId.hashCode ^
      taskTitle.hashCode ^
      config.hashCode ^
      status.hashCode ^
      activityStatus.hashCode ^
      taskProgressStatus.hashCode ^
      accumulatedSteps.hashCode ^
      targetSteps.hashCode ^
      baselineRawSteps.hashCode ^
      lastRawSteps.hashCode ^
      sessionStartTime.hashCode ^
      isMoving.hashCode ^
      leaseExpiresAt.hashCode ^
      recentStepsInWindow.hashCode ^
      stepsNeededToVerify.hashCode ^
      pendingCompletedOccurrenceId.hashCode ^
      errorMessage.hashCode ^
      isSensorAvailable.hashCode ^
      isCounterResetDetected.hashCode;

  @override
  String toString() {
    return 'MovementTrackingState(occurrenceId: $occurrenceId, status: ${status.name}, '
        'activity: ${activityStatus.name}, progress: ${taskProgressStatus.name}, '
        'steps: $accumulatedSteps/$targetSteps, moving: $isMoving, reset: $isCounterResetDetected)';
  }
}
