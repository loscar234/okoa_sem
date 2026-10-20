import 'sync_mutation.dart';

/// Represents a conflict detected during bidirectional synchronization.
class SyncConflict {
  final String localId;
  final SyncEntityType entityType;
  final int baseVersion;
  final int serverVersion;
  final Map<String, dynamic>? serverState;
  final String reason;

  const SyncConflict({
    required this.localId,
    required this.entityType,
    required this.baseVersion,
    required this.serverVersion,
    this.serverState,
    required this.reason,
  });

  factory SyncConflict.fromMap(Map<String, dynamic> map) {
    return SyncConflict(
      localId: map['localId'] as String? ?? '',
      entityType: SyncEntityType.fromString(
        map['entityType'] as String? ?? 'TASK',
      ),
      baseVersion: (map['baseVersion'] as num?)?.toInt() ?? 0,
      serverVersion: (map['serverVersion'] as num?)?.toInt() ?? 0,
      serverState: map['serverState'] as Map<String, dynamic>?,
      reason: map['reason'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'localId': localId,
      'entityType': entityType.wireName,
      'baseVersion': baseVersion,
      'serverVersion': serverVersion,
      'serverState': serverState,
      'reason': reason,
    };
  }
}
