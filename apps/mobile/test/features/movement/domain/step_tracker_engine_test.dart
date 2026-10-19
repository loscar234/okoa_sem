import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/domain/services/step_tracker_engine.dart';

void main() {
  group('StepTrackerEngine Unit Tests', () {
    test('Initializes baseline on first incoming raw reading with 0 accumulated steps', () {
      const engine = StepTrackerEngine();
      expect(
        engine.currentSnapshot.status,
        equals(MovementSessionStatus.notStarted),
      );
      expect(engine.currentSnapshot.baselineRawSteps, isNull);

      final tracking = engine.processRawReading(12450);
      expect(
        tracking.currentSnapshot.status,
        equals(MovementSessionStatus.tracking),
      );
      expect(tracking.currentSnapshot.baselineRawSteps, equals(12450));
      expect(tracking.currentSnapshot.lastRawSteps, equals(12450));
      expect(tracking.currentSnapshot.accumulatedSessionSteps, equals(0));
      expect(tracking.currentSnapshot.isCounterResetDetected, isFalse);
    });

    test('Calculates delta steps correctly from raw baseline offsets (Delta = 12730 - 12450 = 280)', () {
      final engine = const StepTrackerEngine()
          .processRawReading(12450)
          .processRawReading(12550)
          .processRawReading(12730);

      expect(engine.currentSnapshot.baselineRawSteps, equals(12450));
      expect(engine.currentSnapshot.lastRawSteps, equals(12730));
      expect(engine.currentSnapshot.accumulatedSessionSteps, equals(280));
      expect(
        engine.currentSnapshot.status,
        equals(MovementSessionStatus.tracking),
      );
      expect(engine.currentSnapshot.isCounterResetDetected, isFalse);
    });

    test('Detects device reboot or counter reset when reading drops below baseline', () {
      final engine = const StepTrackerEngine()
          .processRawReading(1000)
          .processRawReading(1200);

      expect(engine.currentSnapshot.accumulatedSessionSteps, equals(200));

      // Device reboots; sensor resets to 50
      final rebootedEngine = engine.processRawReading(50);

      expect(rebootedEngine.currentSnapshot.isCounterResetDetected, isTrue);
      expect(
        rebootedEngine.currentSnapshot.status,
        equals(MovementSessionStatus.needsReconciliation),
      );
      // Ensures no negative steps or false arithmetic
      expect(
        rebootedEngine.currentSnapshot.accumulatedSessionSteps,
        equals(200),
      );
    });

    test('Detects counter decrement when current reading drops below previous reading', () {
      final engine = const StepTrackerEngine()
          .processRawReading(5000)
          .processRawReading(5200);

      // Decrement anomaly (e.g. 5200 -> 5150)
      final anomalousEngine = engine.processRawReading(5150);

      expect(anomalousEngine.currentSnapshot.isCounterResetDetected, isTrue);
      expect(
        anomalousEngine.currentSnapshot.status,
        equals(MovementSessionStatus.needsReconciliation),
      );
    });

    test('Reconciles cleanly with a new baseline carrying over prior verified steps', () {
      // 1. Initial tracking up to 280 steps
      final initialEngine = const StepTrackerEngine()
          .processRawReading(12450)
          .processRawReading(12730);
      expect(
        initialEngine.currentSnapshot.accumulatedSessionSteps,
        equals(280),
      );

      // 2. Reboot happens; new raw sensor reading is 40
      final reconciledEngine = initialEngine.reconcileWithNewBaseline(
        newBaselineRawSteps: 40,
        previousAccumulatedSteps: 280,
      );

      expect(reconciledEngine.currentSnapshot.baselineRawSteps, equals(40));
      expect(reconciledEngine.currentSnapshot.lastRawSteps, equals(40));
      expect(
        reconciledEngine.currentSnapshot.accumulatedSessionSteps,
        equals(280),
      );
      expect(reconciledEngine.currentSnapshot.isCounterResetDetected, isFalse);
      expect(
        reconciledEngine.currentSnapshot.status,
        equals(MovementSessionStatus.tracking),
      );

      // 3. User takes another 110 steps (sensor reaches 150)
      final continuedEngine = reconciledEngine.processRawReading(150);
      // Total steps = 280 + (150 - 40) = 390
      expect(
        continuedEngine.currentSnapshot.accumulatedSessionSteps,
        equals(390),
      );
      expect(continuedEngine.currentSnapshot.lastRawSteps, equals(150));
    });

    test('Pauses and resumes tracking without losing progress', () {
      final runningEngine = const StepTrackerEngine()
          .processRawReading(1000)
          .processRawReading(1350); // 350 steps

      final pausedEngine = runningEngine.pause();
      expect(
        pausedEngine.currentSnapshot.status,
        equals(MovementSessionStatus.paused),
      );
      expect(pausedEngine.currentSnapshot.accumulatedSessionSteps, equals(350));

      // Resume from paused state at sensor reading 1500
      final resumedEngine = pausedEngine.resume(1500);
      expect(
        resumedEngine.currentSnapshot.status,
        equals(MovementSessionStatus.tracking),
      );
      expect(
        resumedEngine.currentSnapshot.accumulatedSessionSteps,
        equals(350),
      );

      // Take another 50 steps (reading 1550)
      final progressEngine = resumedEngine.processRawReading(1550);
      expect(
        progressEngine.currentSnapshot.accumulatedSessionSteps,
        equals(400),
      );
    });

    test('Evaluates isTargetReached accurately against target steps', () {
      final engine = const StepTrackerEngine()
          .processRawReading(1000)
          .processRawReading(1499); // 499 steps

      expect(engine.isTargetReached(500), isFalse);

      final reachedEngine = engine.processRawReading(1500); // 500 steps
      expect(reachedEngine.isTargetReached(500), isTrue);

      final exceededEngine = reachedEngine.processRawReading(1800); // 800 steps
      expect(exceededEngine.isTargetReached(500), isTrue);
    });

    test('Handles negative raw reading by flagging sensorUnavailable', () {
      final engine = const StepTrackerEngine().processRawReading(-1);

      expect(
        engine.currentSnapshot.status,
        equals(MovementSessionStatus.sensorUnavailable),
      );
      expect(engine.currentSnapshot.isCounterResetDetected, isTrue);
    });

    test('Transitions to completed and missed lifecycle states cleanly', () {
      final engine = const StepTrackerEngine()
          .processRawReading(2000)
          .processRawReading(4000);

      final completed = engine.markCompleted();
      expect(
        completed.currentSnapshot.status,
        equals(MovementSessionStatus.completed),
      );
      expect(completed.currentSnapshot.status.isTerminal, isTrue);

      final missed = engine.markMissed();
      expect(
        missed.currentSnapshot.status,
        equals(MovementSessionStatus.missed),
      );
      expect(missed.currentSnapshot.status.isTerminal, isTrue);
    });
  });
}
