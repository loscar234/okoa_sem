/// Centralized minimum task duration validation for OKOA SEM.
///
/// This validator enforces the system-wide business rule that every time-based task
/// must have a minimum assigned duration of 30 minutes. Movement-only tasks are exempt
/// unless `enforceWithTime` is true.
library;

import 'package:flutter/material.dart';

import '../../features/tasks/domain/entities/task_entity.dart';

class TaskDurationValidator {
  /// The minimum required duration in minutes for time-based tasks.
  static const int minDurationMinutes = 30;

  /// Error message shown when duration validation fails.
  static const String errorMessage =
      'Task duration is too short. OKOA SEM requires a minimum of 30 minutes per task.';

  /// Informational message displayed near duration/time selection controls.
  static const String infoMessage =
      'Minimum task duration: 30 minutes. Every time-based task on OKOA SEM must be scheduled for at least 30 minutes.';

  /// Validates whether a given duration in minutes meets the minimum requirement.
  ///
  /// Returns `true` if [minutes] is >= 30, `false` otherwise.
  /// Handles null/zero/negative values as invalid.
  static bool isValidDurationMinutes(int? minutes) {
    if (minutes == null) return false;
    return minutes >= minDurationMinutes;
  }

  /// Validates a [TaskEntity]'s assigned duration based on its type and configuration.
  ///
  /// For `TaskType.time` and `TaskType.application` tasks: durationMinutes must be >= 30.
  /// For `TaskType.movement` tasks:
  /// - If `enforceWithTime` is false: always valid (duration is optional).
  /// - If `enforceWithTime` is true: durationMinutes must be >= 30.
  ///
  /// Returns `true` if the task's effective duration requirement is satisfied.
  static bool isTaskValid(TaskEntity task) {
    // Movement-only tasks without time enforcement are exempt
    if (task.taskType == TaskType.movement && !task.enforceWithTime) {
      return true;
    }

    // All other time-based tasks require a valid duration
    return isValidDurationMinutes(task.durationMinutes);
  }

  /// Validates a schedule's duration from start and end times.
  ///
  /// Calculates the duration in minutes between [startTime] and [endTime]
  /// (both in "HH:mm" 24-hour format) and checks if it meets the minimum.
  ///
  /// Handles midnight-crossing schedules (e.g., 23:50 to 00:20 = 30 minutes).
  /// Only accepts midnight crossing when start is in late evening (>= 18:00)
  /// and end is in early morning (<= 06:00), which represents typical overnight sessions.
  ///
  /// Returns `true` if the interval is >= 30 minutes, `false` otherwise.
  /// Returns `false` if parsing fails.
  static bool isScheduleValid(String startTime, String endTime) {
    try {
      final startParts = startTime.split(':');
      final endParts = endTime.split(':');
      if (startParts.length != 2 || endParts.length != 2) {
        return false;
      }
      final startHour = int.parse(startParts[0]);
      final startMinute = int.parse(startParts[1]);
      final endHour = int.parse(endParts[0]);
      final endMinute = int.parse(endParts[1]);

      final startTotal = startHour * 60 + startMinute;
      final endTotal = endHour * 60 + endMinute;

      // Same day: end must be after start
      if (endTotal > startTotal) {
        return (endTotal - startTotal) >= minDurationMinutes;
      }

      // End <= Start: could be midnight crossing or invalid same-day
      // Only accept as midnight crossing if it matches typical overnight pattern:
      // start in late evening (>= 18:00) AND end in early morning (<= 06:00)
      const int lateEveningThreshold = 18 * 60; // 18:00
      const int earlyMorningThreshold = 6 * 60;  // 06:00

      final startTotalMinutes = startHour * 60 + startMinute;
      final endTotalMinutes = endHour * 60 + endMinute;

      // Check if this is a valid midnight crossing pattern
      final isValidMidnightCrossing =
          startTotalMinutes >= lateEveningThreshold &&
          endTotalMinutes <= earlyMorningThreshold;

      if (!isValidMidnightCrossing) {
        // Invalid: same-day with end <= start, or midnight crossing outside typical pattern
        return false;
      }

      // Valid midnight crossing: calculate duration across midnight
      final durationMinutes = (24 * 60 - startTotalMinutes) + endTotalMinutes;
      return durationMinutes >= minDurationMinutes;
    } catch (_) {
      return false;
    }
  }

  /// Validates a schedule's duration from [TimeOfDay] objects.
  ///
  /// Returns `true` if the interval between [start] and [end] is >= 30 minutes.
  /// Handles midnight-crossing schedules.
  /// Only accepts midnight crossing when start is in late evening (>= 18:00)
  /// and end is in early morning (<= 06:00).
  static bool isScheduleValidFromTimeOfDay(
    TimeOfDay start,
    TimeOfDay end,
  ) {
    final startMinutes = start.hour * 60 + start.minute;
    final endMinutes = end.hour * 60 + end.minute;

    // Same day: end must be after start
    if (endMinutes > startMinutes) {
      return (endMinutes - startMinutes) >= minDurationMinutes;
    }

    // End <= Start: check if valid midnight crossing pattern
    const int lateEveningThreshold = 18 * 60; // 18:00
    const int earlyMorningThreshold = 6 * 60;  // 06:00

    final isValidMidnightCrossing =
        startMinutes >= lateEveningThreshold && endMinutes <= earlyMorningThreshold;

    if (!isValidMidnightCrossing) {
      return false;
    }

    // Valid midnight crossing
    final durationMinutes = (24 * 60 - startMinutes) + endMinutes;
    return durationMinutes >= minDurationMinutes;
  }

  /// Parses a duration string from user input.
  ///
  /// Returns the parsed minutes if valid and positive, `null` otherwise.
  static int? parseDurationMinutes(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    final parsed = int.tryParse(input.trim());
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }
}