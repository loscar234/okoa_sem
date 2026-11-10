import 'dart:async';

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
    await sensorStreamController.close();
    container.dispose();
  });

  group('MovementTrackingController Tests', () {
    test('Initializes with default notStarted state', () async {
      final state = await container.read(
        movementTrackingControllerProvider.future,
      );
      expect(state.status, equals(MovementSessionStatus.notStarted));
      expect(state.accumulatedSteps, equals(0));
    });

    test(
      'startSession verifies sensor availability and transitions to ready',
      () async {
        final controller = container.read(
          movementTrackingControllerProvider.notifier,
        );

        await controller.startSession(
          occurrenceId: 'occ-1',
          config: const MovementTaskConfiguration(targetSteps: 1000),
        );

        final state = container.read(movementTrackingControllerProvider).value!;
        expect(state.status, equals(MovementSessionStatus.ready));
        expect(state.occurrenceId, equals('occ-1'));
        expect(state.targetSteps, equals(1000));
        verify(() => mockSensorService.startTracking()).called(1);
      },
    );

    test(
      'Handles missing sensor by transitioning to sensorUnavailable',
      () async {
        when(() => mockSensorService.isStepCounterAvailable())
            .thenAnswer((_) async => false);

        final controller = container.read(
          movementTrackingControllerProvider.notifier,
        );

        await controller.startSession(
          occurrenceId: 'occ-1',
          config: const MovementTaskConfiguration(targetSteps: 1000),
        );

        final state = container.read(movementTrackingControllerProvider).value!;
        expect(state.status, equals(MovementSessionStatus.sensorUnavailable));
        expect(state.isSensorAvailable, isFalse);
        verifyNever(() => mockSensorService.startTracking());
      },
    );

    test(
      'Handles denied permission by transitioning to sensorUnavailable',
      () async {
        when(() => mockSensorService.hasPermission())
            .thenAnswer((_) async => false);

        final controller = container.read(
          movementTrackingControllerProvider.notifier,
        );

        await controller.startSession(
          occurrenceId: 'occ-1',
          config: const MovementTaskConfiguration(targetSteps: 1000),
        );

        final state = container.read(movementTrackingControllerProvider).value!;
        expect(state.status, equals(MovementSessionStatus.sensorUnavailable));
        expect(state.isSensorAvailable, isTrue);
        expect(state.errorMessage, contains('Activity recognition permission'));
        verifyNever(() => mockSensorService.startTracking());
      },
    );

    test('Streams raw readings, accumulates steps, and saves progressive checkpoints', () async {
      final controller = container.read(
        movementTrackingControllerProvider.notifier,
      );

      await controller.startSession(
        occurrenceId: 'occ-1',
        config: const MovementTaskConfiguration(targetSteps: 1000),
      );

      // First reading establishes baseline (12000)
      sensorStreamController.add(12000);
      await pumpEventQueue();

      var state = container.read(movementTrackingControllerProvider).value!;
      expect(state.baselineRawSteps, equals(12000));
      expect(state.accumulatedSteps, equals(0));

      // Second reading accumulates 150 steps
      sensorStreamController.add(12150);
      await pumpEventQueue();

      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.tracking));
      expect(state.accumulatedSteps, equals(150));
      expect(state.remainingSteps, equals(850));
      expect(state.progressFraction, closeTo(0.15, 0.001));

      // Checkpoint was saved
      verify(() => mockSessionRepo.saveCheckpoint(any()))
          .called(greaterThanOrEqualTo(1));
    });

    test('Reaching target steps automatically triggers completion and writes verified record', () async {
      final controller = container.read(
        movementTrackingControllerProvider.notifier,
      );

      await controller.startSession(
        occurrenceId: 'occ-completion-1',
        config: const MovementTaskConfiguration(
          targetSteps: 500,
          allowEarlyCompletion: true,
        ),
      );

      // Baseline: 10000
      sensorStreamController.add(10000);
      await pumpEventQueue();

      // Goal reached: 10550 (550 steps)
      sensorStreamController.add(10550);
      await pumpEventQueue();

      final state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.completed));
      expect(state.accumulatedSteps, equals(550));

      // Verified record written to SQLite
      verify(
        () => mockSessionRepo.recordCompletion(
          occurrenceId: 'occ-completion-1',
          isVerifiedBySystem: true,
          status: CompletionStatus.completed,
        ),
      ).called(1);

      // Checkpoint cleared
      verify(() => mockSessionRepo.clearCheckpoint('occ-completion-1'))
          .called(1);
      // Hardware released
      verify(() => mockSensorService.stopTracking()).called(1);
    });

    test('Detects counter reset or device reboot and transitions to needsReconciliation', () async {
      final controller = container.read(
        movementTrackingControllerProvider.notifier,
      );

      await controller.startSession(
        occurrenceId: 'occ-reboot-1',
        config: const MovementTaskConfiguration(targetSteps: 1000),
      );

      // Baseline: 5000, Progress: 5200 (200 steps)
      sensorStreamController.add(5000);
      sensorStreamController.add(5200);
      await pumpEventQueue();

      var state = container.read(movementTrackingControllerProvider).value!;
      expect(state.accumulatedSteps, equals(200));

      // Sensor resets to 50
      sensorStreamController.add(50);
      await pumpEventQueue();

      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.needsReconciliation));
      expect(state.isCounterResetDetected, isTrue);
      // Safeguard: no negative steps
      expect(state.accumulatedSteps, equals(200));
    });

    test('Pauses and resumes tracking without losing progress', () async {
      final controller = container.read(
        movementTrackingControllerProvider.notifier,
      );

      await controller.startSession(
        occurrenceId: 'occ-pause-1',
        config: const MovementTaskConfiguration(targetSteps: 1000),
      );

      sensorStreamController.add(1000);
      sensorStreamController.add(1300); // 300 steps
      await pumpEventQueue();

      // Pause session
      await controller.pauseSession();
      var state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.paused));
      expect(state.accumulatedSteps, equals(300));

      // Stream events while paused are ignored
      sensorStreamController.add(1400);
      await pumpEventQueue();
      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.accumulatedSteps, equals(300));

      // Resume session
      when(() => mockSensorService.getCurrentStepCount())
          .thenAnswer((_) async => 1400);
      await controller.resumeSession();

      state = container.read(movementTrackingControllerProvider).value!;
      expect(state.status, equals(MovementSessionStatus.tracking));
    });

    test(
      'reconcileInterruptedSession restores progress from SQLite checkpoint',
      () async {
        final checkpoint = MovementCheckpoint(
          occurrenceId: 'occ-reconcile-1',
          accumulatedSteps: 450,
          baselineRawSteps: 1000,
          lastRawSteps: 1450,
          status: MovementSessionStatus.interrupted,
          updatedAt: DateTime.now().toUtc(),
        );

        when(() => mockSessionRepo.getCheckpoint('occ-reconcile-1'))
            .thenAnswer((_) async => checkpoint);
        when(() => mockSensorService.getCurrentStepCount())
            .thenAnswer((_) async => 100);

        final controller = container.read(
          movementTrackingControllerProvider.notifier,
        );

        await controller.reconcileInterruptedSession(
          occurrenceId: 'occ-reconcile-1',
          config: const MovementTaskConfiguration(targetSteps: 1000),
        );

        var state = container.read(movementTrackingControllerProvider).value!;
        expect(state.status, equals(MovementSessionStatus.tracking));
        expect(state.accumulatedSteps, equals(450));

        // User continues walking after reboot: sensor goes from 100 to 200 (100 new steps)
        sensorStreamController.add(200);
        await pumpEventQueue();

        state = container.read(movementTrackingControllerProvider).value!;
        // Total = 450 + (200 - 100) = 550
        expect(state.accumulatedSteps, equals(550));
      },
    );
  });
}
