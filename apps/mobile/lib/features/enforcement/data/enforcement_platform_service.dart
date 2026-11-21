import 'dart:async';

import 'package:flutter/services.dart';

/// Structured restriction trigger payload delivered across the native platform channel.
class RestrictionTriggerPayload {
  final String eventId;
  final String packageName;
  final String taskId;
  final String taskTitle;
  final String startTime;
  final String endTime;
  final int startEpochMs;
  final int endEpochMs;
  final int triggeredAtMs;
  final bool isTaskStart;
  final bool isMovementTask;
  final List<String> restrictedPackages;

  const RestrictionTriggerPayload({
    this.eventId = '',
    required this.packageName,
    this.taskId = '',
    this.taskTitle = '',
    this.startTime = '',
    this.endTime = '',
    this.startEpochMs = 0,
    this.endEpochMs = 0,
    this.triggeredAtMs = 0,
    this.isTaskStart = false,
    this.isMovementTask = false,
    this.restrictedPackages = const [],
  });

  bool isExpiredAt(int nowMs) => endEpochMs > 0 && nowMs >= endEpochMs;

  factory RestrictionTriggerPayload.fromDynamic(dynamic args) {
    if (args is Map) {
      final rawPkg = args['packageName']?.toString().trim() ?? '';
      final pkg = rawPkg.isEmpty ? 'Application' : rawPkg;
      final rawPackages = args['restrictedPackages'];
      final packages = rawPackages is List
          ? rawPackages
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList()
          : const <String>[];
      return RestrictionTriggerPayload(
        eventId: args['eventId']?.toString() ?? '',
        packageName: pkg,
        taskId: args['taskId']?.toString() ?? '',
        taskTitle: args['taskTitle']?.toString() ?? '',
        startTime: args['startTime']?.toString() ?? '',
        endTime: args['endTime']?.toString() ?? '',
        startEpochMs: (args['startEpochMs'] as num?)?.toInt() ?? 0,
        endEpochMs: (args['endEpochMs'] as num?)?.toInt() ?? 0,
        triggeredAtMs: (args['triggeredAtMs'] as num?)?.toInt() ?? 0,
        isTaskStart: args['isTaskStart'] == true,
        isMovementTask: args['isMovementTask'] == true,
        restrictedPackages: packages,
      );
    }
    final rawPkg = args?.toString().trim() ?? '';
    return RestrictionTriggerPayload(
      packageName: rawPkg.isEmpty ? 'Application' : rawPkg,
    );
  }
}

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

  /// Retrieves the full unacknowledged pending restriction trigger payload (if valid and unexpired).
  Future<RestrictionTriggerPayload?> getPendingRestrictionTrigger() async {
    final pkg = await getLatestBlockedPackage();
    if (pkg == null || pkg.isEmpty) return null;
    return RestrictionTriggerPayload(packageName: pkg);
  }

  /// Explicitly acknowledges a delivered restriction trigger so native clears its persisted intent.
  Future<void> acknowledgeRestrictionTrigger({
    String? eventId,
    String? packageName,
  }) async {}

  /// Schedules an exact native alarm to trigger enforcement interruption at task start.
  Future<void> scheduleTaskStartTrigger({
    required String taskId,
    required String taskTitle,
    required String startTime,
    required String endTime,
    required int startEpochMs,
    int? endEpochMs,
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

  /// Stream of structured restriction trigger payloads, replaying any buffered
  /// unacknowledged trigger when a late listener attaches.
  Stream<RestrictionTriggerPayload> get restrictionTriggerStream =>
      appBlockedStream.map((pkg) => RestrictionTriggerPayload(packageName: pkg));
}

/// Concrete implementation of [EnforcementPlatformService] backed by Flutter's [MethodChannel].
class MethodChannelEnforcementPlatformService
    implements EnforcementPlatformService {
  static const String defaultChannelName = 'com.okoasem/enforcement_channel';
  static const int _maxTrackedAcknowledgedIds = 64;

  final MethodChannel _channel;
  final int Function() _clockMs;

  late final StreamController<String> _appBlockedController;
  late final StreamController<RestrictionTriggerPayload>
      _restrictionTriggerController;

  RestrictionTriggerPayload? _bufferedTrigger;
  final List<String> _acknowledgedEventIds = <String>[];

  MethodChannelEnforcementPlatformService([
    MethodChannel? channel,
    int Function()? clockMs,
  ]) : _channel = channel ?? const MethodChannel(defaultChannelName),
       _clockMs = clockMs ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _appBlockedController = StreamController<String>.broadcast(
      onListen: _replayBufferedTriggerToLateListeners,
    );
    _restrictionTriggerController =
        StreamController<RestrictionTriggerPayload>.broadcast(
          onListen: _replayBufferedTriggerToLateListeners,
        );
    _channel.setMethodCallHandler(_handleNativeMethodCall);
  }

  bool _isAlreadyAcknowledged(String eventId) {
    return eventId.isNotEmpty && _acknowledgedEventIds.contains(eventId);
  }

  void _recordAcknowledgedId(String? eventId) {
    if (eventId == null || eventId.isEmpty) return;
    if (_acknowledgedEventIds.contains(eventId)) return;
    _acknowledgedEventIds.add(eventId);
    if (_acknowledgedEventIds.length > _maxTrackedAcknowledgedIds) {
      _acknowledgedEventIds.removeAt(0);
    }
  }

  void _replayBufferedTriggerToLateListeners() {
    final buffered = _bufferedTrigger;
    if (buffered == null) return;

    final nowMs = _clockMs();
    if (buffered.isExpiredAt(nowMs) ||
        _isAlreadyAcknowledged(buffered.eventId)) {
      _bufferedTrigger = null;
      unawaited(
        acknowledgeRestrictionTrigger(
          eventId: buffered.eventId,
          packageName: buffered.packageName,
        ),
      );
      return;
    }

    scheduleMicrotask(() {
      final current = _bufferedTrigger;
      if (current == null || current.isExpiredAt(_clockMs())) return;
      if (_appBlockedController.hasListener && !_appBlockedController.isClosed) {
        _appBlockedController.add(current.packageName);
      }
      if (_restrictionTriggerController.hasListener &&
          !_restrictionTriggerController.isClosed) {
        _restrictionTriggerController.add(current);
      }
    });
  }

  Future<dynamic> _handleNativeMethodCall(MethodCall call) async {
    if (call.method == 'onAppBlocked') {
      final payload = RestrictionTriggerPayload.fromDynamic(call.arguments);
      final nowMs = _clockMs();

      // Drop expired or already-acknowledged triggers immediately and notify native
      if (payload.isExpiredAt(nowMs) ||
          _isAlreadyAcknowledged(payload.eventId)) {
        if (_bufferedTrigger?.eventId == payload.eventId) {
          _bufferedTrigger = null;
        }
        unawaited(
          acknowledgeRestrictionTrigger(
            eventId: payload.eventId,
            packageName: payload.packageName,
          ),
        );
        return null;
      }

      // Retain buffered trigger until Flutter acknowledges it so late listeners receive replay
      _bufferedTrigger = payload;

      if (_appBlockedController.hasListener && !_appBlockedController.isClosed) {
        _appBlockedController.add(payload.packageName);
      }
      if (_restrictionTriggerController.hasListener &&
          !_restrictionTriggerController.isClosed) {
        _restrictionTriggerController.add(payload);
      }
    }
    return null;
  }

  @override
  Stream<String> get appBlockedStream => _appBlockedController.stream;

  @override
  Stream<RestrictionTriggerPayload> get restrictionTriggerStream =>
      _restrictionTriggerController.stream;

  @override
  Future<RestrictionTriggerPayload?> getPendingRestrictionTrigger() async {
    final nowMs = _clockMs();
    final buffered = _bufferedTrigger;
    if (buffered != null) {
      if (buffered.isExpiredAt(nowMs) ||
          _isAlreadyAcknowledged(buffered.eventId)) {
        _bufferedTrigger = null;
        await acknowledgeRestrictionTrigger(
          eventId: buffered.eventId,
          packageName: buffered.packageName,
        );
      } else {
        return buffered;
      }
    }

    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'getPendingRestrictionEvent',
      );
      if (raw != null) {
        final payload = RestrictionTriggerPayload.fromDynamic(raw);
        if (payload.isExpiredAt(nowMs) ||
            _isAlreadyAcknowledged(payload.eventId)) {
          await acknowledgeRestrictionTrigger(
            eventId: payload.eventId,
            packageName: payload.packageName,
          );
          return null;
        }
        _bufferedTrigger = payload;
        return payload;
      }
    } on MissingPluginException {
      // Fallback for test environments stubbing only getLatestBlockedPackage
    } on PlatformException {
      // Fallback below
    } catch (_) {}

    final legacyPkg = await getLatestBlockedPackage();
    if (legacyPkg != null && legacyPkg.isNotEmpty) {
      final fallback = RestrictionTriggerPayload(packageName: legacyPkg);
      _bufferedTrigger = fallback;
      return fallback;
    }
    return null;
  }

  @override
  Future<void> acknowledgeRestrictionTrigger({
    String? eventId,
    String? packageName,
  }) async {
    final current = _bufferedTrigger;
    final resolvedEventId = (eventId != null && eventId.isNotEmpty)
        ? eventId
        : current?.eventId;
    final resolvedPackage = (packageName != null && packageName.isNotEmpty)
        ? packageName
        : current?.packageName;

    _recordAcknowledgedId(resolvedEventId);
    if (current != null &&
        ((resolvedEventId != null && current.eventId == resolvedEventId) ||
            (resolvedPackage != null &&
                current.packageName == resolvedPackage) ||
            (resolvedEventId == null && resolvedPackage == null))) {
      _bufferedTrigger = null;
    }

    try {
      await _channel.invokeMethod<void>(
        'acknowledgeRestrictionTrigger',
        <String, dynamic>{
          'eventId': resolvedEventId,
          'packageName': resolvedPackage,
        },
      );
    } on PlatformException {
      // Gracefully handle platform exceptions
    } catch (_) {
      // Ignore unsupported platforms in test environments
    }
  }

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

  @override
  Future<void> scheduleTaskStartTrigger({
    required String taskId,
    required String taskTitle,
    required String startTime,
    required String endTime,
    required int startEpochMs,
    int? endEpochMs,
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
          'endEpochMs': ?endEpochMs,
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