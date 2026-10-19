import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';

/// Pure Dart result object representing the outcome of daily plan validation.
class ValidationResult {
  final bool isValid;
  final String? errorMessage;

  const ValidationResult._({required this.isValid, this.errorMessage});

  factory ValidationResult.success() => const ValidationResult._(isValid: true);

  factory ValidationResult.failure(String message) =>
      ValidationResult._(isValid: false, errorMessage: message);
}

/// Pure Dart domain service evaluating daily plan completeness and temporal constraints.
class DailyPlanValidator {
  const DailyPlanValidator._();

  /// Validates a list of [occurrences] against the 5 completeness rules for [targetDate].
  ///
  /// Criteria:
  /// 1. Not Empty: Must have at least one scheduled task.
  /// 2. Not Cancelled: No occurrence can carry a 'cancelled' status.
  /// 3. Valid Timestamps: All occurrences must have non-null start and end times.
  /// 4. Date Boundaries: Occurrences must begin and end on the target calendar day (no midnight crossings).
  /// 5. No Overlaps: No two occurrences may mathematically intersect.
  static ValidationResult validatePlan({
    required List<ScheduleOccurrenceEntity> occurrences,
    required DateTime targetDate,
  }) {
    // 1. Not Empty Rule
    if (occurrences.isEmpty) {
      return ValidationResult.failure(
        'Plan must contain at least one scheduled task.',
      );
    }

    // 2. Not Cancelled Rule
    for (final occurrence in occurrences) {
      if (occurrence.status.toLowerCase() == 'cancelled') {
        return ValidationResult.failure('Plan cannot contain cancelled tasks.');
      }
    }

    // 3 & 4. Valid Timestamps & Date Boundaries (Midnight Crossing)
    for (final occurrence in occurrences) {
      final start = occurrence.actualStartTime;
      final end = occurrence.actualEndTime;

      if (start == null || end == null) {
        return ValidationResult.failure(
          'Every scheduled task must have valid start and end times.',
        );
      }

      if (!end.isAfter(start)) {
        return ValidationResult.failure('End time must be after start time.');
      }

      // Verify that start matches targetDate (local or UTC calendar date match)
      final sameDayStart =
          (start.year == targetDate.year &&
              start.month == targetDate.month &&
              start.day == targetDate.day) ||
          (start.toLocal().year == targetDate.toLocal().year &&
              start.toLocal().month == targetDate.toLocal().month &&
              start.toLocal().day == targetDate.toLocal().day);

      if (!sameDayStart) {
        return ValidationResult.failure(
          'All tasks must be scheduled on the target calendar day.',
        );
      }

      // Verify that end matches start day (blocking midnight crossover)
      final sameDayEnd =
          (end.year == start.year &&
              end.month == start.month &&
              end.day == start.day) &&
          (end.toLocal().year == start.toLocal().year &&
              end.toLocal().month == start.toLocal().month &&
              end.toLocal().day == start.toLocal().day);

      if (!sameDayEnd) {
        return ValidationResult.failure(
          'Tasks must end on the same calendar day they start.',
        );
      }
    }

    // 5. No Overlaps Rule: Check all pairs for intersection (S_a < E_b && S_b < E_a)
    for (int i = 0; i < occurrences.length; i++) {
      final aStart = occurrences[i].actualStartTime!;
      final aEnd = occurrences[i].actualEndTime!;

      for (int j = i + 1; j < occurrences.length; j++) {
        final bStart = occurrences[j].actualStartTime!;
        final bEnd = occurrences[j].actualEndTime!;

        final overlaps = aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
        if (overlaps) {
          return ValidationResult.failure('Schedules cannot overlap.');
        }
      }
    }

    return ValidationResult.success();
  }
}
