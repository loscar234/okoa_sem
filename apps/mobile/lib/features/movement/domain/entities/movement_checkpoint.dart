import 'dart:convert';

import 'movement_session_status.dart';

/// Domain entity representing a persistent checkpoint of an in-flight movement session.
class MovementCheckpoint {
  final String occurrenceId;
  final int accumulatedSteps;
  final int? baselineRawSteps;
  final int? lastRawSteps;
  final MovementSessionStatus status;
  final DateTime updatedAt;

  const MovementCheckpoint({
    required this.occurrenceId,
    required this.accumulatedSteps,
    this.baselineRawSteps,
    this.lastRawSteps,
    required this.status,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'occurrenceId': occurrenceId,
      'accumulatedSteps': accumulatedSteps,
      'baselineRawSteps': baselineRawSteps,
      'lastRawSteps': lastRawSteps,
      'status': status.name,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory MovementCheckpoint.fromMap(Map<String, dynamic> map) {
    return MovementCheckpoint(
      occurrenceId: map['occurrenceId'] as String,
      accumulatedSteps: (map['accumulatedSteps'] as num?)?.toInt() ?? 0,
      baselineRawSteps: (map['baselineRawSteps'] as num?)?.toInt(),
      lastRawSteps: (map['lastRawSteps'] as num?)?.toInt(),
      status: MovementSessionStatus.fromString(map['status'] as String? ?? ''),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String).toUtc()
          : DateTime.now().toUtc(),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory MovementCheckpoint.fromJson(String source) {
    return MovementCheckpoint.fromMap(
      jsonDecode(source) as Map<String, dynamic>,
    );
  }

  MovementCheckpoint copyWith({
    String? occurrenceId,
    int? accumulatedSteps,
    int? baselineRawSteps,
    int? lastRawSteps,
    MovementSessionStatus? status,
    DateTime? updatedAt,
  }) {
    return MovementCheckpoint(
      occurrenceId: occurrenceId ?? this.occurrenceId,
      accumulatedSteps: accumulatedSteps ?? this.accumulatedSteps,
      baselineRawSteps: baselineRawSteps ?? this.baselineRawSteps,
      lastRawSteps: lastRawSteps ?? this.lastRawSteps,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MovementCheckpoint &&
          runtimeType == other.runtimeType &&
          occurrenceId == other.occurrenceId &&
          accumulatedSteps == other.accumulatedSteps &&
          baselineRawSteps == other.baselineRawSteps &&
          lastRawSteps == other.lastRawSteps &&
          status == other.status &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode =>
      occurrenceId.hashCode ^
      accumulatedSteps.hashCode ^
      baselineRawSteps.hashCode ^
      lastRawSteps.hashCode ^
      status.hashCode ^
      updatedAt.hashCode;

  @override
  String toString() {
    return 'MovementCheckpoint(occurrenceId: $occurrenceId, steps: $accumulatedSteps, '
        'status: ${status.name}, updatedAt: $updatedAt)';
  }
}
