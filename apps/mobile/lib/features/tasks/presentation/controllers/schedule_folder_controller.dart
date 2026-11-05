import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../schedules/domain/entities/schedule_template_entity.dart';
import '../../domain/entities/task_entity.dart';
import 'task_list_controller.dart';

/// Domain presentation model representing a Parent Schedule Folder containing child tasks.
class ScheduleFolderEntity {
  final ScheduleTemplateEntity template;
  final List<TaskEntity> tasks;
  final bool isToday;

  const ScheduleFolderEntity({
    required this.template,
    required this.tasks,
    required this.isToday,
  });

  String get id => template.id;

  String get displayName => template.name.isNotEmpty
      ? template.name
      : (template.dateKey ?? 'Schedule Folder');

  int get taskCount => tasks.length;

  bool get hasActiveTask => tasks.any((t) => t.isRunning);

  int get activeTaskCount => tasks.where((t) => t.isRunning).length;

  int get completedTaskCount => tasks.where((t) => t.isCompleted).length;

  int get upcomingTaskCount => tasks.where((t) => t.isUpcoming).length;
}

/// Riverpod provider returning all Schedule Folders with their child Tasks strictly joined.
final scheduleFoldersWithTasksProvider =
    FutureProvider.autoDispose<List<ScheduleFolderEntity>>((ref) async {
      final scheduleRepo = ref.watch(scheduleRepositoryProvider);
      // Watch task list controller so any task mutations trigger recalculation
      final tasksAsync = ref.watch(taskListControllerProvider);
      final tasks = tasksAsync.value ?? const [];

      final templates = await scheduleRepo.getAllTemplates();
      final now = DateTime.now();
      final y = now.year.toString().padLeft(4, '0');
      final m = now.month.toString().padLeft(2, '0');
      final d = now.day.toString().padLeft(2, '0');
      final todayKey = '$y-$m-$d';

      final activeTasks = tasks.where((t) => !t.isArchived).toList();

      // Group child tasks by templateId
      final tasksByTemplateId = <String, List<TaskEntity>>{};
      final templateIds = {for (final t in templates) t.id};

      for (final task in activeTasks) {
        if (task.templateId != null && templateIds.contains(task.templateId)) {
          tasksByTemplateId.putIfAbsent(task.templateId!, () => []).add(task);
        } else {
          // Check if any template points to task.id (legacy 1:1 templates)
          final matchingTemplate = templates
              .where((t) => t.taskId == task.id)
              .firstOrNull;
          if (matchingTemplate != null) {
            tasksByTemplateId
                .putIfAbsent(matchingTemplate.id, () => [])
                .add(task);
          }
        }
      }

      final folders = templates.map((template) {
        final folderTasks = tasksByTemplateId[template.id] ?? [];
        return ScheduleFolderEntity(
          template: template,
          tasks: folderTasks,
          isToday: template.dateKey == todayKey,
        );
      }).toList();

      // Sort folders: today first, then descending by date
      folders.sort((a, b) {
        if (a.isToday) return -1;
        if (b.isToday) return 1;
        final aKey = a.template.dateKey ?? '';
        final bKey = b.template.dateKey ?? '';
        return bKey.compareTo(aKey);
      });

      return folders;
    });

/// Riverpod provider returning active tasks not assigned to any schedule folder.
final unassignedTasksProvider = Provider.autoDispose<List<TaskEntity>>((ref) {
  final tasksAsync = ref.watch(taskListControllerProvider);
  final foldersAsync = ref.watch(scheduleFoldersWithTasksProvider);

  final tasks = tasksAsync.value ?? [];
  final folders = foldersAsync.value ?? [];

  final assignedTaskIds = <String>{};
  for (final folder in folders) {
    for (final task in folder.tasks) {
      assignedTaskIds.add(task.id);
    }
  }

  return tasks
      .where((t) => !t.isArchived && !assignedTaskIds.contains(t.id))
      .toList();
});
