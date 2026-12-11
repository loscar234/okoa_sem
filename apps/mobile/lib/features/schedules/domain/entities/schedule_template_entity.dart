/// Pure Dart domain entity representing recurring scheduling rules for a task.
class ScheduleTemplateEntity {
  final String id;
  final String name;
  final String? dateKey;
  final String taskId;
  final String startTime;
  final String endTime;
  final List<int> recurrenceRules;
  final String timezonePolicy;

  const ScheduleTemplateEntity({
    required this.id,
    this.name = '',
    this.dateKey,
    this.taskId = '',
    required this.startTime,
    required this.endTime,
    required this.recurrenceRules,
    required this.timezonePolicy,
  });

  /// Whether this template defines a repeating weekly schedule.
  bool get isRecurring => recurrenceRules.isNotEmpty;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'dateKey': dateKey,
      'taskId': taskId,
      'startTime': startTime,
      'endTime': endTime,
      'recurrenceRules': recurrenceRules,
      'timezonePolicy': timezonePolicy,
    };
  }

  factory ScheduleTemplateEntity.fromMap(Map<String, dynamic> map) {
    return ScheduleTemplateEntity(
      id: map['id'] as String,
      name: map['name'] as String? ?? '',
      dateKey: map['dateKey'] as String?,
      taskId: map['taskId'] as String? ?? '',
      startTime: map['startTime'] as String,
      endTime: map['endTime'] as String,
      recurrenceRules: List<int>.from(map['recurrenceRules'] as List),
      timezonePolicy: map['timezonePolicy'] as String? ?? '',
    );
  }

  ScheduleTemplateEntity copyWith({
    String? id,
    String? name,
    String? dateKey,
    String? taskId,
    String? startTime,
    String? endTime,
    List<int>? recurrenceRules,
    String? timezonePolicy,
  }) {
    return ScheduleTemplateEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      dateKey: dateKey ?? this.dateKey,
      taskId: taskId ?? this.taskId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      recurrenceRules: recurrenceRules ?? this.recurrenceRules,
      timezonePolicy: timezonePolicy ?? this.timezonePolicy,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleTemplateEntity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          dateKey == other.dateKey &&
          taskId == other.taskId &&
          startTime == other.startTime &&
          endTime == other.endTime &&
          _listEquals(recurrenceRules, other.recurrenceRules) &&
          timezonePolicy == other.timezonePolicy;

  @override
  int get hashCode =>
      id.hashCode ^
      name.hashCode ^
      (dateKey?.hashCode ?? 0) ^
      taskId.hashCode ^
      startTime.hashCode ^
      endTime.hashCode ^
      recurrenceRules.hashCode ^
      timezonePolicy.hashCode;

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
    return 'ScheduleTemplateEntity(id: $id, taskId: $taskId, start: $startTime, end: $endTime, tz: $timezonePolicy)';
  }
}
