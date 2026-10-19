import '../../../../core/errors/exceptions.dart';
import '../entities/planning_deadline_config.dart';

/// Pure Dart domain service evaluating whether daily planning deadlines have elapsed.
class DeadlineEvaluator {
  const DeadlineEvaluator._();

  /// Calculates the absolute [DateTime] of the planning cutoff deadline for [targetDate].
  ///
  /// The deadline is set on the calendar day prior to [targetDate] at the wall-clock
  /// time specified in [deadlineConfig].
  /// E.g. For Wednesday targetDate, deadline is Tuesday at 21:00.
  static DateTime calculateDeadline({
    required PlanningDeadlineConfig deadlineConfig,
    required DateTime targetDate,
  }) {
    final dayBefore = targetDate.subtract(const Duration(days: 1));
    return DateTime(
      dayBefore.year,
      dayBefore.month,
      dayBefore.day,
      deadlineConfig.time.hour,
      deadlineConfig.time.minute,
    );
  }

  /// Determines whether the planning deadline for [targetDate] has elapsed relative to [currentLocalTime].
  ///
  /// Evaluates strictly: returns `true` if and only if [currentLocalTime] is after the deadline instant.
  /// Throws [TimezoneAnomalyException] if [currentTimeZone] does not match [deadlineConfig.timezonePolicy].
  static bool isDeadlinePassed({
    required PlanningDeadlineConfig deadlineConfig,
    required DateTime targetDate,
    required DateTime currentLocalTime,
    required String currentTimeZone,
  }) {
    if (currentTimeZone != deadlineConfig.timezonePolicy) {
      throw TimezoneAnomalyException(
        'Timezone anomaly detected: current device timezone "$currentTimeZone" '
        'does not match deadline policy "${deadlineConfig.timezonePolicy}".',
      );
    }

    final deadlineTime = calculateDeadline(
      deadlineConfig: deadlineConfig,
      targetDate: targetDate,
    );
    return currentLocalTime.isAfter(deadlineTime);
  }
}
