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
