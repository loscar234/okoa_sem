import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../entities/enforcement_policy_result.dart';
import '../entities/enforcement_status.dart';

/// Pure Dart policy engine that evaluates the current enforcement state
/// and resolves mathematical overlap between simultaneous task restriction rules.
class EnforcementPolicyEngine {
  const EnforcementPolicyEngine._();

  /// Evaluates active schedule occurrences and their associated tasks to determine
  /// the real-time [EnforcementPolicyResult].
  ///
  /// Mathematical Overlap Rules:
  /// 1. If [activeOccurrences] is empty (or contains only cancelled sessions),
  ///    returns [EnforcementStatus.idle] with empty sets.
  /// 2. Only tasks with [TaskType.application] that are not archived are evaluated.
  /// 3. If no active application-restricted tasks exist, returns [EnforcementStatus.idle].
  /// 4. Combined Restricted Apps ($R$) is the mathematical union of all restricted apps:
  ///    $$R = \bigcup_{i} R_i$$
  /// 5. Combined Permitted Apps ($P$) is the union of permitted apps minus any app in $R$:
  ///    $$P = \left(\bigcup_{i} P_i\right) \setminus R$$
  ///    (A permitted app is only allowed if it is NOT restricted by another simultaneous task).
  static EnforcementPolicyResult evaluate({
    required List<ScheduleOccurrenceEntity> activeOccurrences,
    required List<TaskEntity> relatedTasks,
  }) {
    final validOccurrences = activeOccurrences
        .where((o) => o.status.toLowerCase() != 'cancelled')
        .toList();

    if (validOccurrences.isEmpty) {
      return const EnforcementPolicyResult.idle();
    }

    final applicationTasks = relatedTasks
        .where((t) => t.taskType == TaskType.application && !t.isArchived)
        .toList();

    if (applicationTasks.isEmpty) {
      return const EnforcementPolicyResult.idle();
    }

    final Set<String> restricted = {};
    final Set<String> permittedRaw = {};

    for (final task in applicationTasks) {
      for (final app in task.restrictedApps) {
        final trimmed = app.trim();
        if (trimmed.isNotEmpty) {
          restricted.add(trimmed);
        }
      }

      for (final app in task.permittedApps) {
        final trimmed = app.trim();
        if (trimmed.isNotEmpty) {
          permittedRaw.add(trimmed);
        }
      }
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
