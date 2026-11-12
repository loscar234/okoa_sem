import '../../domain/entities/sync_mutation.dart';

/// Request DTO sent to backend `POST /sync`.
class SyncRequestDto {
  final String? batchId;
  final DateTime? lastSyncTimestamp;
  final int? pendingQueueCount;
  final List<SyncMutation> mutations;

  const SyncRequestDto({
    this.batchId,
    this.lastSyncTimestamp,
    this.pendingQueueCount,
    this.mutations = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      if (batchId != null) 'batchId': batchId,
      if (lastSyncTimestamp != null)
        'lastSyncTimestamp': lastSyncTimestamp!.toUtc().toIso8601String(),
      if (pendingQueueCount != null) 'pendingQueueCount': pendingQueueCount,
      'mutations': mutations.map((m) => m.toRemoteJson()).toList(),
    };
  }
}
