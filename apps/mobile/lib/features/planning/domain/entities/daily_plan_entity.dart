import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import 'planning_status.dart';

/// Pure Dart domain entity representing the complete daily schedule plan for a target calendar day.
class DailyPlanEntity {
  final DateTime targetDate;
  final List<ScheduleOccurrenceEntity> occurrences;
  final PlanningStatus status;
  final DateTime deadline;
  final DateTime? completionRecordedAt;

  const DailyPlanEntity({
    required this.targetDate,
    required this.occurrences,
    required this.status,
    required this.deadline,
    this.completionRecordedAt,
  });

  /// Whether the plan is currently frozen/locked due to passed deadline.
  bool get isLocked => status == PlanningStatus.locked;

  /// Whether the plan has been explicitly completed and finalized.
  bool get isComplete => status == PlanningStatus.planComplete;

  /// Whether the user can actively modify sessions for this target day.
  bool get canEdit =>
      status == PlanningStatus.planningOpen ||
      status == PlanningStatus.notConfigured;

  /// Total number of valid scheduled focus occurrences in this plan.
  int get occurrenceCount => occurrences.length;

  DailyPlanEntity copyWith({
    DateTime? targetDate,
    List<ScheduleOccurrenceEntity>? occurrences,
    PlanningStatus? status,
    DateTime? deadline,
    DateTime? completionRecordedAt,
    bool clearCompletionRecord = false,
  }) {
    return DailyPlanEntity(
      targetDate: targetDate ?? this.targetDate,
      occurrences: occurrences ?? this.occurrences,
      status: status ?? this.status,
      deadline: deadline ?? this.deadline,
      completionRecordedAt: clearCompletionRecord
          ? null
          : (completionRecordedAt ?? this.completionRecordedAt),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'targetDate': targetDate.toUtc().toIso8601String(),
      'occurrences': occurrences.map((o) => o.toMap()).toList(),
      'status': status.name,
      'deadline': deadline.toUtc().toIso8601String(),
      'completionRecordedAt': completionRecordedAt?.toUtc().toIso8601String(),
    };
  }

  factory DailyPlanEntity.fromMap(Map<String, dynamic> map) {
    return DailyPlanEntity(
      targetDate: DateTime.parse(map['targetDate'] as String).toUtc(),
      occurrences: (map['occurrences'] as List<dynamic>? ?? [])
          .map(
            (o) => ScheduleOccurrenceEntity.fromMap(o as Map<String, dynamic>),
          )
          .toList(),
      status: PlanningStatus.fromString(map['status'] as String? ?? ''),
      deadline: DateTime.parse(map['deadline'] as String).toUtc(),
      completionRecordedAt: map['completionRecordedAt'] != null
          ? DateTime.parse(map['completionRecordedAt'] as String).toUtc()
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyPlanEntity &&
          runtimeType == other.runtimeType &&
          targetDate == other.targetDate &&
          status == other.status &&
          deadline == other.deadline &&
          completionRecordedAt == other.completionRecordedAt &&
          _listEquals(occurrences, other.occurrences);

  @override
  int get hashCode =>
      targetDate.hashCode ^
      status.hashCode ^
      deadline.hashCode ^
      completionRecordedAt.hashCode ^
      occurrences.hashCode;

  static bool _listEquals<T>(List<T>? a, List<T>? b) {
    if (a == null) return b == null;
    if (b == null || a.length != b.length) return false;
    for (int index = 0; index < a.length; index += 1) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  @override
  String toString() {
    return 'DailyPlanEntity(targetDate: $targetDate, status: ${status.name}, '
        'occurrences: ${occurrences.length}, deadline: $deadline, '
        'completedAt: $completionRecordedAt)';
  }
}
