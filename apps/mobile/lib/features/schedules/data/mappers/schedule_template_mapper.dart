import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/schedule_template_entity.dart';

/// Extension methods for mapping between pure domain [ScheduleTemplateEntity]
/// and Drift SQLite database models ([LocalScheduleTemplate], [LocalScheduleTemplatesCompanion]).
extension ScheduleTemplateEntityMapper on ScheduleTemplateEntity {
  /// Converts a pure domain [ScheduleTemplateEntity] into a Drift [LocalScheduleTemplatesCompanion]
  /// for insertion or update. Recurrence rules are serialized as JSON string.
  LocalScheduleTemplatesCompanion toCompanion() {
    return LocalScheduleTemplatesCompanion.insert(
      id: id,
      name: Value(name),
      dateKey: Value(dateKey),
      taskId: Value(taskId),
      startTime: startTime,
      endTime: endTime,
      recurrenceRules: jsonEncode(recurrenceRules),
      timezonePolicy: timezonePolicy,
    );
  }
}

extension LocalScheduleTemplateMapper on LocalScheduleTemplate {
  /// Converts a Drift SQLite database row [LocalScheduleTemplate] into a pure domain [ScheduleTemplateEntity].
  ScheduleTemplateEntity toDomain() {
    return ScheduleTemplateEntity(
      id: id,
      name: name,
      dateKey: dateKey,
      taskId: taskId ?? '',
      startTime: startTime,
      endTime: endTime,
      recurrenceRules: List<int>.from(jsonDecode(recurrenceRules) as List),
      timezonePolicy: timezonePolicy,
    );
  }
}
