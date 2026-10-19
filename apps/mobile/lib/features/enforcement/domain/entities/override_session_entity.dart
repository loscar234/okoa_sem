/// Pure Dart domain model representing an active or completed enforcement override session.
class OverrideSessionEntity {
  final String id;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String reason;
  final bool isEmergency;
  final String? occurrenceId;
  final String? taskId;

  const OverrideSessionEntity({
    required this.id,
    required this.createdAt,
    required this.expiresAt,
    required this.reason,
    this.isEmergency = false,
    this.occurrenceId,
    this.taskId,
  });

  /// Evaluates whether the override duration has elapsed relative to [currentTime].
  bool isExpired(DateTime currentTime) {
    final currentUtc = currentTime.toUtc();
    final expiresUtc = expiresAt.toUtc();
    return !currentUtc.isBefore(expiresUtc);
  }

  /// Calculates the remaining active duration relative to [currentTime].
  /// Returns [Duration.zero] if already expired.
  Duration remainingDuration(DateTime currentTime) {
    if (isExpired(currentTime)) return Duration.zero;
    return expiresAt.toUtc().difference(currentTime.toUtc());
  }

  /// Calculates the remaining active seconds.
  int remainingSeconds(DateTime currentTime) {
    return remainingDuration(currentTime).inSeconds;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'expiresAt': expiresAt.toUtc().toIso8601String(),
      'reason': reason,
      'isEmergency': isEmergency,
      'occurrenceId': occurrenceId,
      'taskId': taskId,
    };
  }

  factory OverrideSessionEntity.fromMap(Map<String, dynamic> map) {
    return OverrideSessionEntity(
      id: map['id'] as String,
      createdAt: DateTime.parse(map['createdAt'] as String).toUtc(),
      expiresAt: DateTime.parse(map['expiresAt'] as String).toUtc(),
      reason: map['reason'] as String? ?? '',
      isEmergency: map['isEmergency'] as bool? ?? false,
      occurrenceId: map['occurrenceId'] as String?,
      taskId: map['taskId'] as String?,
    );
  }

  OverrideSessionEntity copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? expiresAt,
    String? reason,
    bool? isEmergency,
    String? occurrenceId,
    String? taskId,
  }) {
    return OverrideSessionEntity(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      reason: reason ?? this.reason,
      isEmergency: isEmergency ?? this.isEmergency,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      taskId: taskId ?? this.taskId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OverrideSessionEntity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          createdAt == other.createdAt &&
          expiresAt == other.expiresAt &&
          reason == other.reason &&
          isEmergency == other.isEmergency &&
          occurrenceId == other.occurrenceId &&
          taskId == other.taskId;

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    expiresAt,
    reason,
    isEmergency,
    occurrenceId,
    taskId,
  );

  @override
  String toString() {
    return 'OverrideSessionEntity(id: $id, reason: $reason, isEmergency: $isEmergency, createdAt: $createdAt, expiresAt: $expiresAt)';
  }
}
