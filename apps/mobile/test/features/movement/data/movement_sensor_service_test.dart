import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/movement/data/movement_sensor_service.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.okoasem/movement_sensor_test');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('MethodChannelMovementSensorService & NativeSnapshot Tests', () {
    test('parses MovementNativeStateSnapshot including multi-occurrence fields and completion set', () {
      final snap = MovementNativeStateSnapshot.fromMap({
        'occurrenceId': 'occ-1',
        'taskId': 'task-1',
        'taskTitle': 'Campus Walk',
        'accumulatedSteps': 1245,
        'targetSteps': 3000,
        'activityStatus': 'moving',
        'taskProgressStatus': 'inProgress',
        'isMoving': true,
        'leaseRemainingMs': 18500,
        'movementLeaseUntil': 1700000018500,
        'sensorAvailable': true,
        'bootSessionId': 'boot_42',
        'recentStepsInWindow': 16,
        'stepsNeededToVerify': 0,
        'pendingCompletedOccurrenceId': 'occ-done',
        'pendingCompletedOccurrenceIds': ['occ-done'],
        'completedOccurrenceIds': ['occ-done'],
        'occurrences': [
          {'occurrenceId': 'occ-1', 'accumulatedSteps': 1245},
          {'occurrenceId': 'occ-done', 'accumulatedSteps': 500},
        ],
      });

      expect(snap.occurrenceId, equals('occ-1'));
      expect(snap.accumulatedSteps, equals(1245));
      expect(snap.targetSteps, equals(3000));
      expect(snap.activityStatus, equals(MovementActivityStatus.moving));
      expect(
        snap.taskProgressStatus,
        equals(MovementTaskProgressStatus.inProgress),
      );
      expect(snap.isMoving, isTrue);
      expect(snap.leaseRemainingMs, equals(18500));
      expect(snap.pendingCompletedOccurrenceIds, equals({'occ-done'}));
      expect(snap.completedOccurrenceIds, equals({'occ-done'}));
      expect(snap.occurrenceSteps['occ-1'], equals(1245));
      expect(snap.occurrenceSteps['occ-done'], equals(500));
    });

    test('getMovementState and acknowledgeMovementCompletion invoke native platform channel safely', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if (call.method == 'getMovementState') {
              return {
                'occurrenceId': 'occ-native',
                'accumulatedSteps': 300,
                'targetSteps': 1500,
                'activityStatus': 'verifying',
                'taskProgressStatus': 'inProgress',
                'isMoving': false,
                'recentStepsInWindow': 7,
                'stepsNeededToVerify': 5,
                'sensorAvailable': true,
              };
            }
            if (call.method == 'acknowledgeMovementCompletion') {
              return true;
            }
            return null;
          });

      final service = MethodChannelMovementSensorService(
        methodChannel: channel,
      );
      final snap = await service.getMovementState();

      expect(snap, isNotNull);
      expect(snap!.occurrenceId, equals('occ-native'));
      expect(snap.activityStatus, equals(MovementActivityStatus.verifying));
      expect(snap.stepsNeededToVerify, equals(5));

      final ack = await service.acknowledgeMovementCompletion('occ-native');
      expect(ack, isTrue);
      expect(calls.map((c) => c.method).toList(), [
        'getMovementState',
        'acknowledgeMovementCompletion',
      ]);
      expect(calls[1].arguments, {'occurrenceId': 'occ-native'});
    });
  });
}
