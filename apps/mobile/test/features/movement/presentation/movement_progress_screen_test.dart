import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
import 'package:mobile/features/movement/presentation/controllers/movement_tracking_controller.dart';
import 'package:mobile/features/movement/presentation/controllers/movement_tracking_state.dart';
import 'package:mobile/features/movement/presentation/screens/movement_progress_screen.dart';
import 'package:mobile/features/movement/presentation/widgets/movement_recovery_widget.dart';

class FakeMovementTrackingController extends MovementTrackingController {
  final MovementTrackingState _fixedState;
  bool startSessionCalled = false;
  bool pauseSessionCalled = false;
  bool resumeSessionCalled = false;
  bool stopSessionCalled = false;
  bool reconcileSessionCalled = false;

  FakeMovementTrackingController(this._fixedState);

  @override
  Future<MovementTrackingState> build() async => _fixedState;

  @override
  Future<void> startSession({
    required String occurrenceId,
    required MovementTaskConfiguration config,
  }) async {
    startSessionCalled = true;
  }

  @override
  Future<void> pauseSession() async {
    pauseSessionCalled = true;
  }

  @override
  Future<void> resumeSession() async {
    resumeSessionCalled = true;
  }

  @override
  Future<void> stopSession() async {
    stopSessionCalled = true;
  }

  @override
  Future<void> reconcileSession({int? newBaselineRawSteps}) async {
    reconcileSessionCalled = true;
  }
}

