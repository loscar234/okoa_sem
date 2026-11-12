import '../../domain/entities/sync_conflict.dart';

/// Deltas payload containing changed domain entities from the cloud.
class SyncDeltasDto {
  final List<Map<String, dynamic>> tasks;
  final List<Map<String, dynamic>> scheduleTemplates;
  final List<Map<String, dynamic>> scheduleOccurrences;
  final List<Map<String, dynamic>> completionRecords;
  final List<Map<String, dynamic>> overrideRecords;
  final List<Map<String, dynamic>> auditLogs;

  const SyncDeltasDto({
    this.tasks = const [],
    this.scheduleTemplates = const [],
    this.scheduleOccurrences = const [],
    this.completionRecords = const [],
    this.overrideRecords = const [],
    this.auditLogs = const [],
  });

  factory SyncDeltasDto.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SyncDeltasDto();

    List<Map<String, dynamic>> parseList(dynamic list) {
      if (list is List) {
        return list
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      return const [];
    }

    return SyncDeltasDto(
      tasks: parseList(json['tasks']),
      scheduleTemplates: parseList(json['scheduleTemplates']),
      scheduleOccurrences: parseList(json['scheduleOccurrences']),
      completionRecords: parseList(json['completionRecords']),
      overrideRecords: parseList(json['overrideRecords']),
      auditLogs: parseList(json['auditLogs']),
    );
  }
}

class SyncRejectedDto {
  final String localId;
  final String? mutationId;
  final String reason;

  const SyncRejectedDto({
    required this.localId,
    this.mutationId,
    required this.reason,
  });

  factory SyncRejectedDto.fromJson(Map<String, dynamic> json) {
    return SyncRejectedDto(
      localId: json['localId']?.toString() ?? '',
      mutationId: json['mutationId']?.toString(),
      reason: json['reason']?.toString() ?? 'Rejected by server',
    );
  }
}

/// Response payload from backend `POST /sync`.
class SyncResponseDto {
  final String? batchId;
  final DateTime serverTimestamp;
  final List<String> applied;
  final List<String> duplicates;
  final List<SyncConflict> conflicts;
  final List<SyncRejectedDto> rejected;
  final SyncDeltasDto deltas;

  const SyncResponseDto({
    this.batchId,
    required this.serverTimestamp,
    this.applied = const [],
    this.duplicates = const [],
    this.conflicts = const [],
    this.rejected = const [],
    this.deltas = const SyncDeltasDto(),
  });

  factory SyncResponseDto.fromJson(Map<String, dynamic> json) {
    final serverTimestampStr = json['serverTimestamp'] as String?;
    final serverTimestamp = serverTimestampStr != null
        ? DateTime.tryParse(serverTimestampStr)?.toUtc() ??
              DateTime.now().toUtc()
        : DateTime.now().toUtc();

    final appliedList =
        (json['applied'] as List?)?.map((e) => e.toString()).toList() ?? [];

    final duplicatesList =
        (json['duplicates'] as List?)?.map((e) => e.toString()).toList() ?? [];

    final conflictsList =
        (json['conflicts'] as List?)
            ?.map(
              (c) => SyncConflict.fromMap(
                Map<String, dynamic>.from(c as Map<dynamic, dynamic>),
              ),
            )
            .toList() ??
        [];

    final rejectedList =
        (json['rejected'] as List?)
            ?.map(
              (r) => SyncRejectedDto.fromJson(
                Map<String, dynamic>.from(r as Map<dynamic, dynamic>),
              ),
            )
            .toList() ??
        [];

    final deltasDto = SyncDeltasDto.fromJson(
      json['deltas'] as Map<String, dynamic>?,
    );

    return SyncResponseDto(
      batchId: json['batchId'] as String?,
      serverTimestamp: serverTimestamp,
      applied: appliedList,
      duplicates: duplicatesList,
      conflicts: conflictsList,
      rejected: rejectedList,
      deltas: deltasDto,
    );
  }
}
