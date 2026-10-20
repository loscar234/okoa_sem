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

/// Response payload from backend `POST /sync`.
class SyncResponseDto {
  final DateTime serverTimestamp;
  final List<String> applied;
  final List<SyncConflict> conflicts;
  final SyncDeltasDto deltas;

  const SyncResponseDto({
    required this.serverTimestamp,
    this.applied = const [],
    this.conflicts = const [],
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

    final conflictsList =
        (json['conflicts'] as List?)
            ?.map(
              (c) => SyncConflict.fromMap(
                Map<String, dynamic>.from(c as Map<dynamic, dynamic>),
              ),
            )
            .toList() ??
        [];

    final deltasDto = SyncDeltasDto.fromJson(
      json['deltas'] as Map<String, dynamic>?,
    );

    return SyncResponseDto(
      serverTimestamp: serverTimestamp,
      applied: appliedList,
      conflicts: conflictsList,
      deltas: deltasDto,
    );
  }
}
