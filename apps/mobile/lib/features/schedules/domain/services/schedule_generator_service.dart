import '../entities/schedule_occurrence_entity.dart';
import '../entities/schedule_template_entity.dart';

/// Pure Dart domain service that expands a recurring [ScheduleTemplateEntity]
/// into concrete [ScheduleOccurrenceEntity] instances across a bounded calendar window.
///
/// Guaranteed to be idempotent: generating occurrences for the same template and date
/// produces deterministic IDs, preventing duplication or state collisions.
class ScheduleGeneratorService {
  const ScheduleGeneratorService();

  /// Generates a list of [ScheduleOccurrenceEntity] records for [template] between
  /// [windowStart] and [windowEnd] (inclusive).
  ///
  /// For every day within the calendar window:
  /// - Checks if the ISO-8601 weekday (1=Mon, 7=Sun) is present in [template.recurrenceRules].
  /// - Formulates a deterministic occurrence ID: `${template.id}_YYYYMMDD`.
  /// - Applies [template.startTime] and [template.endTime] to the local calendar day
  ///   and converts them to UTC instants for [ScheduleOccurrenceEntity.actualStartTime]
  ///   and [ScheduleOccurrenceEntity.actualEndTime].
  /// - Sets [ScheduleOccurrenceEntity.scheduledDate] to UTC midnight for consistent daily indexing.
  List<ScheduleOccurrenceEntity> generateOccurrences({
    required ScheduleTemplateEntity template,
    required DateTime windowStart,
    required DateTime windowEnd,
  }) {
    if (template.recurrenceRules.isEmpty) {
      return const [];
    }

    // Parse start and end times (formatted as "HH:mm")
    final startParts = template.startTime.split(':');
    final startHour = int.parse(startParts[0]);
    final startMinute = int.parse(startParts[1]);

    final endParts = template.endTime.split(':');
    final endHour = int.parse(endParts[0]);
    final endMinute = int.parse(endParts[1]);

    final occurrences = <ScheduleOccurrenceEntity>[];

    // Normalize start and end to calendar days (midnight local)
    DateTime currentDay = DateTime(
      windowStart.year,
      windowStart.month,
      windowStart.day,
    );
    final lastDay = DateTime(windowEnd.year, windowEnd.month, windowEnd.day);

    while (!currentDay.isAfter(lastDay)) {
      if (template.recurrenceRules.contains(currentDay.weekday)) {
        final year = currentDay.year;
        final monthStr = currentDay.month.toString().padLeft(2, '0');
        final dayStr = currentDay.day.toString().padLeft(2, '0');

        // Deterministic ID guarantees absolute idempotency across repeated generator runs
        final occurrenceId = '${template.id}_$year$monthStr$dayStr';

        // Apply start and end times to the specific local day, then convert to UTC
        final localStartTime = DateTime(
          year,
          currentDay.month,
          currentDay.day,
          startHour,
          startMinute,
        );
        final localEndTime = DateTime(
          year,
          currentDay.month,
          currentDay.day,
          endHour,
          endMinute,
        );

        final actualStartTimeUtc = localStartTime.toUtc();
        final actualEndTimeUtc = localEndTime.toUtc();
        final scheduledDateUtc = DateTime.utc(
          year,
          currentDay.month,
          currentDay.day,
        );

        occurrences.add(
          ScheduleOccurrenceEntity(
            id: occurrenceId,
            templateId: template.id,
            scheduledDate: scheduledDateUtc,
            actualStartTime: actualStartTimeUtc,
            actualEndTime: actualEndTimeUtc,
            status: 'pending',
          ),
        );
      }

      // Advance by one calendar day (immune to DST hour shifts)
      currentDay = DateTime(
        currentDay.year,
        currentDay.month,
        currentDay.day + 1,
      );
    }

    return occurrences;
  }
}
