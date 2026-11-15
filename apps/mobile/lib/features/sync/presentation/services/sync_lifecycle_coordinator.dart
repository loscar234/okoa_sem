import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/preferences_repository.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/utilities/result.dart';
import '../../data/datasources/sync_remote_data_source.dart';
import '../../data/services/sync_coordinator_service.dart';

export 'package:workmanager/workmanager.dart' show Workmanager;

const String kPeriodicSyncTaskName = 'com.okoasem.sync.periodic';
const String kUniquePeriodicSyncName = 'okoa-sem-periodic-sync';

@pragma('vm:entry-point')
void syncWorkmanagerCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    AppDatabase? database;
    try {
      AppLogger.instance.info('Workmanager background sync invoked: $taskName');

      WidgetsFlutterBinding.ensureInitialized();
      try {
        await dotenv.load(fileName: 'assets/.env');
      } catch (_) {
        // The datasource has a compiled-in API default when the dotenv asset is
        // unavailable to a background isolate.
      }

      database = AppDatabase();
      const secureStorage = FlutterSecureStorage(
        aOptions: AndroidOptions(resetOnError: true),
      );
      final dio = Dio(
        BaseOptions(
          baseUrl: dotenv.env['API_BASE_URL'] ?? 'http://10.129.134.153:3000',
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      );
      final coordinator = SyncCoordinatorService(
        database: database,
        preferencesRepository: PreferencesRepositoryImpl(database),
        remoteDataSource: SyncRemoteDataSourceImpl(
          dio: dio,
          secureStorage: secureStorage,
        ),
      );

      final result = await coordinator.synchronize();
      if (result.isSuccess) return true;

      final failure = (result as FailureResult).failure;
      // Authentication, validation, and lock contention are durable states,
      // not transient worker failures. The periodic task will revisit them;
      // returning success avoids a tight WorkManager retry loop.
      if (failure is AuthFailure ||
          failure is ValidationFailure ||
          failure is SyncBusyFailure) {
        return true;
      }

      // Network/platform failures retain all unsynchronized rows and ask
      // WorkManager to retry under its constrained backoff policy.
      return false;
    } catch (e, st) {
      AppLogger.instance.error('Workmanager background sync error', e, st);
      return false;
    } finally {
      await database?.close();
    }
  });
}

/// Coordinates automatic offline-to-online synchronization lifecycle triggers:
/// 1. Connectivity restoration (offline -> online transition)
/// 2. Application startup / session restoration
/// 3. Application resume (`AppLifecycleState.resumed`)
/// 4. A durable SQLite lease preventing overlapping sync attempts across
///    foreground and WorkManager isolates/processes
class SyncLifecycleCoordinator with WidgetsBindingObserver {
  final SyncCoordinatorService syncCoordinator;
  final Connectivity connectivity;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isSyncing = false;
  bool _isInitialized = false;
  bool _workmanagerInitialized = false;

  SyncLifecycleCoordinator({
    required this.syncCoordinator,
    Connectivity? connectivity,
  }) : connectivity = connectivity ?? Connectivity();

  bool get isInitialized => _isInitialized;

  void initialize() {
    if (_isInitialized) return;
    _isInitialized = true;

    _registerBackgroundSync();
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

    // Initial sync on startup.
    unawaited(triggerSync(reason: 'startup'));
  }

  Future<void> _registerBackgroundSync() async {
    if (_workmanagerInitialized) return;
    _workmanagerInitialized = true;
    try {
      await Workmanager().initialize(
        syncWorkmanagerCallbackDispatcher,
        isInDebugMode: false,
      );
      await Workmanager().registerPeriodicTask(
        kUniquePeriodicSyncName,
        kPeriodicSyncTaskName,
        frequency: const Duration(hours: 1),
        constraints: Constraints(networkType: NetworkType.connected),
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
      AppLogger.instance.info(
        'Registered constrained periodic background synchronization.',
      );
    } catch (e, st) {
      _workmanagerInitialized = false;
      AppLogger.instance.error(
        'Could not register background synchronization; foreground triggers remain active.',
        e,
        st,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppLogger.instance.info('App resumed into foreground; triggering sync.');
      unawaited(triggerSync(reason: 'app_resumed'));
    }
  }

  /// Triggers a synchronization cycle with in-process protection. The
  /// coordinator adds the durable cross-isolate/process lease.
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
    if (_isInitialized) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _connectivitySub?.cancel();
    _isInitialized = false;
  }
}
