import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/movement_session_status.dart';

/// Authoritative snapshot of the native Android movement engine, cadence
/// verification window, monotonic unlock lease, and per-occurrence progress.
class MovementNativeStateSnapshot {
  final String? occurrenceId;
  final String? taskId;
  final String? taskTitle;
  final int accumulatedSteps;
  final int targetSteps;
  final MovementActivityStatus activityStatus;
  final MovementTaskProgressStatus taskProgressStatus;
  final bool isMoving;
  final int leaseRemainingMs;
  final int movementLeaseUntilWallMs;
  final bool sensorAvailable;
  final String? bootSessionId;
  final int recentStepsInWindow;
  final int stepsNeededToVerify;
  final String? pendingCompletedOccurrenceId;
  final Set<String> pendingCompletedOccurrenceIds;
  final Set<String> completedOccurrenceIds;
  final Map<String, int> occurrenceSteps;

  const MovementNativeStateSnapshot({
    this.occurrenceId,
    this.taskId,
    this.taskTitle,
    this.accumulatedSteps = 0,
    this.targetSteps = 0,
    this.activityStatus = MovementActivityStatus.inactive,
    this.taskProgressStatus = MovementTaskProgressStatus.notStarted,
    this.isMoving = false,
    this.leaseRemainingMs = 0,
    this.movementLeaseUntilWallMs = 0,
    this.sensorAvailable = true,
    this.bootSessionId,
    this.recentStepsInWindow = 0,
    this.stepsNeededToVerify = 12,
    this.pendingCompletedOccurrenceId,
    this.pendingCompletedOccurrenceIds = const {},
    this.completedOccurrenceIds = const {},
    this.occurrenceSteps = const {},
  });

