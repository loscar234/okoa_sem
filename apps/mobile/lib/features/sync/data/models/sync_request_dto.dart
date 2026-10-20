import '../../domain/entities/sync_mutation.dart';

/// Request DTO sent to backend `POST /sync`.
class SyncRequestDto {
  final DateTime? lastSyncTimestamp;
  final List<SyncMutation> mutations;

  const SyncRequestDto({this.lastSyncTimestamp, this.mutations = const []});

  Map<String, dynamic> toJson() {
    return {
      if (lastSyncTimestamp != null)
        'lastSyncTimestamp': lastSyncTimestamp!.toUtc().toIso8601String(),
      'mutations': mutations.map((m) => m.toRemoteJson()).toList(),
    };
  }
}
