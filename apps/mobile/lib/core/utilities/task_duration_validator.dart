/// The authoritative minimum duration for a schedulable task or schedule.
const int minTaskDurationMinutes = 30;

const String minimumTaskDurationMessage =
    'The minimum allowed duration is 30 minutes.';

class TaskDurationValidator {
  const TaskDurationValidator._();

  static String? validateTaskDuration(int? durationMinutes) {
    if (durationMinutes == null || durationMinutes < minTaskDurationMinutes) {
      return minimumTaskDurationMessage;
    }
    return null;
  }

  static int? calculateScheduleDuration(String startTime, String endTime) {
    final start = _parseTime(startTime);
    final end = _parseTime(endTime);
    if (start == null || end == null) return null;
    if (end == start) return 0;
    return end > start ? end - start : (24 * 60) - start + end;
  }

  static String? validateScheduleDuration(String startTime, String endTime) {
    final duration = calculateScheduleDuration(startTime, endTime);
    if (duration == null) {
      return 'Start and end times must use HH:mm format.';
    }
    if (duration <= 0) {
      return 'Start and end times must not be identical.';
    }
    if (duration < minTaskDurationMinutes) {
      return minimumTaskDurationMessage;
    }
    return null;
  }

  static int? _parseTime(String value) {
    final parts = value.trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }
    return hour * 60 + minute;
  }
}
