import '../../../../core/logging/app_logger.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../entities/enforcement_policy_result.dart';
import '../entities/enforcement_status.dart';
import '../entities/override_session_entity.dart';

/// Pure Dart policy engine that evaluates schedule occurrence/task eligibility
/// and resolves mathematical overlap between simultaneous task restriction rules.
class EnforcementPolicyEngine {
  const EnforcementPolicyEngine._();

  /// Time tasks can carry selected app restrictions in the task form.
  static bool isStrictAppRestrictionTaskType(TaskType type) =>
      type == TaskType.application || type == TaskType.time;

  static const Set<String> _terminalOccurrenceStatuses = {
    'completed',
    'cancelled',
    'canceled',
    'overridden',
    'expired',
    'missed',
    'archived',
  };

  static const Set<String> _terminalTaskStatuses = {
    'COMPLETED',
    'OVERRIDDEN',
    'CANCELLED',
    'CANCELED',
    'EXPIRED',
    'MISSED',
    'ARCHIVED',
  };

  /// Returns whether an occurrence status string represents an eligible (non-terminal) state.
  static bool isOccurrenceStatusEligible(String status) {
    final normalized = status.trim().toLowerCase();
    return !_terminalOccurrenceStatuses.contains(normalized);
  }

  /// Returns whether a [TaskEntity] has an eligible (non-archived, non-terminal) status.
  static bool isTaskStatusEligible(TaskEntity task) {
    if (task.isArchived) return false;
    final normalized = task.status.trim().toUpperCase();
    return !_terminalTaskStatuses.contains(normalized);
  }

  /// Parses a `'YYYY-MM-DD'` dateKey into a local calendar [DateTime] at midnight.
  static DateTime? parseDateKey(String? dateKey) {
    if (dateKey == null || dateKey.trim().isEmpty) return null;
    final parts = dateKey.trim().split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return DateTime(year, month, day);
  }

  /// Resolves the local calendar date associated with [task] without ever floating to `DateTime.now()`.
  static DateTime? resolveTaskDate(
    TaskEntity task, {
    String? fallbackDateKey,
    bool allowCreatedAtFallback = true,
  }) {
    final explicit = parseDateKey(task.dateKey);
    if (explicit != null) return explicit;

    final fallback = parseDateKey(fallbackDateKey);
    if (fallback != null) return fallback;

    if (!allowCreatedAtFallback) return null;
    final localCreated = task.createdAt.toLocal();
    return DateTime(localCreated.year, localCreated.month, localCreated.day);
  }

  /// Resolves the full DateTime window `[start, end)` for a timed [task], handling midnight boundaries cleanly.
  static ({DateTime start, DateTime end})? resolveTaskWindow(
    TaskEntity task, {
    String? fallbackDateKey,
    bool allowCreatedAtFallback = true,
  }) {
    if (task.startTime == null || task.startTime!.trim().isEmpty) return null;
    final parts = task.startTime!.trim().split(':');
    if (parts.length != 2) return null;
    final startHour = int.tryParse(parts[0]);
    final startMinute = int.tryParse(parts[1]);
    if (startHour == null || startMinute == null) return null;
    if (startHour < 0 ||
        startHour > 23 ||
        startMinute < 0 ||
        startMinute > 59) {
      return null;
    }

    final taskDate = resolveTaskDate(
      task,
      fallbackDateKey: fallbackDateKey,
      allowCreatedAtFallback: allowCreatedAtFallback,
    );
    if (taskDate == null) return null;

    final start = DateTime(
      taskDate.year,
      taskDate.month,
      taskDate.day,
      startHour,
      startMinute,
    );
    final duration = (task.durationMinutes != null && task.durationMinutes! > 0)
        ? task.durationMinutes!
        : 30;
    final end = start.add(Duration(minutes: duration));
    return (start: start, end: end);
  }

