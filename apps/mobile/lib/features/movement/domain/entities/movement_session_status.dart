/// Lifecycle states defining the real-time execution and verification of a movement session.
enum MovementSessionStatus {
  /// The scheduled movement window has not arrived yet.
  notStarted,

  /// The movement window is active or imminent and sensors are ready.
  ready,

  /// Actively receiving sensor updates and accumulating step/movement progress.
  tracking,

  /// Temporarily paused by the student (e.g. resting during a walk).
  paused,

  /// Movement goal verified as successfully achieved by onboard sensors.
  completed,

  /// Scheduled window elapsed without satisfying the required movement criteria.
  missed,

  /// Session unexpectedly interrupted (e.g. app force-closed or device rebooted).
  interrupted,

  /// Device hardware step sensor or activity recognition permission is unavailable.
  sensorUnavailable,

  /// Discrepancy detected between recorded steps and system checkpoints requiring reconciliation.
  needsReconciliation;

  /// Parses a string into a [MovementSessionStatus], defaulting to [notStarted].
  static MovementSessionStatus fromString(String value) {
    return MovementSessionStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => MovementSessionStatus.notStarted,
    );
  }

  /// Whether the session is actively accumulating movement progress.
  bool get isActivelyTracking => this == MovementSessionStatus.tracking;

  /// Whether the session has concluded permanently.
  bool get isTerminal =>
      this == MovementSessionStatus.completed ||
      this == MovementSessionStatus.missed;

  /// Whether the session can transition into an active tracking state.
  bool get canTrack =>
      this == MovementSessionStatus.ready ||
      this == MovementSessionStatus.paused ||
      this == MovementSessionStatus.interrupted ||
      this == MovementSessionStatus.needsReconciliation;
}

/// Physical movement activity classification derived from native step sensors
/// and sustained cadence verification.
///
/// Deliberately separated from [MovementTaskProgressStatus] so task completion
/// can validly coexist with [stationary] or other activity states.
enum MovementActivityStatus {
  inactive,
  stationary,
  verifying,
  moving,
  sensorUnavailable;

  static MovementActivityStatus fromString(String value) {
    final normalized = value.trim().toUpperCase();
    switch (normalized) {
      case 'STATIONARY':
        return MovementActivityStatus.stationary;
      case 'VERIFYING':
        return MovementActivityStatus.verifying;
      case 'MOVING':
        return MovementActivityStatus.moving;
      case 'SENSOR_UNAVAILABLE':
      case 'SENSORUNAVAILABLE':
        return MovementActivityStatus.sensorUnavailable;
      case 'INACTIVE':
      default:
        return MovementActivityStatus.inactive;
    }
  }
}

/// Occurrence-level task completion lifecycle for a movement task occurrence.
///
/// Tracks per-occurrence progress independently of physical movement cadence.
enum MovementTaskProgressStatus {
  notStarted,
  inProgress,
  completed;

  static MovementTaskProgressStatus fromString(String value) {
    final normalized = value.trim().toUpperCase();
    switch (normalized) {
      case 'IN_PROGRESS':
      case 'INPROGRESS':
        return MovementTaskProgressStatus.inProgress;
      case 'COMPLETED':
        return MovementTaskProgressStatus.completed;
      case 'NOT_STARTED':
      case 'NOTSTARTED':
      default:
        return MovementTaskProgressStatus.notStarted;
    }
  }
}
