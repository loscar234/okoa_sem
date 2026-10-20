import 'sync_conflict.dart';

/// Explicit status representing synchronization states in the client.
enum SyncStatus {
  /// Local state and cloud state are completely reconciled.
  synced,

  /// Mutations are recorded locally in SQLite and pending sync.
  changesPending,

  /// Active synchronization HTTP transaction is in flight.
  synchronizing,

  /// Device is disconnected or remote server unreachable; pending items safely preserved.
  offline,

  /// Concurrent edit conflicts require user attention or resolution.
  conflictNeedsAttention,

  /// Access token expired or invalid; authentication required.
  signInRequired,

  /// Fatal/non-recoverable sync failure.
  syncFailed,
}

/// Domain state model consumed by UI and app controllers.
class SyncState {
  final SyncStatus status;
  final int pendingMutationsCount;
  final DateTime? lastSyncTimestamp;
  final String? errorMessage;
  final List<SyncConflict> conflicts;

  const SyncState({
    required this.status,
    this.pendingMutationsCount = 0,
    this.lastSyncTimestamp,
    this.errorMessage,
    this.conflicts = const [],
  });

  bool get isSynchronizing => status == SyncStatus.synchronizing;
  bool get hasPendingChanges => pendingMutationsCount > 0;
  bool get hasConflicts => conflicts.isNotEmpty;

  SyncState copyWith({
    SyncStatus? status,
    int? pendingMutationsCount,
    DateTime? lastSyncTimestamp,
    String? errorMessage,
    List<SyncConflict>? conflicts,
  }) {
    return SyncState(
      status: status ?? this.status,
      pendingMutationsCount:
          pendingMutationsCount ?? this.pendingMutationsCount,
      lastSyncTimestamp: lastSyncTimestamp ?? this.lastSyncTimestamp,
      errorMessage: errorMessage ?? this.errorMessage,
      conflicts: conflicts ?? this.conflicts,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncState &&
          other.runtimeType == runtimeType &&
          other.status == status &&
          other.pendingMutationsCount == pendingMutationsCount &&
          other.lastSyncTimestamp == lastSyncTimestamp &&
          other.errorMessage == errorMessage &&
          other.conflicts.length == conflicts.length);

  @override
  int get hashCode => Object.hash(
    status,
    pendingMutationsCount,
    lastSyncTimestamp,
    errorMessage,
    conflicts.length,
  );

  @override
  String toString() =>
      'SyncState(status: $status, pending: $pendingMutationsCount, lastSync: $lastSyncTimestamp, conflicts: ${conflicts.length})';
}