  static bool _isCalendarDateMatch(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Deterministically evaluates whether [occurrence] is currently actively enforceable at [now].
  ///
  /// Verifies ALL of:
  /// 1. Occurrence status is eligible (not completed, cancelled, overridden, expired, missed).
  /// 2. Linked [relatedTask] (if provided) is eligible (not archived, completed, overridden, etc.).
  /// 3. Concrete start/end window exists and aligns with [occurrence.scheduledDate].
  /// 4. [now] falls within `[startDateTime, endDateTime)` using full DateTime (year, month, day, hour, minute).
  static bool isOccurrenceCurrentlyEnforceable(
    ScheduleOccurrenceEntity occurrence,
    DateTime now, {
    TaskEntity? relatedTask,
    bool logDecision = true,
  }) {
    bool logAndReturn(
      bool eligible,
      String reason, {
      DateTime? start,
      DateTime? end,
    }) {
      if (logDecision) {
        AppLogger.instance.debug(
          'Enforcement evaluation: occurrenceId=${occurrence.id}, '
          'occurrenceDate=${occurrence.scheduledDate.toIso8601String()}, '
          'now=${now.toIso8601String()}, '
          'startDateTime=${start?.toIso8601String() ?? occurrence.actualStartTime?.toIso8601String()}, '
          'endDateTime=${end?.toIso8601String() ?? occurrence.actualEndTime?.toIso8601String()}, '
          'status=${occurrence.status}, '
          'taskStatus=${relatedTask?.status ?? "N/A"}, '
          'eligible=$eligible, '
          'reason=$reason',
        );
      }
      return eligible;
    }

    if (!isOccurrenceStatusEligible(occurrence.status)) {
      return logAndReturn(
        false,
        'Occurrence has terminal/non-enforceable status: ${occurrence.status}',
      );
    }

    if (relatedTask != null && !isTaskStatusEligible(relatedTask)) {
      return logAndReturn(
        false,
        'Linked task ${relatedTask.id} is archived or terminal (archived=${relatedTask.isArchived}, status=${relatedTask.status})',
      );
    }

    final actualStart = occurrence.actualStartTime;
    final actualEnd = occurrence.actualEndTime;
    if (actualStart == null || actualEnd == null) {
      return logAndReturn(
        false,
        'Occurrence missing concrete startDateTime or endDateTime',
      );
    }

    final startUtc = actualStart.toUtc();
    final endUtc = actualEnd.toUtc();
    final nowUtc = now.toUtc();

    if (!endUtc.isAfter(startUtc)) {
      return logAndReturn(
        false,
        'Invalid occurrence window (end <= start)',
        start: startUtc,
        end: endUtc,
      );
    }

    // Verify start aligns with occurrence.scheduledDate (supporting both local-day & UTC-midnight conventions)
    final startLocal = startUtc.toLocal();
    final schedLocal = occurrence.scheduledDate.toLocal();
    final schedUtc = occurrence.scheduledDate.toUtc();
    final matchesLocalDay = _isCalendarDateMatch(startLocal, schedLocal);
    final isUtcMidnightDate =
        schedUtc.hour == 0 && schedUtc.minute == 0 && schedUtc.second == 0;
    final matchesUtcDate = isUtcMidnightDate
        ? (_isCalendarDateMatch(startLocal, schedUtc) ||
              _isCalendarDateMatch(startUtc, schedUtc))
        : _isCalendarDateMatch(startUtc, schedUtc);
    if (!matchesLocalDay && !matchesUtcDate) {
      return logAndReturn(
        false,
        'Occurrence start date (${startLocal.toIso8601String()}) does not match scheduledDate (${schedLocal.toIso8601String()} / ${schedUtc.toIso8601String()})',
        start: startUtc,
        end: endUtc,
      );
    }

    // Full DateTime boundary: start <= now < end
    final withinWindow = !nowUtc.isBefore(startUtc) && nowUtc.isBefore(endUtc);
    if (!withinWindow) {
      return logAndReturn(
        false,
        'Current time $nowUtc outside occurrence window [$startUtc, $endUtc)',
        start: startUtc,
        end: endUtc,
      );
    }

    return logAndReturn(
      true,
      'Occurrence is valid, eligible, and within active DateTime window',
      start: startUtc,
      end: endUtc,
    );
  }

  /// Deterministically evaluates whether a [TaskEntity] is actively enforceable at [now].
  static bool isTaskCurrentlyEnforceable(
    TaskEntity task,
    DateTime now, {
    String? fallbackDateKey,
    bool allowCreatedAtFallback = true,
    bool logDecision = true,
  }) {
    bool logAndReturn(
      bool eligible,
      String reason, {
      DateTime? start,
      DateTime? end,
    }) {
      if (logDecision) {
        AppLogger.instance.debug(
          'Task enforcement evaluation: taskId=${task.id}, '
          'dateKey=${task.dateKey ?? fallbackDateKey}, '
          'now=${now.toIso8601String()}, '
          'startDateTime=${start?.toIso8601String()}, '
          'endDateTime=${end?.toIso8601String()}, '
          'status=${task.status}, '
          'archived=${task.isArchived}, '
          'eligible=$eligible, '
          'reason=$reason',
        );
      }
      return eligible;
    }

    if (!isTaskStatusEligible(task)) {
      return logAndReturn(
        false,
        'Task is archived or terminal (archived=${task.isArchived}, status=${task.status})',
      );
    }

    final window = resolveTaskWindow(
      task,
      fallbackDateKey: fallbackDateKey,
      allowCreatedAtFallback: allowCreatedAtFallback,
    );
    if (window == null) {
      return logAndReturn(false, 'Task has no valid date/time window');
    }

    final localNow = now.isUtc ? now.toLocal() : now;
    final withinWindow =
        !localNow.isBefore(window.start) && localNow.isBefore(window.end);

    if (!withinWindow) {
      return logAndReturn(
        false,
        'Current time $localNow outside task window [${window.start}, ${window.end})',
        start: window.start,
        end: window.end,
      );
    }

    return logAndReturn(
      true,
      'Task is valid, eligible, and within active DateTime window',
      start: window.start,
      end: window.end,
    );
  }

  /// Final safety gate before displaying the full-screen App Restriction Wall (`/restricted`).
  /// Prevents stale async callbacks or historical/completed/overridden tasks from triggering a block.
  static bool canTriggerRestrictionWall({
    required EnforcementPolicyResult policyResult,
    required TaskEntity? activeTask,
    required ScheduleOccurrenceEntity? activeOccurrence,
    required OverrideSessionEntity? activeOverride,
    required DateTime now,
    String? blockedPackage,
  }) {
    if (activeOverride != null && now.isBefore(activeOverride.expiresAt)) {
      AppLogger.instance.info(
        'Restriction wall suppressed: active override ${activeOverride.id} expires at ${activeOverride.expiresAt}',
      );
      return false;
    }

    if (policyResult.status != EnforcementStatus.active ||
        policyResult.restrictedApps.isEmpty) {
      AppLogger.instance.info(
        'Restriction wall suppressed: policy not active (status=${policyResult.status}, restrictedCount=${policyResult.restrictedApps.length})',
      );
      return false;
    }

    if (activeOccurrence == null ||
        !isOccurrenceCurrentlyEnforceable(
          activeOccurrence,
          now,
          relatedTask: activeTask,
        )) {
      AppLogger.instance.info(
        'Restriction wall suppressed: no active enforceable occurrence at $now',
      );
      return false;
    }

    if (activeTask != null) {
      if (!isTaskStatusEligible(activeTask)) {
        AppLogger.instance.info(
          'Restriction wall suppressed: task ${activeTask.id} status=${activeTask.status}, archived=${activeTask.isArchived}',
        );
        return false;
      }
      if (activeTask.startTime != null &&
          activeTask.dateKey != null &&
          !isTaskCurrentlyEnforceable(activeTask, now)) {
        AppLogger.instance.info(
          'Restriction wall suppressed: task ${activeTask.id} window mismatch at $now',
        );
        return false;
      }
    }

    if (blockedPackage != null &&
        blockedPackage.trim().isNotEmpty &&
        blockedPackage != 'Application') {
      if (!policyResult.isPackageRestricted(blockedPackage)) {
        AppLogger.instance.info(
          'Restriction wall suppressed: package $blockedPackage is not in active restrictedApps',
        );
        return false;
      }
    }

    return true;
  }

  /// Evaluates active schedule occurrences and their associated tasks to determine
  /// the real-time [EnforcementPolicyResult].
  ///
  /// Mathematical Overlap & Movement Precedence Rules:
  /// 1. If [activeOccurrences] is empty (or contains only completed/cancelled/overridden/expired/out-of-window sessions),
  ///    returns [EnforcementStatus.idle] with empty sets.
  /// 2. [TaskType.application] and [TaskType.time] tasks with selected app restrictions contribute to $R_{\text{strict}}$.
  /// 3. Incomplete [TaskType.movement] tasks with restricted apps contribute to $R_{\text{move}}$ (occurrences listed
  ///    in [completedMovementOccurrenceIds] or tasks in [completedMovementTaskIds] are excluded).
  /// 4. [TaskType.time] tasks without selected app restrictions do not restrict applications.
  /// 5. Combined Effective Restricted Apps:
  ///    $$R_{\text{effective}} = R_{\text{strict}} \cup \left(\text{isMovementUnlockActive} ? \emptyset : R_{\text{move}}\right)$$
  /// 6. Combined Permitted Apps ($P$) is the union of permitted apps minus any app in $R_{\text{effective}}$:
  ///    $$P = \left(\bigcup_{i} P_i\right) \setminus R_{\text{effective}}$$
  ///    (Strict restrictions ALWAYS win over movement unlock or permitted lists).
  static EnforcementPolicyResult evaluate({
    required List<ScheduleOccurrenceEntity> activeOccurrences,
    required List<TaskEntity> relatedTasks,
    DateTime? now,
    bool isMovementUnlockActive = false,
    Set<String> completedMovementOccurrenceIds = const {},
    Set<String> completedMovementTaskIds = const {},
  }) {
    final validOccurrences = activeOccurrences.where((o) {
      if (!isOccurrenceStatusEligible(o.status)) return false;
      if (now != null) {
        return isOccurrenceCurrentlyEnforceable(o, now, logDecision: false);
      }
      return true;
    }).toList();

    if (validOccurrences.isEmpty) {
      return const EnforcementPolicyResult.idle();
    }

    final strictTasks = relatedTasks
        .where(
          (t) =>
              isStrictAppRestrictionTaskType(t.taskType) &&
              t.hasAppRestrictions &&
              isTaskStatusEligible(t),
        )
        .toList();

    final incompleteMovementOccurrences = validOccurrences
        .where((o) => !completedMovementOccurrenceIds.contains(o.id))
        .toList();

    final movementRestrictedTasks = relatedTasks.where((t) {
      if (t.taskType != TaskType.movement || !t.hasAppRestrictions) {
        return false;
      }
      if (!isTaskStatusEligible(t)) return false;
      if (completedMovementTaskIds.contains(t.id)) return false;
      if (incompleteMovementOccurrences.isEmpty) return false;

      final tplId = t.templateId?.trim();
      if (tplId != null && tplId.isNotEmpty) {
        return incompleteMovementOccurrences.any((o) => o.templateId == tplId);
      }
      return true;
    }).toList();

    if (strictTasks.isEmpty && movementRestrictedTasks.isEmpty) {
      return const EnforcementPolicyResult.idle();
    }

    final Set<String> strictRestricted = {};
    final Set<String> movementRestricted = {};
    final Set<String> permittedRaw = {};

    for (final task in strictTasks) {
      for (final app in task.restrictedApps) {
        final trimmed = app.trim();
        if (trimmed.isNotEmpty) {
          strictRestricted.add(trimmed);
        }
      }
      for (final app in task.permittedApps) {
        final trimmed = app.trim();
        if (trimmed.isNotEmpty) {
          permittedRaw.add(trimmed);
        }
      }
    }

    for (final task in movementRestrictedTasks) {
      for (final app in task.restrictedApps) {
        final trimmed = app.trim();
        if (trimmed.isNotEmpty) {
          movementRestricted.add(trimmed);
        }
      }
      for (final app in task.permittedApps) {
        final trimmed = app.trim();
        if (trimmed.isNotEmpty) {
          permittedRaw.add(trimmed);
        }
      }
    }

    final Set<String> restricted = {
      ...strictRestricted,
      if (!isMovementUnlockActive) ...movementRestricted,
    };

    if (restricted.isEmpty) {
      return const EnforcementPolicyResult.idle();
    }

    // Permitted apps minus any app that exists in the combined restrictedApps set
    final Set<String> permitted = permittedRaw.difference(restricted);

    return EnforcementPolicyResult(
      status: EnforcementStatus.active,
      restrictedApps: restricted,
      permittedApps: permitted,
    );
  }
}
