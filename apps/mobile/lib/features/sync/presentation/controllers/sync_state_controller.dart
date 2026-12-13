import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/network_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/utilities/result.dart';
import '../../data/datasources/sync_remote_data_source.dart';
import '../../data/models/sync_response_dto.dart';
import '../../data/services/sync_coordinator_service.dart';
import '../../domain/entities/sync_mutation.dart';
import '../../domain/entities/sync_state.dart';

import '../services/sync_lifecycle_coordinator.dart';

/// Provider for [SyncRemoteDataSource].
final syncRemoteDataSourceProvider = Provider<SyncRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  final secureStorage = ref.watch(secureStorageProvider);
  return SyncRemoteDataSourceImpl(dio: dio, secureStorage: secureStorage);
});

/// Provider for [SyncCoordinatorService].
final syncCoordinatorServiceProvider = Provider<SyncCoordinatorService>((ref) {
  final database = ref.watch(appDatabaseProvider);
  final preferencesRepository = ref.watch(preferencesRepositoryProvider);
  final remoteDataSource = ref.watch(syncRemoteDataSourceProvider);

  return SyncCoordinatorService(
    database: database,
    preferencesRepository: preferencesRepository,
    remoteDataSource: remoteDataSource,
  );
});

/// Provider for [SyncLifecycleCoordinator].
final syncLifecycleCoordinatorProvider = Provider<SyncLifecycleCoordinator>((
  ref,
) {
  final database = ref.watch(appDatabaseProvider);
  final preferencesRepository = ref.watch(preferencesRepositoryProvider);
  final coordinatorService = ref.watch(syncCoordinatorServiceProvider);
  final lifecycle = SyncLifecycleCoordinator(
    database: database,
    preferencesRepository: preferencesRepository,
    coordinatorService: coordinatorService,
  );
  return lifecycle;
});

/// Riverpod Notifier managing sync UI state and user sync actions.
class SyncStateController extends Notifier<SyncState> {
  late final SyncCoordinatorService _coordinator;

  @override
  SyncState build() {
    _coordinator = ref.watch(syncCoordinatorServiceProvider);
    _initializeAsync();
    return const SyncState(status: SyncStatus.synced);
  }

  Future<void> _initializeAsync() async {
    final pendingCount = await _coordinator.getPendingCount();
    final lastSync = await _coordinator.preferencesRepository
        .getLastSyncTimestamp();

    state = state.copyWith(
      status: pendingCount > 0 ? SyncStatus.changesPending : SyncStatus.synced,
      pendingMutationsCount: pendingCount,
      lastSyncTimestamp: lastSync,
    );
  }

  /// Queues a local offline mutation and transitions status to [SyncStatus.changesPending].
  Future<String> queueMutation({
    required String entityId,
    required SyncEntityType entityType,
    required SyncAction action,
    int baseVersion = 0,
    required Map<String, dynamic> payload,
  }) async {
    final id = await _coordinator.queueMutation(
      entityId: entityId,
      entityType: entityType,
      action: action,
      baseVersion: baseVersion,
      payload: payload,
    );

    final pendingCount = await _coordinator.getPendingCount();
    state = state.copyWith(
      status: SyncStatus.changesPending,
      pendingMutationsCount: pendingCount,
    );

    return id;
  }

  /// Manually or automatically triggers synchronization.
  Future<void> triggerSync({int maxRetries = 3}) async {
    if (state.status == SyncStatus.synchronizing) {
      return;
    }

    state = state.copyWith(
      status: SyncStatus.synchronizing,
      errorMessage: null,
    );

    final result = await _coordinator.synchronize(maxRetries: maxRetries);

    final pendingCount = await _coordinator.getPendingCount();
    final lastSync = await _coordinator.preferencesRepository
        .getLastSyncTimestamp();

    if (result.isSuccess) {
      final response = (result as Success<SyncResponseDto>).value;
      if (response.conflicts.isNotEmpty) {
        state = state.copyWith(
          status: SyncStatus.conflictNeedsAttention,
          pendingMutationsCount: pendingCount,
          lastSyncTimestamp: lastSync,
          conflicts: response.conflicts,
        );
      } else if (pendingCount > 0) {
        state = state.copyWith(
          status: SyncStatus.changesPending,
          pendingMutationsCount: pendingCount,
          lastSyncTimestamp: lastSync,
          conflicts: const [],
        );
      } else {
        state = state.copyWith(
          status: SyncStatus.synced,
          pendingMutationsCount: 0,
          lastSyncTimestamp: lastSync,
          conflicts: const [],
        );
      }
    } else {
      final failure = (result as FailureResult<SyncResponseDto>).failure;

      if (failure is AuthFailure) {
        state = state.copyWith(
          status: SyncStatus.signInRequired,
          errorMessage: failure.message,
          pendingMutationsCount: pendingCount,
        );
      } else if (failure is NetworkFailure) {
        state = state.copyWith(
          status: SyncStatus.offline,
          errorMessage: failure.message,
          pendingMutationsCount: pendingCount,
        );
      } else {
        state = state.copyWith(
          status: SyncStatus.syncFailed,
          errorMessage: failure.message,
          pendingMutationsCount: pendingCount,
        );
      }
    }
  }

  /// Retries a previously failed or offline sync attempt.
  Future<void> retryFailedSync() async {
    await triggerSync();
  }
}

/// Provider for [SyncStateController] exposing reactive [SyncState].
final syncStateControllerProvider =
    NotifierProvider<SyncStateController, SyncState>(SyncStateController.new);
