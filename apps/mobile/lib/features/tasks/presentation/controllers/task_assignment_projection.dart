import '../../../schedules/domain/entities/schedule_template_entity.dart';
import '../../domain/entities/task_entity.dart';

/// Immutable result of resolving active tasks to their effective schedule
/// folders.
class TaskAssignmentProjection {
  final List<ScheduleTemplateEntity> unifiedTemplates;
  final Map<String, List<TaskEntity>> tasksByTemplateId;
  final Set<String> assignedTaskIds;

  const TaskAssignmentProjection({
    required this.unifiedTemplates,
    required this.tasksByTemplateId,
    required this.assignedTaskIds,
  });

  /// Resolves task assignment using the existing precedence rules:
  ///
  /// 1. A task's known [TaskEntity.templateId].
  /// 2. A task's [TaskEntity.dateKey] and the deduplicated date folder.
  /// 3. A legacy [ScheduleTemplateEntity.taskId] link.
  ///
  /// Archived tasks are excluded before matching because folder projections
  /// represent active folders only. Tasks with no matching metadata remain
  /// unassigned. The returned collections are immutable so consumers cannot
  /// accidentally mutate the shared projection.
  static TaskAssignmentProjection build({
    required List<ScheduleTemplateEntity> allTemplates,
    required Iterable<TaskEntity> allTasks,
  }) {
    final activeTasks = allTasks.where((task) => !task.isArchived).toList();

    // Deduplicate templates by dateKey exactly as the existing folder
    // provider did, preserving its preference rules for duplicate dates.
    final templatesByDateKey = <String, ScheduleTemplateEntity>{};
    final standaloneTemplates = <ScheduleTemplateEntity>[];
    for (final template in allTemplates) {
      final dateKey = template.dateKey;
      if (dateKey != null && dateKey.isNotEmpty) {
        final existing = templatesByDateKey[dateKey];
        if (existing == null) {
          templatesByDateKey[dateKey] = template;
        } else if ((existing.taskId.isNotEmpty && template.taskId.isEmpty) ||
            (template.name.startsWith('Schedule #') &&
                !existing.name.startsWith('Schedule #'))) {
          templatesByDateKey[dateKey] = template;
        }
      } else {
        standaloneTemplates.add(template);
      }
    }

    final unifiedTemplates = [
      ...templatesByDateKey.values,
      ...standaloneTemplates,
    ];

    final templateIdToUnified = <String, ScheduleTemplateEntity>{};
    for (final template in allTemplates) {
      final dateKey = template.dateKey;
      if (dateKey != null && templatesByDateKey.containsKey(dateKey)) {
        templateIdToUnified[template.id] = templatesByDateKey[dateKey]!;
      } else {
        templateIdToUnified[template.id] = template;
      }
    }

    // Preserve the old first-match behavior for duplicate legacy links while
    // avoiding a full template scan for every task without newer metadata.
    final legacyTaskIdToTemplate = <String, ScheduleTemplateEntity>{};
    for (final template in allTemplates) {
      legacyTaskIdToTemplate.putIfAbsent(template.taskId, () => template);
    }

    final tasksByTemplateId = <String, List<TaskEntity>>{};
    final assignedTaskIds = <String>{};
    for (final task in activeTasks) {
      ScheduleTemplateEntity? matchedTemplate;

      // Explicit template assignment has priority over all fallback metadata.
      final templateId = task.templateId;
      if (templateId != null && templateIdToUnified.containsKey(templateId)) {
        matchedTemplate = templateIdToUnified[templateId];
      } else {
        final dateKey = task.dateKey;
        if (dateKey != null && templatesByDateKey.containsKey(dateKey)) {
          matchedTemplate = templatesByDateKey[dateKey];
        } else {
          // Legacy data may link a template directly to the task ID.
          matchedTemplate = legacyTaskIdToTemplate[task.id];
          if (matchedTemplate != null &&
              templateIdToUnified.containsKey(matchedTemplate.id)) {
            matchedTemplate = templateIdToUnified[matchedTemplate.id];
          }
        }
      }

      if (matchedTemplate == null) continue;

      final enrichedTask = task.dateKey != null
          ? task
          : task.copyWith(dateKey: matchedTemplate.dateKey);
      tasksByTemplateId
          .putIfAbsent(matchedTemplate.id, () => [])
          .add(enrichedTask);
      assignedTaskIds.add(task.id);
    }

    final immutableTasksByTemplateId = <String, List<TaskEntity>>{};
    for (final entry in tasksByTemplateId.entries) {
      immutableTasksByTemplateId[entry.key] = List.unmodifiable(entry.value);
    }

    return TaskAssignmentProjection(
      unifiedTemplates: List.unmodifiable(unifiedTemplates),
      tasksByTemplateId: Map.unmodifiable(immutableTasksByTemplateId),
      assignedTaskIds: Set.unmodifiable(assignedTaskIds),
    );
  }
}
