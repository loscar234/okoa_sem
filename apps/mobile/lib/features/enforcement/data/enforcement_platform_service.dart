import 'dart:async';

import 'package:flutter/services.dart';

/// Abstract contract for interacting with native Android enforcement services.
///
/// Communicates over the native platform channel to synchronize dynamic
/// restricted package snapshots, monitor accessibility service state,
/// and manage the persistent autonomous background foreground service.
abstract class EnforcementPlatformService {
  /// Pushes the current active restriction policy snapshot down to native Android.
  Future<void> updateRestrictedPackages(List<String> packageNames);

  /// Checks whether the native accessibility enforcement service is currently active and running.
  Future<bool> isAccessibilityServiceActive();

  /// Checks whether accessibility service permission is enabled in Android System Settings.
  Future<bool> isAccessibilityServiceEnabled();

  /// Returns `enabled`, `malfunctioning`, or `disabled` from native checks.
  Future<String> getAccessibilityServiceStatus();

  /// Emits native accessibility status transitions as the binder connects or disconnects.
  Stream<String> get accessibilityStatusStream;

  /// Launches the native Android Accessibility Settings screen.
  Future<void> requestAccessibilitySettings();

  /// Activates or deactivates enforcement blocking in the native service.
  Future<bool> setEnforcementActive(bool active);

  /// Queries whether enforcement blocking is currently active in the native service.
  Future<bool> isEnforcementActive();

  /// Retrieves the currently cached restricted packages from the native layer.
  Future<List<String>> getRestrictedPackages();

  /// Retrieves any pending blocked package name captured when app was brought to foreground.
  Future<String?> getLatestBlockedPackage();

  /// Schedules an exact native alarm to trigger enforcement interruption at task start.
  Future<void> scheduleTaskStartTrigger({
    required String taskId,
    required String taskTitle,
    required String startTime,
    required String endTime,
    required int startEpochMs,
    required List<String> restrictedPackages,
  });

  /// Cancels any scheduled native task start alarm for [taskId].
  Future<void> cancelTaskStartTrigger(String taskId);

  /// Starts the persistent native Android Foreground Service.
  Future<bool> startForegroundService();

  /// Stops the persistent native Android Foreground Service.
  Future<bool> stopForegroundService();

  /// Checks whether the persistent native Android Foreground Service is running.
  Future<bool> isForegroundServiceRunning();

  /// Synchronizes scheduled tasks and active policy snapshot to native layer
  /// so the Foreground Service can evaluate tasks autonomously.
  Future<void> syncScheduledTasksPolicy({
    required String tasksJson,
    required int overrideExpiresAt,
    String? activeTaskTitle,
    int activeWindowEndEpochMs = 0,
  });

  /// Stream of blocked package events emitted by the native enforcement layer.
  Stream<String> get appBlockedStream;
}

