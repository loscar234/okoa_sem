import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/movement/data/movement_sensor_service.dart';
import 'package:mobile/features/movement/data/movement_session_repository_impl.dart';
import 'package:mobile/features/movement/domain/entities/movement_checkpoint.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
import 'package:mobile/features/movement/domain/repositories/movement_session_repository.dart';
import 'package:mobile/features/movement/presentation/controllers/movement_tracking_controller.dart';
import 'package:mobile/features/tasks/domain/entities/completion_record_entity.dart';

class MockMovementSensorService extends Mock implements MovementSensorService {}

class MockMovementSessionRepository extends Mock
    implements MovementSessionRepository {}

class FakeMovementCheckpoint extends Fake implements MovementCheckpoint {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(FakeMovementCheckpoint());
    registerFallbackValue(CompletionStatus.completed);
  });

  late MockMovementSensorService mockSensorService;
  late MockMovementSessionRepository mockSessionRepo;
  late StreamController<int> sensorStreamController;
  late ProviderContainer container;

  setUp(() {
    mockSensorService = MockMovementSensorService();
    mockSessionRepo = MockMovementSessionRepository();
    sensorStreamController = StreamController<int>.broadcast();

    when(() => mockSensorService.isStepCounterAvailable())
        .thenAnswer((_) async => true);
    when(() => mockSensorService.hasPermission()).thenAnswer((_) async => true);
    when(() => mockSensorService.startTracking()).thenAnswer((_) async => true);
    when(() => mockSensorService.stopTracking()).thenAnswer((_) async => true);
    when(() => mockSensorService.getCurrentStepCount())
        .thenAnswer((_) async => 1000);
    when(() => mockSensorService.stepReadingsStream)
        .thenAnswer((_) => sensorStreamController.stream);
    when(() => mockSensorService.movementStateStream)
        .thenAnswer((_) => const Stream.empty());
    when(() => mockSensorService.getMovementState())
        .thenAnswer((_) async => null);
    when(() => mockSensorService.acknowledgeMovementCompletion(any()))
        .thenAnswer((_) async => true);

    when(() => mockSessionRepo.saveCheckpoint(any())).thenAnswer((_) async {});
    when(() => mockSessionRepo.getCheckpoint(any()))
        .thenAnswer((_) async => null);
    when(() => mockSessionRepo.clearCheckpoint(any())).thenAnswer((_) async {});
    when(
      () => mockSessionRepo.recordCompletion(
        occurrenceId: any(named: 'occurrenceId'),
        isVerifiedBySystem: any(named: 'isVerifiedBySystem'),
        status: any(named: 'status'),
      ),
    ).thenAnswer((_) async {});

    container = ProviderContainer(
      overrides: [
        movementSensorServiceProvider.overrideWithValue(mockSensorService),
        movementSessionRepositoryProvider.overrideWithValue(mockSessionRepo),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await sensorStreamController.close();
  });

  group('Phase 9 — Task 5: Movement Lifecycle & Background Recovery Tests', () {
    test('a) Resuming the app after backgrounding correctly reconciles progress from SQLite checkpoints', () async {
      final controller = container.read(
        movementTrackingControllerProvider.notifier,
      );

      // 1. Start active session
      await controller.startSession(
        occurrenceId: 'occ-lifecycle-1',
        config: const MovementTaskConfiguration(targetSteps: 2000),
      );

      // 2. Initial baseline: 1000, then advance to 1080 (80 steps)
      sensorStreamController.add(1000);
      sensorStreamController.add(1080);
      await pumpEventQueue();

      var state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.tracking));
      expect(state.accumulatedSteps, equals(80));

      // 3. Mock stored checkpoint representing state prior to/during backgrounding
      final storedCheckpoint = MovementCheckpoint(
        occurrenceId: 'occ-lifecycle-1',
        accumulatedSteps: 80,
        baselineRawSteps: 1000,
        lastRawSteps: 1080,
        status: MovementSessionStatus.tracking,
        updatedAt: DateTime.now().toUtc(),
      );
      when(() => mockSessionRepo.getCheckpoint('occ-lifecycle-1'))
          .thenAnswer((_) async => storedCheckpoint);

      // 4. Simulate background step buffering in hardware:
      // Hardware counter advanced from 1080 to 1250 (170 additional steps taken in background)
      when(() => mockSensorService.getCurrentStepCount())
          .thenAnswer((_) async => 1250);

      // 5. Trigger app lifecycle transition: Inactive/Paused -> Resumed
      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();

      // 6. Verify reconciled state
      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.tracking));
      // Total steps = (1250 - 1000) = 250 steps
      expect(state.accumulatedSteps, equals(250));
      expect(state.remainingSteps, equals(1750));
      expect(state.isCounterResetDetected, isFalse);

      // Checkpoint persisted with reconciled steps
      verify(
        () => mockSessionRepo.saveCheckpoint(
          any(
            that: isA<MovementCheckpoint>()
                .having((c) => c.accumulatedSteps, 'accumulatedSteps', 250)
                .having(
                  (c) => c.status,
                  'status',
                  MovementSessionStatus.tracking,
                ),
          ),
        ),
      ).called(greaterThanOrEqualTo(1));
    });

    test('b) Simulating a device reboot (sensor counter dropping) triggers needsReconciliation and preserves verified history', () async {
      final controller = container.read(
        movementTrackingControllerProvider.notifier,
      );

      // 1. Start active session
      await controller.startSession(
        occurrenceId: 'occ-reboot-1',
        config: const MovementTaskConfiguration(targetSteps: 2000),
      );

      // 2. Establish baseline (5000) and accumulate 350 steps (5350)
      sensorStreamController.add(5000);
      sensorStreamController.add(5350);
      await pumpEventQueue();

      var state = container.read(movementTrackingControllerProvider).value!;
      expect(state.accumulatedSteps, equals(350));

      // 3. Mock stored checkpoint prior to reboot
      final preRebootCheckpoint = MovementCheckpoint(
        occurrenceId: 'occ-reboot-1',
        accumulatedSteps: 350,
        baselineRawSteps: 5000,
        lastRawSteps: 5350,
        status: MovementSessionStatus.tracking,
        updatedAt: DateTime.now().toUtc(),
      );
      when(() => mockSessionRepo.getCheckpoint('occ-reboot-1'))
          .thenAnswer((_) async => preRebootCheckpoint);

      // 4. Simulate device reboot: hardware sensor counter resets to 30 (< 5000 and < 5350)
      when(() => mockSensorService.getCurrentStepCount())
          .thenAnswer((_) async => 30);

      // 5. App resumes after reboot
      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();

      // 6. Verify needsReconciliation is triggered and steps are preserved without falsification
      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.needsReconciliation));
      expect(state.isCounterResetDetected, isTrue);
      expect(
        state.accumulatedSteps,
        equals(350),
      ); // No steps lost, no negative delta!
      expect(state.errorMessage, contains('reboot detected'));

      // Checkpoint written with needsReconciliation
      verify(
        () => mockSessionRepo.saveCheckpoint(
          any(
            that: isA<MovementCheckpoint>()
                .having((c) => c.accumulatedSteps, 'accumulatedSteps', 350)
                .having(
                  (c) => c.status,
                  'status',
                  MovementSessionStatus.needsReconciliation,
                ),
          ),
        ),
      ).called(greaterThanOrEqualTo(1));

      // 7. Test manual/user reconciliation: prompt to resume tracking
      await controller.reconcileSession(newBaselineRawSteps: 30);

      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.tracking));
      expect(state.accumulatedSteps, equals(350));
      expect(state.baselineRawSteps, equals(30));

      // 8. User walks 70 new steps after reboot (raw sensor advances from 30 to 100)
      sensorStreamController.add(100);
      await pumpEventQueue();

      state = container.read(movementTrackingControllerProvider).value!;
      // Total steps = 350 + (100 - 30) = 420
      expect(state.accumulatedSteps, equals(420));
    });

    test(
      'c) Bounded checkpoint writes prevent excessive database overhead',
      () async {
        final controller = container.read(
          movementTrackingControllerProvider.notifier,
        );

        await controller.startSession(
          occurrenceId: 'occ-battery-opt-1',
          config: const MovementTaskConfiguration(targetSteps: 2000),
        );

        // First baseline reading writes initial checkpoint
        sensorStreamController.add(1000);
        await pumpEventQueue();

        final initialWriteCount = controller.checkpointWriteCount;
        expect(initialWriteCount, equals(1));

        // Stream 7 small micro-events with step deltas < 10 (1001, 1002, 1003, ..., 1007)
        for (var step = 1001; step <= 1007; step++) {
          sensorStreamController.add(step);
          await pumpEventQueue();
        }

        // Bounded optimization check:
        // State accumulates steps in real-time for presentation responsiveness
        var state = container.read(movementTrackingControllerProvider).value!;
        expect(state.accumulatedSteps, equals(7));

        // BUT SQLite writes are bounded: NO additional writes occurred for small micro-steps!
        expect(controller.checkpointWriteCount, equals(initialWriteCount));

        // When delta reaches >= 10 steps (e.g. 1012 -> delta = 12 >= 10)
        sensorStreamController.add(1012);
        await pumpEventQueue();

        state = container.read(movementTrackingControllerProvider).value!;
        expect(state.accumulatedSteps, equals(12));

        // Now exactly ONE bounded write is executed
        expect(controller.checkpointWriteCount, equals(initialWriteCount + 1));

        // Pausing forces a checkpoint write regardless of delta
        await controller.pauseSession();
        expect(controller.checkpointWriteCount, equals(initialWriteCount + 2));
      },
    );

    test('d) Sensor counter drop while paused triggers needsReconciliation upon resuming', () async {
      final controller = container.read(
        movementTrackingControllerProvider.notifier,
      );

      await controller.startSession(
        occurrenceId: 'occ-paused-reboot-1',
        config: const MovementTaskConfiguration(targetSteps: 2000),
      );

      // Establish 150 steps (1000 -> 1150)
      sensorStreamController.add(1000);
      sensorStreamController.add(1150);
      await pumpEventQueue();

      await controller.pauseSession();
      var state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.paused));
      expect(state.accumulatedSteps, equals(150));

      // While paused, hardware reboots: sensor drops to 10 (< 1150)
      when(() => mockSensorService.getCurrentStepCount())
          .thenAnswer((_) async => 10);

      // Resume session
      await controller.resumeSession();

      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.needsReconciliation));
      expect(state.isCounterResetDetected, isTrue);
      expect(state.accumulatedSteps, equals(150));
    });
  });
}
