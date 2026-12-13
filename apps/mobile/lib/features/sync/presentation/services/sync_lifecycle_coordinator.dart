import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/preferences_repository.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/utilities/result.dart';
import '../../../auth/data/remote_auth_repository_impl.dart';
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
      // Background isolate: dotenv asset may not be available; the repository
      // defaults to localhost which is overridden via --dart-define for release.
      // No local .env access in WorkManager context anyway.

      database = AppDatabase();
      const secureStorage = FlutterSecureStorage(
        aOptions: AndroidOptions(resetOnError: true),
      );
      final dio = Dio(
        BaseOptions(
          baseUrl: RemoteAuthRepositoryImpl.defaultBaseUrl,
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

class SyncLifecycleCoordinator {
  final AppDatabase _database;
  final PreferencesRepository _preferencesRepository;
  final SyncCoordinatorService _coordinatorService;

  SyncLifecycleCoordinator({
    required AppDatabase database,
    required PreferencesRepository preferencesRepository,
    required SyncCoordinatorService coordinatorService,
  }) : _database = database,
       _preferencesRepository = preferencesRepository,
       _coordinatorService = coordinatorService;

  /// Initializes the workmanager background sync task.
  Future<void> initialize() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    try {
      await Workmanager().initialize(
        syncWorkmanagerCallbackDispatcher,
        isInDebugMode: false,
      );
      await _registerPeriodicSync();
    } on MissingPluginException catch (e) {
      AppLogger.instance.warning(
        'Periodic sync unavailable on this platform',
        e,
      );
    } on UnimplementedError catch (e) {
      AppLogger.instance.warning('Periodic sync plugin is not implemented', e);
    } on PlatformException catch (e) {
      AppLogger.instance.warning(
        'Could not initialize periodic sync: ${e.message}',
        e,
      );
    } catch (e, st) {
      AppLogger.instance.warning('Could not initialize periodic sync', e, st);
    }
  }

  /// Registers the periodic background sync task.
  Future<void> _registerPeriodicSync() async {
    await Workmanager().registerPeriodicTask(
      kUniquePeriodicSyncName,
      kPeriodicSyncTaskName,
      frequency: const Duration(minutes: 15),
      initialDelay: const Duration(minutes: 5),
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: false,
        requiresCharging: false,
        requiresStorageNotLow: true,
        requiresDeviceIdle: false,
      ),
      backoffPolicy: BackoffPolicy.exponential,
    );
  }

  /// Manually triggers a sync (used on app resume / connectivity restore).
  Future<Result<void>> triggerSync() async {
    try {
      final result = await _coordinatorService.synchronize();
      return result.map((_) => null);
    } catch (e, st) {
      AppLogger.instance.error('Manual sync trigger failed', e, st);
      return Result.failure(PlatformFailure('Sync trigger failed', e));
    }
  }

  /// Gets the current sync status for UI display.
  Future<Map<String, dynamic>> getSyncStatus() async {
    final pendingCount = await _coordinatorService.getPendingCount();
    final lastSync = await _preferencesRepository.getLastSyncTimestamp();
    return {
      'pendingCount': pendingCount,
      'lastSyncTimestamp': lastSync?.toIso8601String(),
    };
  }
}