/// Concrete implementation of [EnforcementPlatformService] backed by Flutter's [MethodChannel].
class MethodChannelEnforcementPlatformService
    implements EnforcementPlatformService {
  static const String defaultChannelName = 'com.okoasem/enforcement_channel';

  final MethodChannel _channel;
  final StreamController<String> _appBlockedController =
      StreamController<String>.broadcast();
  final StreamController<String> _accessibilityStatusController =
      StreamController<String>.broadcast();

  MethodChannelEnforcementPlatformService([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel(defaultChannelName) {
    _channel.setMethodCallHandler(_handleNativeMethodCall);
  }

  Future<dynamic> _handleNativeMethodCall(MethodCall call) async {
    if (call.method == 'onAppBlocked') {
      final args = call.arguments;
      String? pkg;
      if (args is Map) {
        pkg = args['packageName']?.toString();
      } else if (args is String) {
        pkg = args;
      }
      pkg ??= 'Application';
      if (pkg.isEmpty) pkg = 'Application';
      _appBlockedController.add(pkg);
    } else if (call.method == 'onAccessibilityStatusChanged') {
      final status = call.arguments?.toString();
      if (status != null && status.isNotEmpty) {
        _accessibilityStatusController.add(status);
      }
    }
    return null;
  }

  @override
  Stream<String> get appBlockedStream => _appBlockedController.stream;

  @override
  Stream<String> get accessibilityStatusStream =>
      _accessibilityStatusController.stream;

  @override
  Future<void> updateRestrictedPackages(List<String> packageNames) async {
    try {
      await _channel.invokeMethod<void>(
        'updateRestrictedPackages',
        <String, dynamic>{'packages': packageNames},
      );
    } on PlatformException {
      // Gracefully handle platform exceptions
    } catch (_) {}
  }

  @override
  Future<bool> isAccessibilityServiceActive() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'isAccessibilityServiceActive',
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> isAccessibilityServiceEnabled() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'isAccessibilityServiceEnabled',
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> getAccessibilityServiceStatus() async {
    try {
      final result = await _channel.invokeMethod<String>(
        'getAccessibilityServiceStatus',
      );
      return result ?? 'malfunctioning';
    } on PlatformException {
      return 'malfunctioning';
    } catch (_) {
      return 'malfunctioning';
    }
  }

  @override
  Future<void> requestAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<void>('requestAccessibilitySettings');
    } on PlatformException {
      // Gracefully handle platform exceptions
    } catch (_) {}
  }

  @override
  Future<bool> setEnforcementActive(bool active) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'setEnforcementActive',
        <String, dynamic>{'active': active},
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> isEnforcementActive() async {
    try {
      final result = await _channel.invokeMethod<bool>('isEnforcementActive');
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<String>> getRestrictedPackages() async {
    try {
      final result = await _channel.invokeListMethod<String>(
        'getRestrictedPackages',
      );
      return result ?? [];
    } on PlatformException {
      return [];
    } catch (_) {
      return [];
    }
  }

  @override
  Future<String?> getLatestBlockedPackage() async {
    try {
      final result = await _channel.invokeMethod<String>(
        'getLatestBlockedPackage',
      );
      return result;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> scheduleTaskStartTrigger({
    required String taskId,
    required String taskTitle,
    required String startTime,
    required String endTime,
    required int startEpochMs,
    required List<String> restrictedPackages,
  }) async {
    try {
      await _channel.invokeMethod<void>(
        'scheduleTaskStartTrigger',
        <String, dynamic>{
          'taskId': taskId,
          'taskTitle': taskTitle,
          'startTime': startTime,
          'endTime': endTime,
          'startEpochMs': startEpochMs,
          'restrictedPackages': restrictedPackages,
        },
      );
    } on PlatformException {
      // Gracefully handle platform exceptions
    } catch (_) {
      // Ignore unsupported platforms in test environments
    }
  }

  @override
  Future<void> cancelTaskStartTrigger(String taskId) async {
    try {
      await _channel.invokeMethod<void>(
        'cancelTaskStartTrigger',
        <String, dynamic>{'taskId': taskId},
      );
    } on PlatformException {
      // Gracefully handle platform exceptions
    } catch (_) {
      // Ignore unsupported platforms in test environments
    }
  }

  @override
  Future<bool> startForegroundService() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'startForegroundService',
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> stopForegroundService() async {
    try {
      final result = await _channel.invokeMethod<bool>('stopForegroundService');
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> isForegroundServiceRunning() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'isForegroundServiceRunning',
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> syncScheduledTasksPolicy({
    required String tasksJson,
    required int overrideExpiresAt,
    String? activeTaskTitle,
    int activeWindowEndEpochMs = 0,
  }) async {
    try {
      await _channel.invokeMethod<void>(
        'syncScheduledTasksPolicy',
        <String, dynamic>{
          'tasksJson': tasksJson,
          'overrideExpiresAt': overrideExpiresAt,
          'activeTaskTitle': activeTaskTitle,
          'activeWindowEndEpochMs': activeWindowEndEpochMs,
        },
      );
    } on PlatformException {
      // Gracefully handle platform exceptions
    } catch (_) {
      // Ignore unsupported platforms in test environments
    }
  }
}
