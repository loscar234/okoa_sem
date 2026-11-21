import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../schedules/domain/entities/schedule_template_entity.dart';
import '../../domain/entities/task_entity.dart';
import 'task_assignment_projection.dart';
import 'task_list_controller.dart';

/// Dynamic lifecycle state for a Schedule folder container.
enum ScheduleLifecycleState {
  upcoming,
  running,
  completed;

  String get displayName => name.toUpperCase();
}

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

  bool get hasActiveTask => isRunning;

  int get activeTaskCount => tasks.where((t) => t.isRunning).length;

  int get completedTaskCount => tasks.where((t) => t.isCompleted).length;

  int get upcomingTaskCount => tasks.where((t) => t.isUpcoming).length;

  /// Dynamic timestamp-based evaluation of schedule state:
  /// - [ScheduleLifecycleState.upcoming]: currentTime is before startTime (or future date).
  /// - [ScheduleLifecycleState.running]: currentTime is between startTime and endTime (or active task running).
  /// - [ScheduleLifecycleState.completed]: currentTime is after endTime (or past date / all tasks finished).
  ScheduleLifecycleState get lifecycleState {
    // 1. If any child task is actively running, schedule is actively running
    if (tasks.any((t) => t.isRunning)) {
      return ScheduleLifecycleState.running;
    }

    final dateKey = template.dateKey;
    final now = DateTime.now();

    if (dateKey != null && dateKey.trim().isNotEmpty) {
      final parts = dateKey.trim().split('-');
      if (parts.length == 3) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final day = int.tryParse(parts[2]);
        if (year != null && month != null && day != null) {
          final today = DateTime(now.year, now.month, now.day);
          final folderDate = DateTime(year, month, day);

          // Future calendar date -> upcoming
          if (folderDate.isAfter(today)) {
            return ScheduleLifecycleState.upcoming;
          }
          // Past calendar date -> completed
          if (folderDate.isBefore(today)) {
            return ScheduleLifecycleState.completed;
          }

          // Schedule is for Today: evaluate start and end time window
          final startParts = template.startTime.split(':');
          final endParts = template.endTime.split(':');
          final startHour = startParts.length == 2
              ? int.tryParse(startParts[0]) ?? 7
              : 7;
          final startMin = startParts.length == 2
              ? int.tryParse(startParts[1]) ?? 0
              : 0;
          final endHour = endParts.length == 2
              ? int.tryParse(endParts[0]) ?? 22
              : 22;
          final endMin = endParts.length == 2
              ? int.tryParse(endParts[1]) ?? 0
              : 0;

          final scheduleStart = DateTime(year, month, day, startHour, startMin);
          final scheduleEnd = DateTime(year, month, day, endHour, endMin);

          if (now.isBefore(scheduleStart)) {
            return ScheduleLifecycleState.upcoming;
          } else if (now.isAfter(scheduleEnd)) {
            return ScheduleLifecycleState.completed;
          } else {
            // Currently within the scheduled hours
            if (tasks.isNotEmpty && tasks.every((t) => t.isCompleted)) {
              return ScheduleLifecycleState.completed;
            }
            if (tasks.isNotEmpty && tasks.every((t) => t.isUpcoming)) {
              return ScheduleLifecycleState.upcoming;
            }
            return ScheduleLifecycleState.running;
          }
        }
      }
    }

    // Fallback if dateKey is absent
    if (tasks.isNotEmpty) {
      if (tasks.every((t) => t.isCompleted)) {
        return ScheduleLifecycleState.completed;
      }
      if (tasks.any((t) => t.isRunning)) {
        return ScheduleLifecycleState.running;
      }
      return ScheduleLifecycleState.upcoming;
    }

    return ScheduleLifecycleState.upcoming;
  }

  bool get isRunning => lifecycleState == ScheduleLifecycleState.running;

  bool get isCompleted => lifecycleState == ScheduleLifecycleState.completed;

  bool get isUpcoming => lifecycleState == ScheduleLifecycleState.upcoming;
}

/// Shared template data used by the folder and assignment projections.
///
/// This provider remains active while a consumer is using the assignment
/// projection, so task-list changes do not refetch unchanged templates. Callers
/// can explicitly invalidate it when template data must be refreshed.
final scheduleTemplatesProvider =
    FutureProvider.autoDispose<List<ScheduleTemplateEntity>>((ref) async {
      final scheduleRepo = ref.watch(scheduleRepositoryProvider);
      return scheduleRepo.getAllTemplates();
    });

/// Shared assignment projection used by both folder and unassigned-task views.
final taskAssignmentProjectionProvider =
    FutureProvider.autoDispose<TaskAssignmentProjection>((ref) async {
      final tasksAsync = ref.watch(taskListControllerProvider);
      final tasks = tasksAsync.value ?? const [];
      final allTemplates = await ref.watch(scheduleTemplatesProvider.future);
      return TaskAssignmentProjection.build(
        allTemplates: allTemplates,
        allTasks: tasks,
      );
    });

/// Riverpod provider returning all Schedule Folders with their child Tasks strictly joined.
final scheduleFoldersWithTasksProvider =
    FutureProvider.autoDispose<List<ScheduleFolderEntity>>((ref) async {
      final projection = await ref.watch(
        taskAssignmentProjectionProvider.future,
      );
      final now = DateTime.now();
      final y = now.year.toString().padLeft(4, '0');
      final m = now.month.toString().padLeft(2, '0');
      final d = now.day.toString().padLeft(2, '0');
      final todayKey = '$y-$m-$d';

      final folders = projection.unifiedTemplates.map((template) {
        final folderTasks =
            projection.tasksByTemplateId[template.id] ?? const [];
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
  final projectionAsync = ref.watch(taskAssignmentProjectionProvider);

  final tasks = tasksAsync.value ?? [];
  final assignedTaskIds =
      projectionAsync.value?.assignedTaskIds ?? const <String>{};

  return tasks
      .where((t) => !t.isArchived && !assignedTaskIds.contains(t.id))
      .toList();
});
