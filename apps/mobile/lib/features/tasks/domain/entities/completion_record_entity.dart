/// Completion status of a scheduled task occurrence.
enum CompletionStatus {
  completed,
  missed,
  skipped,
  cancelled;

  static CompletionStatus fromString(String value) {
    return CompletionStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => CompletionStatus.missed,
    );
  }
}

/// Pure Dart domain entity recording the final resolution and verification of a task occurrence.
class CompletionRecordEntity {
  final String id;
  final String occurrenceId;
  final CompletionStatus status;
  final bool isVerifiedBySystem;
  final DateTime recordedAt;

  const CompletionRecordEntity({
    required this.id,
    required this.occurrenceId,
    required this.status,
    required this.isVerifiedBySystem,
    required this.recordedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'occurrenceId': occurrenceId,
      'status': status.name,
      'isVerifiedBySystem': isVerifiedBySystem,
      'recordedAt': recordedAt.toUtc().toIso8601String(),
    };
  }

  factory CompletionRecordEntity.fromMap(Map<String, dynamic> map) {
    return CompletionRecordEntity(
      id: map['id'] as String,
      occurrenceId: map['occurrenceId'] as String,
      status: CompletionStatus.fromString(map['status'] as String),
      isVerifiedBySystem: map['isVerifiedBySystem'] as bool? ?? false,
      recordedAt: DateTime.parse(map['recordedAt'] as String).toUtc(),
    );
  }

  CompletionRecordEntity copyWith({
    String? id,
    String? occurrenceId,
    CompletionStatus? status,
    bool? isVerifiedBySystem,
    DateTime? recordedAt,
  }) {
    return CompletionRecordEntity(
      id: id ?? this.id,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      status: status ?? this.status,
      isVerifiedBySystem: isVerifiedBySystem ?? this.isVerifiedBySystem,
      recordedAt: recordedAt ?? this.recordedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CompletionRecordEntity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          occurrenceId == other.occurrenceId &&
          status == other.status &&
          isVerifiedBySystem == other.isVerifiedBySystem &&
          recordedAt == other.recordedAt;

  @override
  int get hashCode =>
      id.hashCode ^
      occurrenceId.hashCode ^
      status.hashCode ^
      isVerifiedBySystem.hashCode ^
      recordedAt.hashCode;

  @override
  String toString() {
    return 'CompletionRecordEntity(id: $id, occurrenceId: $occurrenceId, status: ${status.name}, systemVerified: $isVerifiedBySystem)';
  }
}
