import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/time_providers.dart';
import '../../data/movement_sensor_service.dart';
import '../../data/movement_session_repository_impl.dart';
import '../../domain/entities/movement_checkpoint.dart';
import '../../domain/entities/movement_session_status.dart';
import '../../domain/entities/movement_task_configuration.dart';
import '../../domain/repositories/movement_session_repository.dart';
import '../../domain/services/step_tracker_engine.dart';
import 'movement_tracking_state.dart';

/// Riverpod state controller orchestrating movement session lifecycles,
/// background lifecycle reconciliation, sensor stream subscriptions,
/// battery-conscious checkpoint persistence, and automatic completion verification.
class MovementTrackingController extends AsyncNotifier<MovementTrackingState>
    with WidgetsBindingObserver {
  StreamSubscription<int>? _stepSubscription;
  StreamSubscription<MovementNativeStateSnapshot>? _nativeStateSubscription;
  final Set<String> _handledNativeCompletedIds = <String>{};
  StepTrackerEngine _engine = const StepTrackerEngine();

  // Battery-conscious checkpoint bounding thresholds
  static const int stepCheckpointThreshold = 10;
  static const Duration timeCheckpointThreshold = Duration(seconds: 60);

  int _lastCheckpointSteps = 0;
  DateTime? _lastCheckpointTime;
  int _checkpointWriteCount = 0;

  /// Number of times checkpoints were written to SQLite during this controller's lifecycle.
  int get checkpointWriteCount => _checkpointWriteCount;

  @override
  Future<MovementTrackingState> build() async {
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {
      // Binding might not be initialized in non-widget unit test environments.
    }

    unawaited(_nativeStateSubscription?.cancel());
    try {
      _nativeStateSubscription = _sensorService.movementStateStream.listen((
        snapshot,
      ) {
        unawaited(_onNativeStateReceived(snapshot));
      }, onError: (_) {});
    } catch (_) {}

    ref.onDispose(() {
      unawaited(_stepSubscription?.cancel());
      unawaited(_nativeStateSubscription?.cancel());
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
    });

    try {
      final initialNative = await _sensorService.getMovementState();
      if (initialNative != null && initialNative.occurrenceId != null) {
        return await _applyNativeSnapshot(
          const MovementTrackingState(),
          initialNative,
        );
      }
    } catch (_) {}

    return const MovementTrackingState();
  }

  MovementSensorService get _sensorService =>
      ref.read(movementSensorServiceProvider);

  MovementSessionRepository get _sessionRepository =>
      ref.read(movementSessionRepositoryProvider);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      reconcileOnResume();
    }
  }

  Future<bool> _isOccurrenceEligible(String occurrenceId) async {
    final validator = ref.read(movementOccurrenceValidatorProvider);
    if (validator == null) return true;
    try {
      return await validator(occurrenceId);
    } catch (e, st) {
      AppLogger.instance.warning(
        'Movement occurrence eligibility check failed for $occurrenceId: $e',
        e,
        st,
      );
      return false;
    }
  }

  Future<void> _invalidateIneligibleSession(String occurrenceId) async {
    await _stepSubscription?.cancel();
    _stepSubscription = null;
    try {
      await _sensorService.stopTracking();
    } catch (_) {}
    try {
      await _sessionRepository.clearCheckpoint(occurrenceId);
    } catch (_) {}
    _engine = const StepTrackerEngine();
    state = const AsyncData(MovementTrackingState());
  }

  /// Starts a new movement tracking session for a scheduled occurrence.
  Future<void> startSession({
    required String occurrenceId,
    required MovementTaskConfiguration config,
  }) async {
    // 0. Validate occurrence date, time window, and non-terminal status
    if (!await _isOccurrenceEligible(occurrenceId)) {
      AppLogger.instance.info(
        'Rejected movement startSession for $occurrenceId: completed, overridden, expired, or wrong date.',
      );
      await _invalidateIneligibleSession(occurrenceId);
      return;
    }

    // 1. Verify hardware sensor capability
    final isAvailable = await _sensorService.isStepCounterAvailable();
    if (!isAvailable) {
      state = AsyncData(
        MovementTrackingState(
          occurrenceId: occurrenceId,
          config: config,
          status: MovementSessionStatus.sensorUnavailable,
          targetSteps: config.targetSteps,
          isSensorAvailable: false,
          errorMessage:
              'Hardware step counter sensor is unavailable on this device.',
        ),
      );
      return;
    }

    // 2. Verify activity recognition permission
    final hasPermission = await _sensorService.hasPermission();
    if (!hasPermission) {
      state = AsyncData(
        MovementTrackingState(
          occurrenceId: occurrenceId,
          config: config,
          status: MovementSessionStatus.sensorUnavailable,
          targetSteps: config.targetSteps,
          isSensorAvailable: true,
          errorMessage: 'Activity recognition permission is required for movement tracking.',
        ),
      );
      return;
    }

    // 3. Initialize engine and start hardware tracking
    _engine = const StepTrackerEngine();
    _lastCheckpointSteps = 0;
    _lastCheckpointTime = null;
    await _sensorService.startTracking();

    // 4. Cancel any lingering subscription and subscribe to native stream
    await _stepSubscription?.cancel();
    _stepSubscription = _sensorService.stepReadingsStream.listen(
      _onRawStepReading,
      onError: (dynamic error) => _onSensorError(error),
    );

    final now = DateTime.now().toUtc();
    state = AsyncData(
      MovementTrackingState(
        occurrenceId: occurrenceId,
        config: config,
        status: MovementSessionStatus.ready,
        targetSteps: config.targetSteps,
        sessionStartTime: now,
        isSensorAvailable: true,
      ),
    );
  }

  /// Internal callback invoked whenever Android streams a raw cumulative step count.
  Future<void> _onRawStepReading(int rawSteps) async {
    final currentState = state.value;
    if (currentState == null ||
        currentState.status.isTerminal ||
        currentState.status == MovementSessionStatus.paused) {
      return;
    }

    _engine = _engine.processRawReading(rawSteps);
    final snapshot = _engine.currentSnapshot;

    // Handle counter reset / reboot discontinuity
    if (snapshot.isCounterResetDetected) {
      final updatedStatus = rawSteps < 0
          ? MovementSessionStatus.sensorUnavailable
          : MovementSessionStatus.needsReconciliation;

      state = AsyncData(
        currentState.copyWith(
          status: updatedStatus,
          isCounterResetDetected: true,
          errorMessage: rawSteps < 0
              ? 'Sensor reported negative steps.'
              : 'Step counter reset or device reboot detected.',
        ),
      );

      // Persist checkpoint indicating discrepancy immediately (forced)
      if (currentState.occurrenceId != null) {
        await _saveBoundedCheckpoint(
          occurrenceId: currentState.occurrenceId!,
          accumulatedSteps: currentState.accumulatedSteps,
          baselineRawSteps: snapshot.baselineRawSteps,
          lastRawSteps: snapshot.lastRawSteps,
          status: updatedStatus,
          force: true,
        );
      }
      return;
    }

    // Normal progression
    final accumulated = snapshot.accumulatedSessionSteps;
    final updatedState = currentState.copyWith(
      status: MovementSessionStatus.tracking,
      accumulatedSteps: accumulated,
      baselineRawSteps: snapshot.baselineRawSteps,
      lastRawSteps: snapshot.lastRawSteps,
      isCounterResetDetected: false,
    );
    state = AsyncData(updatedState);

    // Save progressive bounded checkpoint to SQLite
    if (currentState.occurrenceId != null) {
      await _saveBoundedCheckpoint(
        occurrenceId: currentState.occurrenceId!,
        accumulatedSteps: accumulated,
        baselineRawSteps: snapshot.baselineRawSteps,
        lastRawSteps: snapshot.lastRawSteps,
        status: MovementSessionStatus.tracking,
      );
    }

    // Check completion criteria
    final config = currentState.config ?? const MovementTaskConfiguration();
    final elapsedMinutes = currentState.sessionStartTime != null
        ? DateTime.now()
              .toUtc()
              .difference(currentState.sessionStartTime!)
              .inMinutes
        : 0;

    if (config.isTargetSatisfied(
      currentSteps: accumulated,
      elapsedMinutes: elapsedMinutes,
    )) {
      await _completeSession();
    }
  }

  /// Battery-conscious checkpoint writer that bounds SQLite writes
  /// to step deltas >= 10, time intervals >= 60 seconds, or forced lifecycle transitions.
  Future<void> _saveBoundedCheckpoint({
    required String occurrenceId,
    required int accumulatedSteps,
    required int? baselineRawSteps,
    required int? lastRawSteps,
    required MovementSessionStatus status,
    bool force = false,
  }) async {
    final now = DateTime.now().toUtc();
    final stepDelta = (accumulatedSteps - _lastCheckpointSteps).abs();
    final timeElapsed = _lastCheckpointTime != null
        ? now.difference(_lastCheckpointTime!)
        : Duration.zero;

    final shouldWrite =
        force ||
        _lastCheckpointTime == null ||
        stepDelta >= stepCheckpointThreshold ||
        timeElapsed >= timeCheckpointThreshold ||
        status.isTerminal ||
        status == MovementSessionStatus.paused ||
        status == MovementSessionStatus.needsReconciliation;

    if (!shouldWrite) return;

    _lastCheckpointSteps = accumulatedSteps;
    _lastCheckpointTime = now;
    _checkpointWriteCount++;

    await _sessionRepository.saveCheckpoint(
      MovementCheckpoint(
        occurrenceId: occurrenceId,
        accumulatedSteps: accumulatedSteps,
        baselineRawSteps: baselineRawSteps,
        lastRawSteps: lastRawSteps,
        status: status,
        updatedAt: now,
      ),
    );
  }

  /// Automatically marks session complete, persists verified record, and releases sensors.
  Future<void> _completeSession() async {
    final currentState = state.value;
    if (currentState == null || currentState.occurrenceId == null) return;

    _engine = _engine.markCompleted();
    await _stepSubscription?.cancel();
    _stepSubscription = null;
    await _sensorService.stopTracking();

    final occurrenceId = currentState.occurrenceId!;
    await _sessionRepository.recordCompletion(
      occurrenceId: occurrenceId,
      isVerifiedBySystem: true,
    );
    await _sessionRepository.clearCheckpoint(occurrenceId);

    state = AsyncData(
      currentState.copyWith(
        status: MovementSessionStatus.completed,
        accumulatedSteps: _engine.currentSnapshot.accumulatedSessionSteps,
      ),
    );
  }

  /// Pauses tracking without discarding accumulated steps.
  Future<void> pauseSession() async {
    final currentState = state.value;
    if (currentState == null ||
        currentState.status != MovementSessionStatus.tracking) {
      return;
    }

    _engine = _engine.pause();
    _stepSubscription?.pause();

    state = AsyncData(
      currentState.copyWith(status: MovementSessionStatus.paused),
    );

    if (currentState.occurrenceId != null) {
      await _saveBoundedCheckpoint(
        occurrenceId: currentState.occurrenceId!,
        accumulatedSteps: currentState.accumulatedSteps,
        baselineRawSteps: currentState.baselineRawSteps,
        lastRawSteps: currentState.lastRawSteps,
        status: MovementSessionStatus.paused,
        force: true,
      );
    }
  }

  /// Resumes tracking from a paused state.
  Future<void> resumeSession() async {
    final currentState = state.value;
    if (currentState == null ||
        currentState.status != MovementSessionStatus.paused) {
      return;
    }

    if (currentState.occurrenceId != null &&
        !await _isOccurrenceEligible(currentState.occurrenceId!)) {
      AppLogger.instance.info(
        'Stopped paused movement session ${currentState.occurrenceId} on resume: no longer eligible.',
      );
      await _invalidateIneligibleSession(currentState.occurrenceId!);
      return;
    }

    final currentRaw = await _sensorService.getCurrentStepCount();
    if (currentRaw != null) {
      if (_engine.isCounterReset(currentRaw)) {
        state = AsyncData(
          currentState.copyWith(
            status: MovementSessionStatus.needsReconciliation,
            isCounterResetDetected: true,
            errorMessage:
                'Step counter reset or device reboot detected while paused.',
          ),
        );
        return;
      }
      _engine = _engine.resume(currentRaw);
    }

    _stepSubscription?.resume();

    state = AsyncData(
      currentState.copyWith(status: MovementSessionStatus.tracking),
    );

    if (currentState.occurrenceId != null) {
      await _saveBoundedCheckpoint(
        occurrenceId: currentState.occurrenceId!,
        accumulatedSteps: currentState.accumulatedSteps,
        baselineRawSteps: _engine.currentSnapshot.baselineRawSteps,
        lastRawSteps: _engine.currentSnapshot.lastRawSteps,
        status: MovementSessionStatus.tracking,
        force: true,
      );
    }
  }

  /// Concludes or aborts the session, saving an interrupted checkpoint.
  Future<void> stopSession() async {
    final currentState = state.value;
    if (currentState == null) return;

    await _stepSubscription?.cancel();
    _stepSubscription = null;
    await _sensorService.stopTracking();

    if (!currentState.status.isTerminal && currentState.occurrenceId != null) {
      state = AsyncData(
        currentState.copyWith(status: MovementSessionStatus.interrupted),
      );

      await _saveBoundedCheckpoint(
        occurrenceId: currentState.occurrenceId!,
        accumulatedSteps: currentState.accumulatedSteps,
        baselineRawSteps: currentState.baselineRawSteps,
        lastRawSteps: currentState.lastRawSteps,
        status: MovementSessionStatus.interrupted,
        force: true,
      );
    }
  }

  Future<void> _onNativeStateReceived(
    MovementNativeStateSnapshot native,
  ) async {
    final currentState = state.value ?? const MovementTrackingState();
    final updated = await _applyNativeSnapshot(currentState, native);
    if (ref.mounted) {
      state = AsyncData(updated);
    }
  }

  Future<MovementTrackingState> _applyNativeSnapshot(
    MovementTrackingState currentState,
    MovementNativeStateSnapshot native,
  ) async {
    for (final completedOccId in native.pendingCompletedOccurrenceIds) {
      if (_handledNativeCompletedIds.add(completedOccId)) {
        try {
          if (await _isOccurrenceEligible(completedOccId)) {
            await _sessionRepository.recordCompletion(
              occurrenceId: completedOccId,
              isVerifiedBySystem: true,
            );
            try {
              await _sessionRepository.clearCheckpoint(completedOccId);
            } catch (_) {}
          }
          await _sensorService.acknowledgeMovementCompletion(completedOccId);
        } catch (e, st) {
          AppLogger.instance.warning(
            'Native completion persistence warning for $completedOccId: $e',
            e,
            st,
          );
        }
      }
    }

    if (native.occurrenceId == null) {
      return currentState;
    }

    final target = native.targetSteps > 0
        ? native.targetSteps
        : currentState.targetSteps;
    final steps = native.accumulatedSteps;

    final MovementSessionStatus mappedSessionStatus;
    if (!native.sensorAvailable ||
        native.activityStatus == MovementActivityStatus.sensorUnavailable) {
      mappedSessionStatus = MovementSessionStatus.sensorUnavailable;
    } else if (native.taskProgressStatus ==
        MovementTaskProgressStatus.completed) {
      mappedSessionStatus = MovementSessionStatus.completed;
    } else if (currentState.status == MovementSessionStatus.paused &&
        currentState.occurrenceId == native.occurrenceId) {
      mappedSessionStatus = MovementSessionStatus.paused;
    } else {
      mappedSessionStatus = MovementSessionStatus.tracking;
    }

    final leaseExpiresAt = native.isMoving && native.leaseRemainingMs > 0
        ? DateTime.now().toUtc().add(
            Duration(milliseconds: native.leaseRemainingMs),
          )
        : null;

    return currentState.copyWith(
      occurrenceId: native.occurrenceId,
      taskTitle: native.taskTitle ?? currentState.taskTitle,
      config: target > 0
          ? (currentState.config ??
                    MovementTaskConfiguration(targetSteps: target))
                .copyWith(targetSteps: target)
          : currentState.config,
      status: mappedSessionStatus,
      activityStatus: native.activityStatus,
      taskProgressStatus: native.taskProgressStatus,
      accumulatedSteps: steps,
      targetSteps: target,
      isMoving: native.isMoving,
      leaseExpiresAt: leaseExpiresAt,
      clearLeaseExpiresAt: leaseExpiresAt == null,
      recentStepsInWindow: native.recentStepsInWindow,
      stepsNeededToVerify: native.stepsNeededToVerify,
      pendingCompletedOccurrenceId: native.pendingCompletedOccurrenceId,
      clearPendingCompletedOccurrenceId:
          native.pendingCompletedOccurrenceId == null,
      isSensorAvailable: native.sensorAvailable,
      clearErrorMessage: native.sensorAvailable,
      errorMessage: native.sensorAvailable ? null : 'Step sensor or Activity Recognition permission is unavailable. Restricted apps remain blocked.',
    );
  }

  /// Lifecycle recovery callback invoked when the app transitions from background
  /// (inactive/paused) back to the foreground (resumed).
  Future<void> reconcileOnResume() async {
    try {
      final native = await _sensorService.getMovementState();
      if (native != null &&
          native.occurrenceId != null &&
          (native.activityStatus != MovementActivityStatus.inactive ||
              native.accumulatedSteps > 0 ||
              native.pendingCompletedOccurrenceIds.isNotEmpty)) {
        await _onNativeStateReceived(native);
        return;
      }
    } catch (_) {}

    final currentState = state.value;
    if (currentState == null ||
        currentState.status.isTerminal ||
        currentState.occurrenceId == null ||
        currentState.status == MovementSessionStatus.notStarted ||
        currentState.status == MovementSessionStatus.ready ||
        currentState.status == MovementSessionStatus.sensorUnavailable) {
      return;
    }

    final occurrenceId = currentState.occurrenceId!;

    if (!await _isOccurrenceEligible(occurrenceId)) {
      AppLogger.instance.info(
        'Clearing movement session $occurrenceId on resume: completed, expired, overridden, or out of window.',
      );
      await _invalidateIneligibleSession(occurrenceId);
      return;
    }

    // 1. Reload active session checkpoint from MovementSessionRepository
    final checkpoint = await _sessionRepository.getCheckpoint(occurrenceId);
    final preservedSteps =
        checkpoint?.accumulatedSteps ?? currentState.accumulatedSteps;

    // 2. Re-query current hardware step count
    final currentRaw = await _sensorService.getCurrentStepCount();
    if (currentRaw == null) {
      return;
    }

    // 3. Detect hardware counter reset / device reboot
    final baseline =
        _engine.currentSnapshot.baselineRawSteps ??
        checkpoint?.baselineRawSteps;
    final last =
        _engine.currentSnapshot.lastRawSteps ?? checkpoint?.lastRawSteps;

    final isReset =
        (baseline != null && currentRaw < baseline) ||
        (last != null && currentRaw < last);

    if (isReset) {
      _engine = _engine.processRawReading(currentRaw);

      state = AsyncData(
        currentState.copyWith(
          status: MovementSessionStatus.needsReconciliation,
          accumulatedSteps: preservedSteps,
          isCounterResetDetected: true,
          errorMessage:
              'Step counter reset or device reboot detected upon resuming.',
        ),
      );

      await _saveBoundedCheckpoint(
        occurrenceId: occurrenceId,
        accumulatedSteps: preservedSteps,
        baselineRawSteps: baseline,
        lastRawSteps: currentRaw,
        status: MovementSessionStatus.needsReconciliation,
        force: true,
      );
      return;
    }

    // 4. If continuity is verified, process reading in engine
    _engine = _engine.processRawReading(currentRaw);
    final snapshot = _engine.currentSnapshot;

    final updatedState = currentState.copyWith(
      status: MovementSessionStatus.tracking,
      accumulatedSteps: snapshot.accumulatedSessionSteps,
      baselineRawSteps: snapshot.baselineRawSteps,
      lastRawSteps: snapshot.lastRawSteps,
      isCounterResetDetected: false,
    );
    state = AsyncData(updatedState);

    await _saveBoundedCheckpoint(
      occurrenceId: occurrenceId,
      accumulatedSteps: snapshot.accumulatedSessionSteps,
      baselineRawSteps: snapshot.baselineRawSteps,
      lastRawSteps: snapshot.lastRawSteps,
      status: MovementSessionStatus.tracking,
      force: true,
    );

    // 5. Ensure sensor subscription is active
    if (_stepSubscription == null) {
      await _sensorService.startTracking();
      _stepSubscription = _sensorService.stepReadingsStream.listen(
        _onRawStepReading,
        onError: (dynamic error) => _onSensorError(error),
      );
    } else if (_stepSubscription!.isPaused) {
      _stepSubscription!.resume();
    }

    // 6. Check completion criteria
    final config = currentState.config ?? const MovementTaskConfiguration();
    final elapsedMinutes = currentState.sessionStartTime != null
        ? DateTime.now()
              .toUtc()
              .difference(currentState.sessionStartTime!)
              .inMinutes
        : 0;

    if (config.isTargetSatisfied(
      currentSteps: snapshot.accumulatedSessionSteps,
      elapsedMinutes: elapsedMinutes,
    )) {
      await _completeSession();
    }
  }

  /// Explicitly reconciles a session flagged with [MovementSessionStatus.needsReconciliation]
  /// or resuming after an unhandled reboot.
  Future<void> reconcileSession({int? newBaselineRawSteps}) async {
    final currentState = state.value;
    if (currentState == null || currentState.occurrenceId == null) return;

    final checkpoint = await _sessionRepository.getCheckpoint(
      currentState.occurrenceId!,
    );
    final preservedSteps =
        checkpoint?.accumulatedSteps ?? currentState.accumulatedSteps;

    await _sensorService.startTracking();
    final baseline =
        newBaselineRawSteps ?? await _sensorService.getCurrentStepCount() ?? 0;

    _engine = const StepTrackerEngine().reconcileWithNewBaseline(
      newBaselineRawSteps: baseline,
      previousAccumulatedSteps: preservedSteps,
    );

    _lastCheckpointSteps = preservedSteps;
    _lastCheckpointTime = null;

    await _stepSubscription?.cancel();
    _stepSubscription = _sensorService.stepReadingsStream.listen(
      _onRawStepReading,
      onError: (dynamic error) => _onSensorError(error),
    );

    state = AsyncData(
      currentState.copyWith(
        status: MovementSessionStatus.tracking,
        accumulatedSteps: preservedSteps,
        baselineRawSteps: baseline,
        lastRawSteps: baseline,
        isCounterResetDetected: false,
        errorMessage: null,
      ),
    );

    await _saveBoundedCheckpoint(
      occurrenceId: currentState.occurrenceId!,
      accumulatedSteps: preservedSteps,
      baselineRawSteps: baseline,
      lastRawSteps: baseline,
      status: MovementSessionStatus.tracking,
      force: true,
    );
  }

  /// Reconciles an interrupted or rebooted session from its last saved SQLite checkpoint.
  Future<void> reconcileInterruptedSession({
    required String occurrenceId,
    required MovementTaskConfiguration config,
  }) async {
    if (!await _isOccurrenceEligible(occurrenceId)) {
      AppLogger.instance.info(
        'Rejected reconcileInterruptedSession for $occurrenceId: completed, overridden, expired, or wrong date.',
      );
      await _invalidateIneligibleSession(occurrenceId);
      return;
    }

    final isAvailable = await _sensorService.isStepCounterAvailable();
    if (!isAvailable) {
      state = AsyncData(
        MovementTrackingState(
          occurrenceId: occurrenceId,
          config: config,
          status: MovementSessionStatus.sensorUnavailable,
          targetSteps: config.targetSteps,
          isSensorAvailable: false,
          errorMessage:
              'Step counter sensor unavailable for session reconciliation.',
        ),
      );
      return;
    }

    // Retrieve last saved checkpoint
    final checkpoint = await _sessionRepository.getCheckpoint(occurrenceId);
    final previousSteps = checkpoint?.accumulatedSteps ?? 0;

    await _sensorService.startTracking();
    final currentRaw = await _sensorService.getCurrentStepCount() ?? 0;

    _engine = const StepTrackerEngine().reconcileWithNewBaseline(
      newBaselineRawSteps: currentRaw,
      previousAccumulatedSteps: previousSteps,
    );

    _lastCheckpointSteps = previousSteps;
    _lastCheckpointTime = null;

    await _stepSubscription?.cancel();
    _stepSubscription = _sensorService.stepReadingsStream.listen(
      _onRawStepReading,
      onError: (dynamic error) => _onSensorError(error),
    );

    state = AsyncData(
      MovementTrackingState(
        occurrenceId: occurrenceId,
        config: config,
        status: MovementSessionStatus.tracking,
        accumulatedSteps: previousSteps,
        targetSteps: config.targetSteps,
        baselineRawSteps: currentRaw,
        lastRawSteps: currentRaw,
        sessionStartTime: checkpoint?.updatedAt ?? DateTime.now().toUtc(),
        isSensorAvailable: true,
      ),
    );
  }

  void _onSensorError(dynamic error) {
    final currentState = state.value;
    if (currentState == null) return;

    state = AsyncData(
      currentState.copyWith(
        status: MovementSessionStatus.sensorUnavailable,
        errorMessage: error.toString(),
      ),
    );
  }
}

/// Signature for validating whether a movement occurrence or task ID is actively eligible.
typedef MovementOccurrenceValidator = Future<bool> Function(
  String occurrenceId,
);

/// Validator provider linking movement tracking to full date, window, and status verification.
/// Returns null when backed by mock repositories in isolated unit tests.
final movementOccurrenceValidatorProvider = Provider<MovementOccurrenceValidator?>((
  ref,
) {
  final sessionRepo = ref.watch(movementSessionRepositoryProvider);
  if (sessionRepo is LocalMovementSessionRepositoryImpl) {
    final timeService = ref.watch(timeServiceProvider);
    return (String occurrenceId) {
      return LocalMovementSessionRepositoryImpl.isOccurrenceEligibleForMovement(
        sessionRepo.database,
        occurrenceId: occurrenceId,
        now: timeService.now(),
      );
    };
  }
  return null;
});

/// Riverpod provider exposing [MovementTrackingController].
final movementTrackingControllerProvider =
    AsyncNotifierProvider<MovementTrackingController, MovementTrackingState>(
      MovementTrackingController.new,
    );
