import '../entities/movement_session_status.dart';

/// Immutable snapshot representing the internal calculation state of a step tracking session.
class StepTrackerSnapshot {
  /// The initial raw step sensor reading captured at session start or after reconciliation.
  final int? baselineRawSteps;

  /// The most recent raw step sensor reading processed.
  final int? lastRawSteps;

  /// The net steps verified as taken during this active session.
  final int accumulatedSessionSteps;

  /// Whether a hardware counter reset or reboot discontinuity was detected.
  final bool isCounterResetDetected;

  /// Current session lifecycle status.
  final MovementSessionStatus status;

  const StepTrackerSnapshot({
    this.baselineRawSteps,
    this.lastRawSteps,
    this.accumulatedSessionSteps = 0,
    this.isCounterResetDetected = false,
    this.status = MovementSessionStatus.notStarted,
  });

  StepTrackerSnapshot copyWith({
    int? baselineRawSteps,
    int? lastRawSteps,
    int? accumulatedSessionSteps,
    bool? isCounterResetDetected,
    MovementSessionStatus? status,
  }) {
    return StepTrackerSnapshot(
      baselineRawSteps: baselineRawSteps ?? this.baselineRawSteps,
      lastRawSteps: lastRawSteps ?? this.lastRawSteps,
      accumulatedSessionSteps:
          accumulatedSessionSteps ?? this.accumulatedSessionSteps,
      isCounterResetDetected:
          isCounterResetDetected ?? this.isCounterResetDetected,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StepTrackerSnapshot &&
          runtimeType == other.runtimeType &&
          baselineRawSteps == other.baselineRawSteps &&
          lastRawSteps == other.lastRawSteps &&
          accumulatedSessionSteps == other.accumulatedSessionSteps &&
          isCounterResetDetected == other.isCounterResetDetected &&
          status == other.status;

  @override
  int get hashCode =>
      baselineRawSteps.hashCode ^
      lastRawSteps.hashCode ^
      accumulatedSessionSteps.hashCode ^
      isCounterResetDetected.hashCode ^
      status.hashCode;

  @override
  String toString() {
    return 'StepTrackerSnapshot(baseline: $baselineRawSteps, last: $lastRawSteps, '
        'accumulated: $accumulatedSessionSteps, resetDetected: $isCounterResetDetected, '
        'status: ${status.name})';
  }
}

/// Pure Dart domain engine responsible for calculating step accumulation,
/// managing baseline offsets, and handling sensor discontinuities and device reboots.
class StepTrackerEngine {
  final StepTrackerSnapshot currentSnapshot;

  /// Optional stored steps from prior intervals or checkpoints before a pause/reconciliation.
  final int baseAccumulatedOffset;

  const StepTrackerEngine([
    this.currentSnapshot = const StepTrackerSnapshot(),
    this.baseAccumulatedOffset = 0,
  ]);

  /// Initializes the tracking session with an initial raw sensor reading.
  StepTrackerEngine initializeBaseline(int initialRawSteps) {
    if (initialRawSteps < 0) {
      return StepTrackerEngine(
        currentSnapshot.copyWith(
          isCounterResetDetected: true,
          status: MovementSessionStatus.sensorUnavailable,
        ),
        baseAccumulatedOffset,
      );
    }

    return StepTrackerEngine(
      StepTrackerSnapshot(
        baselineRawSteps: initialRawSteps,
        lastRawSteps: initialRawSteps,
        accumulatedSessionSteps: baseAccumulatedOffset,
        isCounterResetDetected: false,
        status: MovementSessionStatus.tracking,
      ),
      baseAccumulatedOffset,
    );
  }

  /// Processes an incoming raw step count reading from Android's hardware sensor.
  ///
  /// Mathematical Rules:
  /// 1. If baseline is uninitialized, initializes it with [currentRawSteps].
  /// 2. If [currentRawSteps] drops below [baselineRawSteps] or [lastRawSteps],
  ///    a hardware reset (reboot or register wrap) has occurred. The engine flags
  ///    [isCounterResetDetected = true] and sets status to [MovementSessionStatus.needsReconciliation].
  ///    It does NOT produce negative steps or artificial jumps.
  /// 3. Otherwise:
  ///    $$\Delta \text{Steps} = (\text{currentRawSteps} - \text{baselineRawSteps})$$
  ///    $$\text{accumulatedSessionSteps} = \text{baseAccumulatedOffset} + \Delta \text{Steps}$$
  StepTrackerEngine processRawReading(int currentRawSteps) {
    if (currentRawSteps < 0) {
      return StepTrackerEngine(
        currentSnapshot.copyWith(
          isCounterResetDetected: true,
          status: MovementSessionStatus.sensorUnavailable,
        ),
        baseAccumulatedOffset,
      );
    }

    final baseline = currentSnapshot.baselineRawSteps;
    final last = currentSnapshot.lastRawSteps;

    // First reading initializes the baseline
    if (baseline == null || last == null) {
      return initializeBaseline(currentRawSteps);
    }

    // Reboot / Counter Reset Detection:
    // When the raw counter decreases below the recorded baseline or the last reading,
    // the system has rebooted or the hardware register was recycled.
    if (currentRawSteps < baseline || currentRawSteps < last) {
      return StepTrackerEngine(
        currentSnapshot.copyWith(
          isCounterResetDetected: true,
          status: MovementSessionStatus.needsReconciliation,
        ),
        baseAccumulatedOffset,
      );
    }

    final deltaFromBaseline = currentRawSteps - baseline;
    final totalSteps = baseAccumulatedOffset + deltaFromBaseline;

    return StepTrackerEngine(
      currentSnapshot.copyWith(
        lastRawSteps: currentRawSteps,
        accumulatedSessionSteps: totalSteps,
        isCounterResetDetected: false,
        status:
            currentSnapshot.status == MovementSessionStatus.needsReconciliation
            ? MovementSessionStatus.needsReconciliation
            : MovementSessionStatus.tracking,
      ),
      baseAccumulatedOffset,
    );
  }

  /// Reconciles state after a device reboot or sensor reset.
  ///
  /// Sets [newBaselineRawSteps] as the new reference point while carrying over
  /// [previousAccumulatedSteps] already verified prior to the reset.
  StepTrackerEngine reconcileWithNewBaseline({
    required int newBaselineRawSteps,
    required int previousAccumulatedSteps,
  }) {
    return StepTrackerEngine(
      StepTrackerSnapshot(
        baselineRawSteps: newBaselineRawSteps,
        lastRawSteps: newBaselineRawSteps,
        accumulatedSessionSteps: previousAccumulatedSteps,
        isCounterResetDetected: false,
        status: MovementSessionStatus.tracking,
      ),
      previousAccumulatedSteps,
    );
  }

  /// Pauses tracking without discarding progress.
  StepTrackerEngine pause() {
    return StepTrackerEngine(
      currentSnapshot.copyWith(status: MovementSessionStatus.paused),
      currentSnapshot.accumulatedSessionSteps,
    );
  }

  /// Resumes tracking from a paused state.
  StepTrackerEngine resume(int currentRawSteps) {
    return StepTrackerEngine(
      StepTrackerSnapshot(
        baselineRawSteps: currentRawSteps,
        lastRawSteps: currentRawSteps,
        accumulatedSessionSteps: baseAccumulatedOffset,
        isCounterResetDetected: false,
        status: MovementSessionStatus.tracking,
      ),
      baseAccumulatedOffset,
    );
  }

  /// Concludes the session as successfully completed.
  StepTrackerEngine markCompleted() {
    return StepTrackerEngine(
      currentSnapshot.copyWith(status: MovementSessionStatus.completed),
      baseAccumulatedOffset,
    );
  }

  /// Concludes the session as missed.
  StepTrackerEngine markMissed() {
    return StepTrackerEngine(
      currentSnapshot.copyWith(status: MovementSessionStatus.missed),
      baseAccumulatedOffset,
    );
  }

  /// Evaluates whether the current accumulated steps satisfy [targetSteps].
  bool isTargetReached(int targetSteps) {
    return currentSnapshot.accumulatedSessionSteps >= targetSteps;
  }

  /// Checks whether a raw step count represents a counter drop or reboot discontinuity.
  bool isCounterReset(int currentRawSteps) {
    if (currentRawSteps < 0) return true;
    final baseline = currentSnapshot.baselineRawSteps;
    final last = currentSnapshot.lastRawSteps;
    if (baseline != null && currentRawSteps < baseline) return true;
    if (last != null && currentRawSteps < last) return true;
    return false;
  }
}
