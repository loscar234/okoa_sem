import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/services/enforcement_policy_engine.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';

void main() {
  group('MovementSessionStatus Enum Tests', () {
    test('Contains exactly the 9 defined session lifecycle states', () {
      expect(MovementSessionStatus.values.length, equals(9));
      expect(
        MovementSessionStatus.values,
        containsAll([
          MovementSessionStatus.notStarted,
          MovementSessionStatus.ready,
          MovementSessionStatus.tracking,
          MovementSessionStatus.paused,
          MovementSessionStatus.completed,
          MovementSessionStatus.missed,
          MovementSessionStatus.interrupted,
          MovementSessionStatus.sensorUnavailable,
          MovementSessionStatus.needsReconciliation,
        ]),
      );
    });

    test(
      'fromString safely resolves known names and falls back to notStarted',
      () {
        expect(
          MovementSessionStatus.fromString('tracking'),
          equals(MovementSessionStatus.tracking),
        );
        expect(
          MovementSessionStatus.fromString('COMPLETED'),
          equals(MovementSessionStatus.completed),
        );
        expect(
          MovementSessionStatus.fromString('sensorUnavailable'),
          equals(MovementSessionStatus.sensorUnavailable),
        );
        expect(
          MovementSessionStatus.fromString('unknown_state'),
          equals(MovementSessionStatus.notStarted),
        );
      },
    );

    test('isActivelyTracking is true exclusively for tracking state', () {
      expect(MovementSessionStatus.tracking.isActivelyTracking, isTrue);
      expect(MovementSessionStatus.ready.isActivelyTracking, isFalse);
      expect(MovementSessionStatus.paused.isActivelyTracking, isFalse);
      expect(MovementSessionStatus.completed.isActivelyTracking, isFalse);
    });

    test('isTerminal is true exclusively for completed and missed', () {
      expect(MovementSessionStatus.completed.isTerminal, isTrue);
      expect(MovementSessionStatus.missed.isTerminal, isTrue);
      expect(MovementSessionStatus.tracking.isTerminal, isFalse);
      expect(MovementSessionStatus.interrupted.isTerminal, isFalse);
      expect(MovementSessionStatus.sensorUnavailable.isTerminal, isFalse);
    });

    test('canTrack reports true for trackable and resumable states', () {
      expect(MovementSessionStatus.ready.canTrack, isTrue);
      expect(MovementSessionStatus.paused.canTrack, isTrue);
      expect(MovementSessionStatus.interrupted.canTrack, isTrue);
      expect(MovementSessionStatus.needsReconciliation.canTrack, isTrue);
      expect(MovementSessionStatus.completed.canTrack, isFalse);
      expect(MovementSessionStatus.notStarted.canTrack, isFalse);
    });
  });

  group('MovementTaskConfiguration Entity Tests', () {
    test('Initializes with standard default parameters', () {
      const config = MovementTaskConfiguration();
      expect(config.targetSteps, equals(2000));
      expect(config.minimumQualifyingDurationMinutes, equals(0));
      expect(config.allowEarlyCompletion, isTrue);
    });

    test('Rejects invalid parameters via assertions', () {
      expect(
        () => MovementTaskConfiguration(targetSteps: 0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => MovementTaskConfiguration(targetSteps: -100),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => MovementTaskConfiguration(minimumQualifyingDurationMinutes: -5),
        throwsA(isA<AssertionError>()),
      );
    });

    test('Serializes to map and deserializes accurately', () {
      const original = MovementTaskConfiguration(
        targetSteps: 3500,
        minimumQualifyingDurationMinutes: 20,
        allowEarlyCompletion: false,
      );

      final map = original.toMap();
      expect(map['targetSteps'], equals(3500));
      expect(map['minimumQualifyingDurationMinutes'], equals(20));
      expect(map['allowEarlyCompletion'], isFalse);

      final reconstructed = MovementTaskConfiguration.fromMap(map);
      expect(reconstructed, equals(original));
    });

    test('Serializes to JSON and parses back accurately', () {
      const original = MovementTaskConfiguration(
        targetSteps: 5000,
        minimumQualifyingDurationMinutes: 30,
        allowEarlyCompletion: true,
      );

      final jsonString = original.toJson();
      final parsed = MovementTaskConfiguration.fromJson(jsonString);
      expect(parsed, equals(original));
    });

    test('copyWith updates specified fields only', () {
      const config = MovementTaskConfiguration(targetSteps: 1000);
      final updated = config.copyWith(targetSteps: 2500);

      expect(updated.targetSteps, equals(2500));
      expect(updated.minimumQualifyingDurationMinutes, equals(0));
      expect(updated.allowEarlyCompletion, isTrue);
    });

    test('Evaluates step-target completion deterministically', () {
      const config = MovementTaskConfiguration(
        targetSteps: 2000,
        minimumQualifyingDurationMinutes: 10,
        allowEarlyCompletion: true,
      );

      // Incomplete: not enough steps, not enough time
      expect(
        config.isTargetSatisfied(currentSteps: 1500, elapsedMinutes: 5),
        isFalse,
      );

      // Incomplete: enough steps, but minimum duration not reached
      expect(
        config.isTargetSatisfied(currentSteps: 2500, elapsedMinutes: 8),
        isFalse,
      );

      // Incomplete: enough time, but steps not reached
      expect(
        config.isTargetSatisfied(currentSteps: 1800, elapsedMinutes: 15),
        isFalse,
      );

      // Complete: both steps and qualifying duration satisfied
      expect(
        config.isTargetSatisfied(currentSteps: 2000, elapsedMinutes: 10),
        isTrue,
      );
      expect(
        config.isTargetSatisfied(currentSteps: 3200, elapsedMinutes: 25),
        isTrue,
      );
    });

    test(
      'Standard pure step-target task completes as soon as steps are reached',
      () {
        const pureStepConfig = MovementTaskConfiguration(
          targetSteps: 1500,
          minimumQualifyingDurationMinutes: 0,
          allowEarlyCompletion: true,
        );

        expect(pureStepConfig.isTargetSatisfied(currentSteps: 1499), isFalse);
        expect(pureStepConfig.isTargetSatisfied(currentSteps: 1500), isTrue);
        expect(pureStepConfig.isTargetSatisfied(currentSteps: 3000), isTrue);
      },
    );
  });

  group('Delta-Step Accumulation Math Tests', () {
    test('Calculates delta steps correctly against baseline', () {
      const baselineSensorSteps = 12450;
      const currentSensorSteps = 14650;

      const deltaSteps = currentSensorSteps - baselineSensorSteps;
      expect(deltaSteps, equals(2200));

      const config = MovementTaskConfiguration(targetSteps: 2000);
      expect(deltaSteps >= config.targetSteps, isTrue);
    });

    test('Zero delta steps when current equals baseline', () {
      const baselineSensorSteps = 10000;
      const currentSensorSteps = 10000;

      const deltaSteps = currentSensorSteps - baselineSensorSteps;
      expect(deltaSteps, equals(0));

      const config = MovementTaskConfiguration(targetSteps: 1000);
      expect(deltaSteps >= config.targetSteps, isFalse);
    });
  });

  group('TaskEntity & EnforcementPolicyEngine Isolation Tests', () {
    test(
      'TaskEntity supports movementConfig and serializes/deserializes safely',
      () {
        final now = DateTime.now().toUtc();
        const movementConfig = MovementTaskConfiguration(
          targetSteps: 4000,
          minimumQualifyingDurationMinutes: 15,
        );

        final task = TaskEntity(
          id: 'move-task-1',
          title: 'Morning Campus Walk',
          description: 'Walk around campus grounds',
          taskType: TaskType.movement,
          movementConfig: movementConfig,
          createdAt: now,
          updatedAt: now,
        );

        final map = task.toMap();
        expect(map['taskType'], equals('movement'));
        expect(map['movementConfig'], isNotNull);
        expect(map['movementConfig']['targetSteps'], equals(4000));

        final restored = TaskEntity.fromMap(map);
        expect(restored.movementConfig, equals(movementConfig));
        expect(restored.taskType, equals(TaskType.movement));
      },
    );

    test('EnforcementPolicyEngine ignores plain movement tasks and gates movement-restricted tasks on movement lease', () {
      final now = DateTime.now().toUtc();
      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ-move-1',
        templateId: 'tmpl-move-1',
        scheduledDate: now,
        actualStartTime: now.subtract(const Duration(minutes: 10)),
        actualEndTime: now.add(const Duration(minutes: 50)),
      );

      final plainMovementTask = TaskEntity(
        id: 'move-task-plain',
        title: 'Walk to Class',
        description: 'Physical transit without app restrictions',
        taskType: TaskType.movement,
        movementConfig: const MovementTaskConfiguration(targetSteps: 2000),
        restrictedApps: const [],
        createdAt: now,
        updatedAt: now,
      );

      final plainResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occurrence],
        relatedTasks: [plainMovementTask],
      );
      expect(plainResult.status, equals(EnforcementStatus.idle));
      expect(plainResult.restrictedApps, isEmpty);

      final restrictedMovementTask = TaskEntity(
        id: 'move-task-restricted',
        templateId: 'tmpl-move-1',
        title: 'Walk to Unlock Socials',
        description: 'Conditional unlock on qualifying movement',
        taskType: TaskType.movement,
        movementConfig: const MovementTaskConfiguration(targetSteps: 2000),
        restrictedApps: const ['com.instagram.android'],
        createdAt: now,
        updatedAt: now,
      );

      final stationaryResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occurrence],
        relatedTasks: [restrictedMovementTask],
        isMovementUnlockActive: false,
      );
      expect(stationaryResult.status, equals(EnforcementStatus.active));
      expect(
        stationaryResult.restrictedApps,
        equals({'com.instagram.android'}),
      );

      final movingResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occurrence],
        relatedTasks: [restrictedMovementTask],
        isMovementUnlockActive: true,
      );
      expect(movingResult.status, equals(EnforcementStatus.idle));
      expect(movingResult.restrictedApps, isEmpty);
    });
  });
}
