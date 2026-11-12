import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/domain/entities/schedule_template_entity.dart';
import '../../../tasks/domain/entities/task_entity.dart';

/// Pure domain evaluator for the 7:00 AM unplanned-day lockdown rule.
///
/// Mirrors the native Android evaluator in `EnforcementPolicyValidator.kt` so
/// Flutter routing and background native enforcement agree completely offline.
class DailyPlanEligibility {
  const DailyPlanEligibility._();

  static const int lockdownStartHour = 7;

  static const Set<String> _voidStatuses = {
    'CANCELLED',
    'CANCELED',
    'ARCHIVED',
  };

  /// Formats a local calendar [DateTime] into `'YYYY-MM-DD'`.
  static String formatDateKey(DateTime localDate) {
    final y = localDate.year.toString().padLeft(4, '0');
    final m = localDate.month.toString().padLeft(2, '0');
    final d = localDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Returns `true` when [status] indicates the item was cancelled or archived
  /// rather than a legitimate planned commitment (completed/overridden tasks
  /// still count as having planned the day).
  static bool isCancellationOrArchiveStatus(String? status) {
    if (status == null) return false;
    return _voidStatuses.contains(status.trim().toUpperCase());
  }

  /// Evaluates whether the full unplanned-day lockdown should be active at [localNow].
  static bool shouldLockdownAt({
    required bool isAuthenticated,
    required DateTime localNow,
    required List<TaskEntity> tasks,
    required List<ScheduleTemplateEntity> templates,
    required List<ScheduleOccurrenceEntity> occurrencesForDate,
  }) {
    if (!isAuthenticated) {
      return false;
    }
    if (localNow.hour < lockdownStartHour) {
      return false;
    }
    return !hasValidPlanForDate(
      localNow: localNow,
      tasks: tasks,
      templates: templates,
      occurrencesForDate: occurrencesForDate,
    );
  }

  /// Returns `true` iff at least one valid, non-archived, non-cancelled task or
  /// schedule occurrence is legitimately planned for [localNow]'s local calendar day.
  static bool hasValidPlanForDate({
    required DateTime localNow,
    required List<TaskEntity> tasks,
    required List<ScheduleTemplateEntity> templates,
    required List<ScheduleOccurrenceEntity> occurrencesForDate,
  }) {
    final todayKey = formatDateKey(localNow);

    final activeTasksById = <String, TaskEntity>{};
    for (final task in tasks) {
      if (task.isArchived) continue;
      if (task.title.trim().isEmpty) continue;
      if (isCancellationOrArchiveStatus(task.status)) continue;
      activeTasksById[task.id] = task;
    }

    if (activeTasksById.isEmpty) {
      return false;
    }

    final templatesById = <String, ScheduleTemplateEntity>{};
    final taskIdsOwningTemplates = <String>{};
    for (final template in templates) {
      templatesById[template.id] = template;
      final ownerId = template.taskId.trim();
      if (ownerId.isNotEmpty) {
        taskIdsOwningTemplates.add(ownerId);
      }
    }

    // 1. Check active tasks scheduled for today's local date.
    for (final task in activeTasksById.values) {
      final explicitDateKey = _firstNonEmpty(
        task.dateKey,
        templatesById[task.templateId]?.dateKey,
      );
      if (explicitDateKey != null) {
        if (explicitDateKey == todayKey) {
          return true;
        }
        continue;
      }

      // Legacy dateless fallback ONLY for standalone tasks with no template link.
      final hasTemplateLink =
          (task.templateId != null && task.templateId!.trim().isNotEmpty) ||
          taskIdsOwningTemplates.contains(task.id);
      if (!hasTemplateLink &&
          _isSameLocalDay(task.createdAt.toLocal(), localNow)) {
        return true;
      }
    }

    // 2. Check concrete non-cancelled occurrences scheduled for today and backed
    // by a non-archived, non-cancelled task (rejecting empty folders/orphans).
    for (final occurrence in occurrencesForDate) {
      if (!_isOccurrenceOnLocalDate(occurrence, localNow)) continue;
      if (isCancellationOrArchiveStatus(occurrence.status)) continue;

      final template = templatesById[occurrence.templateId];
      if (template == null) continue;

      final ownerTaskId = template.taskId.trim();
      if (ownerTaskId.isNotEmpty) {
        if (activeTasksById.containsKey(ownerTaskId)) {
          return true;
        }
      } else {
        final tmplDateKey = template.dateKey?.trim();
        if (tmplDateKey != null &&
            tmplDateKey.isNotEmpty &&
            tmplDateKey != todayKey) {
          continue;
        }
        final hasLinkedTask = activeTasksById.values.any(
          (t) => t.templateId == template.id,
        );
        if (hasLinkedTask) {
          return true;
        }
      }
    }

    // 3. Check recurring schedule templates matching today's ISO weekday (1..7)
    // backed by an existing non-archived, non-cancelled task.
    final todayWeekday = localNow.weekday;
    for (final template in templates) {
      if (!template.recurrenceRules.contains(todayWeekday)) continue;
      final ownerTaskId = template.taskId.trim();
      if (ownerTaskId.isEmpty || !activeTasksById.containsKey(ownerTaskId)) {
        continue;
      }

      final todayOccurrences = occurrencesForDate.where(
        (o) =>
            o.templateId == template.id &&
            _isOccurrenceOnLocalDate(o, localNow),
      );
      if (todayOccurrences.isNotEmpty &&
          todayOccurrences.every(
            (o) => isCancellationOrArchiveStatus(o.status),
          )) {
        continue;
      }
      return true;
    }

    return false;
  }

  static String? _firstNonEmpty(String? primary, String? fallback) {
    final p = primary?.trim();
    if (p != null && p.isNotEmpty) return p;
    final f = fallback?.trim();
    if (f != null && f.isNotEmpty) return f;
    return null;
  }

  static bool _isSameLocalDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static bool _isOccurrenceOnLocalDate(
    ScheduleOccurrenceEntity occurrence,
    DateTime localDate,
  ) {
    final utcDate = occurrence.scheduledDate.toUtc();
    return utcDate.year == localDate.year &&
        utcDate.month == localDate.month &&
        utcDate.day == localDate.day;
  }
}
