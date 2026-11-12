import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../../../core/logging/app_logger.dart';
import '../../data/services/sync_coordinator_service.dart';

export 'package:workmanager/workmanager.dart' show Workmanager;

const String kPeriodicSyncTaskName = 'com.okoasem.sync.periodic';

@pragma('vm:entry-point')
void syncWorkmanagerCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      AppLogger.instance.info('Workmanager background sync invoked: $taskName');
      return true;
    } catch (e, st) {
      AppLogger.instance.error('Workmanager background sync error', e, st);
      return false;
    }
  });
}

/// Coordinates automatic offline-to-online synchronization lifecycle triggers:
/// 1. Connectivity restoration (offline -> online transition)
/// 2. Application startup / session restoration
/// 3. Application resume (`AppLifecycleState.resumed`)
/// 4. Mutual exclusion lock preventing overlapping sync attempts
class SyncLifecycleCoordinator with WidgetsBindingObserver {
  final SyncCoordinatorService syncCoordinator;
  final Connectivity connectivity;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isSyncing = false;
  bool _isInitialized = false;

  SyncLifecycleCoordinator({
    required this.syncCoordinator,
    Connectivity? connectivity,
  }) : connectivity = connectivity ?? Connectivity();

  void initialize() {
    if (_isInitialized) return;
    _isInitialized = true;

    WidgetsBinding.instance.addObserver(this);

    _connectivitySub = connectivity.onConnectivityChanged.listen((results) {
      final isOnline = results.any(
        (r) =>
            r == ConnectivityResult.wifi ||
            r == ConnectivityResult.mobile ||
            r == ConnectivityResult.ethernet,
      );

      if (isOnline) {
        AppLogger.instance.info(
          'Network connectivity restored; triggering sync.',
        );
        unawaited(triggerSync(reason: 'connectivity_restored'));
      }
    });

    // Initial sync on startup
    unawaited(triggerSync(reason: 'startup'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppLogger.instance.info('App resumed into foreground; triggering sync.');
      unawaited(triggerSync(reason: 'app_resumed'));
    }
  }

  /// Triggers a synchronization cycle with concurrency protection.
  Future<bool> triggerSync({String reason = 'manual'}) async {
    if (_isSyncing) {
      AppLogger.instance.info(
        'Sync already in progress; skipping trigger ($reason).',
      );
      return false;
    }

    _isSyncing = true;
    try {
      AppLogger.instance.info('Starting sync cycle (reason: $reason)...');
      final result = await syncCoordinator.synchronize();
      return result.isSuccess;
    } catch (e, st) {
      AppLogger.instance.error('Sync cycle failed ($reason)', e, st);
      return false;
    } finally {
      _isSyncing = false;
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySub?.cancel();
    _isInitialized = false;
  }
}