Widget createTestWidget({
  required MovementTrackingState state,
  FakeMovementTrackingController? controller,
  String? occurrenceId,
  String? taskTitle,
  String? scheduleWindow,
}) {
  final testController = controller ?? FakeMovementTrackingController(state);

  return ProviderScope(
    overrides: [
      movementTrackingControllerProvider.overrideWith(() => testController),
    ],
    child: MaterialApp(
      home: MovementProgressScreen(
        occurrenceId: occurrenceId,
        taskTitle: taskTitle,
        scheduleWindow: scheduleWindow,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 9 — Task 6: Movement Progress and Recovery UI Tests', () {
    testWidgets(
      'a) Renders active step counts, progress ring, and tracking controls during active tracking',
      (tester) async {
        const state = MovementTrackingState(
          occurrenceId: 'occ-track-1',
          status: MovementSessionStatus.tracking,
          accumulatedSteps: 1250,
          targetSteps: 2000,
          config: MovementTaskConfiguration(targetSteps: 2000),
        );

        final controller = FakeMovementTrackingController(state);

        await tester.pumpWidget(
          createTestWidget(
            state: state,
            controller: controller,
            taskTitle: 'Afternoon Campus Walk',
            scheduleWindow: 'Today • 14:00 - 15:00',
          ),
        );
        await tester.pumpAndSettle();

        // 1. Task Card Details
        expect(find.text('Afternoon Campus Walk'), findsOneWidget);
        expect(find.text('Today • 14:00 - 15:00'), findsOneWidget);
        expect(find.text('Target: 2000 steps'), findsOneWidget);

        // 2. Canonical Status Banner & Indicator
        expect(find.text('Tracking movement'), findsWidgets);

        // 3. Step Count & Progress Indicator
        expect(find.text('1250'), findsOneWidget);
        expect(find.text('of 2000 steps'), findsOneWidget);
        expect(find.text('62% COMPLETED'), findsOneWidget);
        expect(find.text('750 steps remaining to goal'), findsOneWidget);

        // 4. Action Controls: Pause & Stop
        expect(find.byKey(const Key('pause_movement_button')), findsOneWidget);
        expect(find.byKey(const Key('stop_movement_button')), findsOneWidget);

        // 5. Tap Pause
        await tester.tap(find.byKey(const Key('pause_movement_button')));
        await tester.pump();
        expect(controller.pauseSessionCalled, isTrue);

        // 6. Tap Stop
        await tester.tap(find.byKey(const Key('stop_movement_button')));
        await tester.pump();
        expect(controller.stopSessionCalled, isTrue);
      },
    );

    testWidgets(
      'b) Renders paused state with canonical message and Resume button',
      (tester) async {
        const state = MovementTrackingState(
          occurrenceId: 'occ-pause-1',
          status: MovementSessionStatus.paused,
          accumulatedSteps: 800,
          targetSteps: 2000,
        );

        final controller = FakeMovementTrackingController(state);

        await tester.pumpWidget(
          createTestWidget(state: state, controller: controller),
        );
        await tester.pumpAndSettle();

        // Canonical Status
        expect(find.text('Tracking paused'), findsWidgets);
        expect(find.text('800'), findsOneWidget);
        expect(find.byKey(const Key('resume_movement_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('resume_movement_button')));
        await tester.pump();
        expect(controller.resumeSessionCalled, isTrue);
      },
    );

    testWidgets('c) Renders completed state with verified celebration banner', (
      tester,
    ) async {
      const state = MovementTrackingState(
        occurrenceId: 'occ-complete-1',
        status: MovementSessionStatus.completed,
        accumulatedSteps: 2050,
        targetSteps: 2000,
      );

      await tester.pumpWidget(createTestWidget(state: state));
      await tester.pumpAndSettle();

      // Canonical status
      expect(find.text('Goal completed'), findsWidgets);
      expect(find.text('100% COMPLETED'), findsOneWidget);
      expect(find.text('Movement Goal Verified & Recorded'), findsOneWidget);
    });

    testWidgets(
      'd) Renders sensor recovery widget with honest guidance when sensor is unavailable',
      (tester) async {
        const state = MovementTrackingState(
          occurrenceId: 'occ-sensor-err-1',
          status: MovementSessionStatus.sensorUnavailable,
          accumulatedSteps: 400,
          targetSteps: 2000,
          errorMessage: 'Step counter sensor missing on device.',
        );

        final controller = FakeMovementTrackingController(state);

        await tester.pumpWidget(
          createTestWidget(state: state, controller: controller),
        );
        await tester.pumpAndSettle();

        // Canonical status
        expect(find.text('Sensor unavailable'), findsWidgets);

        // Fallback display instead of fabricated percentage
        expect(find.text('PROGRESS UNCERTAIN'), findsOneWidget);
        expect(find.text('400 steps saved'), findsOneWidget);

        // Recovery widget guidance
        expect(find.byType(MovementRecoveryWidget), findsOneWidget);
        expect(find.text('Sensor Capability Required'), findsOneWidget);
        expect(
          find.text('ACTIVITY RECOGNITION / STEP COUNTER'),
          findsOneWidget,
        );
        expect(
          find.text(
            'OKOA SEM requires hardware step counter access and Activity Recognition permission to objectively verify walking progress and reward completion.',
          ),
          findsOneWidget,
        );
        expect(
          find.text('Detail: Step counter sensor missing on device.'),
          findsOneWidget,
        );

        // Action button
        final requestBtnFinder = find.byKey(
          const Key('request_sensor_permission_button'),
        );
        expect(requestBtnFinder, findsOneWidget);
        await tester.ensureVisible(requestBtnFinder);
        await tester.tap(requestBtnFinder);
        await tester.pump();
        expect(controller.startSessionCalled, isTrue);
      },
    );

    testWidgets(
      'e) Renders reconciliation notice when reboot/counter drop occurs and allows user to reconcile',
      (tester) async {
        const state = MovementTrackingState(
          occurrenceId: 'occ-reboot-ui-1',
          status: MovementSessionStatus.needsReconciliation,
          accumulatedSteps: 650,
          targetSteps: 2000,
          isCounterResetDetected: true,
          errorMessage:
              'Step counter reset or device reboot detected upon resuming.',
        );

        final controller = FakeMovementTrackingController(state);

        await tester.pumpWidget(
          createTestWidget(state: state, controller: controller),
        );
        await tester.pumpAndSettle();

        // Canonical status
        expect(find.text('Progress uncertain'), findsWidgets);
        expect(find.text('PROGRESS UNCERTAIN'), findsWidgets);
        expect(find.text('650 steps saved'), findsOneWidget);

        // Recovery Widget
        expect(find.byType(MovementRecoveryWidget), findsOneWidget);
        expect(find.text('Progress Reconciliation Required'), findsOneWidget);
        expect(find.text('COUNTER RESET / DEVICE REBOOT'), findsOneWidget);

        final reconcileBtnFinder = find.byKey(
          const Key('reconcile_movement_button'),
        );
        expect(reconcileBtnFinder, findsOneWidget);

        // Tap Reconcile
        await tester.ensureVisible(reconcileBtnFinder);
        await tester.tap(reconcileBtnFinder);
        await tester.pump();
        expect(controller.reconcileSessionCalled, isTrue);
      },
    );

    testWidgets(
      'f) Renders ready/notStarted state with Start Tracking button',
      (tester) async {
        const state = MovementTrackingState(
          status: MovementSessionStatus.ready,
          targetSteps: 2000,
        );

        final controller = FakeMovementTrackingController(state);

        await tester.pumpWidget(
          createTestWidget(state: state, controller: controller),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ready to start'), findsWidgets);
        final startBtnFinder = find.byKey(const Key('start_movement_button'));
        expect(startBtnFinder, findsOneWidget);

        await tester.ensureVisible(startBtnFinder);
        await tester.tap(startBtnFinder);
        await tester.pump();
        expect(controller.startSessionCalled, isTrue);
      },
    );
  });
}