  factory MovementNativeStateSnapshot.fromMap(Map<dynamic, dynamic> map) {
    final rawPendingList =
        (map['pendingCompletedOccurrenceIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toSet() ??
        const <String>{};
    final rawCompletedList =
        (map['completedOccurrenceIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toSet() ??
        const <String>{};
    final pendingSingle = map['pendingCompletedOccurrenceId']?.toString();
    final combinedPending = <String>{
      ...rawPendingList,
      if (pendingSingle != null && pendingSingle.isNotEmpty) pendingSingle,
    };

    final Map<String, int> stepsByOcc = {};
    final rawOccurrences = map['occurrences'];
    if (rawOccurrences is List) {
      for (final item in rawOccurrences) {
        if (item is Map) {
          final id = item['occurrenceId']?.toString();
          final steps = (item['accumulatedSteps'] as num?)?.toInt();
          if (id != null && id.isNotEmpty && steps != null) {
            stepsByOcc[id] = steps;
          }
        }
      }
    }

    return MovementNativeStateSnapshot(
      occurrenceId: map['occurrenceId']?.toString(),
      taskId: map['taskId']?.toString(),
      taskTitle: map['taskTitle']?.toString(),
      accumulatedSteps: (map['accumulatedSteps'] as num?)?.toInt() ?? 0,
      targetSteps: (map['targetSteps'] as num?)?.toInt() ?? 0,
      activityStatus: MovementActivityStatus.fromString(
        map['activityStatus']?.toString() ??
            map['movementStatus']?.toString() ??
            'inactive',
      ),
      taskProgressStatus: MovementTaskProgressStatus.fromString(
        map['taskProgressStatus']?.toString() ?? 'notStarted',
      ),
      isMoving: map['isMoving'] == true,
      leaseRemainingMs: (map['leaseRemainingMs'] as num?)?.toInt() ?? 0,
      movementLeaseUntilWallMs:
          (map['movementLeaseUntil'] as num?)?.toInt() ?? 0,
      sensorAvailable: map['sensorAvailable'] as bool? ?? true,
      bootSessionId: map['bootSessionId']?.toString(),
      recentStepsInWindow: (map['recentStepsInWindow'] as num?)?.toInt() ?? 0,
      stepsNeededToVerify: (map['stepsNeededToVerify'] as num?)?.toInt() ?? 12,
      pendingCompletedOccurrenceId:
          (pendingSingle != null && pendingSingle.isNotEmpty)
          ? pendingSingle
          : combinedPending.firstOrNull,
      pendingCompletedOccurrenceIds: combinedPending,
      completedOccurrenceIds: rawCompletedList,
      occurrenceSteps: stepsByOcc,
    );
  }
}

/// Abstract service defining the platform communication contract
/// for device movement sensors, hardware step counting, and authoritative native movement state.
abstract class MovementSensorService {
  /// Checks whether a hardware step counter sensor exists on this device.
  Future<bool> isStepCounterAvailable();

  /// Checks whether runtime activity recognition permission is granted.
  Future<bool> hasPermission();

  /// Broadcast stream emitting raw cumulative step counts reported by the hardware sensor.
  Stream<int> get stepReadingsStream;

  /// Broadcast stream emitting authoritative native movement & lease state snapshots.
  Stream<MovementNativeStateSnapshot> get movementStateStream;

  /// Starts listening to sensor updates on the native platform.
  Future<bool> startTracking();

  /// Stops listening to sensor updates to conserve battery.
  Future<bool> stopTracking();

  /// Retrieves the last recorded raw step count directly from the platform adapter.
  Future<int?> getCurrentStepCount();

  /// Queries the latest authoritative native movement state snapshot.
  Future<MovementNativeStateSnapshot?> getMovementState();

  /// Acknowledges to native engine that SQLite completion persistence succeeded.
  Future<bool> acknowledgeMovementCompletion(String occurrenceId);
}

/// Concrete implementation of [MovementSensorService] backed by platform channels.
class MethodChannelMovementSensorService implements MovementSensorService {
  final MethodChannel _methodChannel;
  final EventChannel _stepEventChannel;
  final EventChannel _stateEventChannel;

  MethodChannelMovementSensorService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    EventChannel? stateEventChannel,
  }) : _methodChannel =
           methodChannel ?? const MethodChannel('com.okoasem/movement_sensor'),
       _stepEventChannel =
           eventChannel ?? const EventChannel('com.okoasem/step_sensor_events'),
       _stateEventChannel =
           stateEventChannel ??
           const EventChannel('com.okoasem/movement_state_events');

  @override
  Future<bool> isStepCounterAvailable() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'isStepCounterAvailable',
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> hasPermission() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('hasPermission');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<int> get stepReadingsStream {
    return _stepEventChannel.receiveBroadcastStream().map((dynamic event) {
      if (event is num) {
        return event.toInt();
      }
      return int.tryParse(event.toString()) ?? 0;
    });
  }

  @override
  Stream<MovementNativeStateSnapshot> get movementStateStream {
    try {
      // Guard EventChannel subscription when ServicesBinding is not initialized
      // (e.g. non-widget unit tests).
      ServicesBinding.instance.defaultBinaryMessenger;
    } catch (_) {
      return const Stream<MovementNativeStateSnapshot>.empty();
    }
    return _stateEventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map(
          (event) => MovementNativeStateSnapshot.fromMap(
            event as Map<dynamic, dynamic>,
          ),
        )
        .transform(
          StreamTransformer<
            MovementNativeStateSnapshot,
            MovementNativeStateSnapshot
          >.fromHandlers(
            handleError: (error, stackTrace, sink) {
              // Suppress MissingPluginException in non-Android test environments
            },
          ),
        );
  }

  @override
  Future<bool> startTracking() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('startTracking');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> stopTracking() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('stopTracking');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<int?> getCurrentStepCount() async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>(
        'getCurrentStepCount',
      );
      if (result is num) {
        return result.toInt();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<MovementNativeStateSnapshot?> getMovementState() async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>(
        'getMovementState',
      );
      if (result is Map) {
        return MovementNativeStateSnapshot.fromMap(result);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> acknowledgeMovementCompletion(String occurrenceId) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'acknowledgeMovementCompletion',
        <String, dynamic>{'occurrenceId': occurrenceId},
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// Riverpod provider exposing the singleton [MovementSensorService].
final movementSensorServiceProvider = Provider<MovementSensorService>((ref) {
  return MethodChannelMovementSensorService();
});
