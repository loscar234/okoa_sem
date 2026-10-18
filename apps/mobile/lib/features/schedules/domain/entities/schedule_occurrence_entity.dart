/// Pure Dart domain entity representing a concrete scheduled occurrence instance.
class ScheduleOccurrenceEntity {
  final String id;
  final String templateId;
  final DateTime scheduledDate;
  final DateTime? actualStartTime;
  final DateTime? actualEndTime;
  final String status;

  const ScheduleOccurrenceEntity({
    required this.id,
    required this.templateId,
    required this.scheduledDate,
    this.actualStartTime,
    this.actualEndTime,
    this.status = 'pending',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'templateId': templateId,
      'scheduledDate': scheduledDate.toUtc().toIso8601String(),
      'actualStartTime': actualStartTime?.toUtc().toIso8601String(),
      'actualEndTime': actualEndTime?.toUtc().toIso8601String(),
      'status': status,
    };
  }

  factory ScheduleOccurrenceEntity.fromMap(Map<String, dynamic> map) {
    return ScheduleOccurrenceEntity(
      id: map['id'] as String,
      templateId: map['templateId'] as String,
      scheduledDate: DateTime.parse(map['scheduledDate'] as String).toUtc(),
      actualStartTime: map['actualStartTime'] != null
          ? DateTime.parse(map['actualStartTime'] as String).toUtc()
          : null,
      actualEndTime: map['actualEndTime'] != null
          ? DateTime.parse(map['actualEndTime'] as String).toUtc()
          : null,
      status: map['status'] as String? ?? 'pending',
    );
  }

  ScheduleOccurrenceEntity copyWith({
    String? id,
    String? templateId,
    DateTime? scheduledDate,
    DateTime? actualStartTime,
    DateTime? actualEndTime,
    String? status,
  }) {
    return ScheduleOccurrenceEntity(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      actualStartTime: actualStartTime ?? this.actualStartTime,
      actualEndTime: actualEndTime ?? this.actualEndTime,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleOccurrenceEntity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          templateId == other.templateId &&
          scheduledDate == other.scheduledDate &&
          actualStartTime == other.actualStartTime &&
          actualEndTime == other.actualEndTime &&
          status == other.status;

  @override
  int get hashCode =>
      id.hashCode ^
      templateId.hashCode ^
      scheduledDate.hashCode ^
      actualStartTime.hashCode ^
      actualEndTime.hashCode ^
      status.hashCode;

  @override
  String toString() {
    return 'ScheduleOccurrenceEntity(id: $id, templateId: $templateId, date: $scheduledDate, status: $status)';
  }
}
