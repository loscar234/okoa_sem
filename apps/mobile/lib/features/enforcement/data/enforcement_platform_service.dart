import 'dart:async';

import 'package:flutter/services.dart';

/// Abstract contract for interacting with native Android enforcement services.
///
/// Communicates over the native platform channel to synchronize dynamic
/// restricted package snapshots and monitor accessibility service state.
abstract class EnforcementPlatformService {
  /// Pushes the current active restriction policy snapshot down to native Android.
  Future<void> updateRestrictedPackages(List<String> packageNames);

  /// Checks whether the native accessibility enforcement service is currently active and running.
  Future<bool> isAccessibilityServiceActive();

  /// Checks whether accessibility service permission is enabled in Android System Settings.
  Future<bool> isAccessibilityServiceEnabled();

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
      if (pkg != null && pkg.isNotEmpty) {
        _appBlockedController.add(pkg);
      }
    }
    return null;
  }

  @override
  Stream<String> get appBlockedStream => _appBlockedController.stream;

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
}
