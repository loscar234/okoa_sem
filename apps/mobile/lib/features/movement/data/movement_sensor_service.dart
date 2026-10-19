import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstract service defining the platform communication contract
/// for device movement sensors and hardware step counting.
abstract class MovementSensorService {
  /// Checks whether a hardware step counter sensor exists on this device.
  Future<bool> isStepCounterAvailable();

  /// Checks whether runtime activity recognition permission is granted.
  Future<bool> hasPermission();

  /// Broadcast stream emitting raw cumulative step counts reported by the hardware sensor.
  Stream<int> get stepReadingsStream;

  /// Starts listening to sensor updates on the native platform.
  Future<bool> startTracking();

  /// Stops listening to sensor updates to conserve battery.
  Future<bool> stopTracking();

  /// Retrieves the last recorded raw step count directly from the platform adapter.
  Future<int?> getCurrentStepCount();
}

/// Concrete implementation of [MovementSensorService] backed by platform channels.
class MethodChannelMovementSensorService implements MovementSensorService {
  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  MethodChannelMovementSensorService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _methodChannel =
           methodChannel ?? const MethodChannel('com.okoasem/movement_sensor'),
       _eventChannel =
           eventChannel ?? const EventChannel('com.okoasem/step_sensor_events');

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
    return _eventChannel.receiveBroadcastStream().map((dynamic event) {
      if (event is num) {
        return event.toInt();
      }
      return int.tryParse(event.toString()) ?? 0;
    });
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
}

/// Riverpod provider exposing the singleton [MovementSensorService].
final movementSensorServiceProvider = Provider<MovementSensorService>((ref) {
  return MethodChannelMovementSensorService();
});
