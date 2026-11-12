import 'dart:convert';

/// Domain representation of entities synchronizable with the OKOA SEM cloud.
enum SyncEntityType {
  task('TASK'),
  scheduleTemplate('SCHEDULE_TEMPLATE'),
  scheduleOccurrence('SCHEDULE_OCCURRENCE'),
  completion('COMPLETION'),
  override('OVERRIDE'),
  audit('AUDIT'),
  restrictionEvent('RESTRICTION_EVENT');

  final String wireName;
  const SyncEntityType(this.wireName);

  static SyncEntityType fromString(String value) {
    for (final type in SyncEntityType.values) {
      if (type.wireName == value || type.name == value) {
        return type;
      }
    }
    throw ArgumentError('Unknown SyncEntityType: $value');
  }
}

/// Action performed by the mutation.
enum SyncAction {
  upsert('UPSERT'),
  delete('DELETE');

  final String wireName;
  const SyncAction(this.wireName);

  static SyncAction fromString(String value) {
    for (final action in SyncAction.values) {
      if (action.wireName == value || action.name == value) {
        return action;
      }
    }
    throw ArgumentError('Unknown SyncAction: $value');
  }
}

/// Represents an offline-first mutation recorded in local SQLite awaiting cloud synchronization.
class SyncMutation {
  final String id;
  final String entityId;
  final SyncEntityType entityType;
  final SyncAction action;
  final int baseVersion;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  const SyncMutation({
    required this.id,
    required this.entityId,
    required this.entityType,
    required this.action,
    required this.baseVersion,
    required this.payload,
    required this.createdAt,
  });

  Map<String, dynamic> toRemoteJson() {
    return {
      'localId': entityId,
      'mutationId': id,
      'entityType': entityType.wireName,
      'action': action.wireName,
      'baseVersion': baseVersion,
      'occurredAt': createdAt.toUtc().toIso8601String(),
      'payload': payload,
    };
  }

  factory SyncMutation.fromDatabase({
    required String id,
    required String entityId,
    required String entityType,
    required String action,
    required int baseVersion,
    required String payload,
    required DateTime createdAt,
  }) {
    Map<String, dynamic> parsedPayload = {};
    try {
      parsedPayload = jsonDecode(payload) as Map<String, dynamic>;
    } catch (_) {
      parsedPayload = {};
    }

    return SyncMutation(
      id: id,
      entityId: entityId,
      entityType: SyncEntityType.fromString(entityType),
      action: SyncAction.fromString(action),
      baseVersion: baseVersion,
      payload: parsedPayload,
      createdAt: createdAt,
    );
  }
}
