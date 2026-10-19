import 'package:flutter/material.dart';

/// Pure Dart domain entity representing the daily planning deadline configuration.
class PlanningDeadlineConfig {
  final TimeOfDay time;
  final String timezonePolicy;

  const PlanningDeadlineConfig({
    required this.time,
    required this.timezonePolicy,
  });

  Map<String, dynamic> toMap() {
    return {
      'hour': time.hour,
      'minute': time.minute,
      'timezonePolicy': timezonePolicy,
    };
  }

  factory PlanningDeadlineConfig.fromMap(Map<String, dynamic> map) {
    return PlanningDeadlineConfig(
      time: TimeOfDay(
        hour: map['hour'] as int? ?? 21,
        minute: map['minute'] as int? ?? 0,
      ),
      timezonePolicy: map['timezonePolicy'] as String? ?? 'local',
    );
  }

  PlanningDeadlineConfig copyWith({TimeOfDay? time, String? timezonePolicy}) {
    return PlanningDeadlineConfig(
      time: time ?? this.time,
      timezonePolicy: timezonePolicy ?? this.timezonePolicy,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlanningDeadlineConfig &&
          runtimeType == other.runtimeType &&
          time.hour == other.time.hour &&
          time.minute == other.time.minute &&
          timezonePolicy == other.timezonePolicy;

  @override
  int get hashCode =>
      time.hour.hashCode ^ time.minute.hashCode ^ timezonePolicy.hashCode;

  @override
  String toString() {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return 'PlanningDeadlineConfig(time: $h:$m, tz: $timezonePolicy)';
  }
}
