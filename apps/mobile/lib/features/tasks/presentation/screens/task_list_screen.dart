import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../../schedules/domain/entities/schedule_template_entity.dart';
import '../../domain/entities/task_entity.dart';
import '../controllers/task_list_controller.dart';

/// Provider fetching all schedule template folders.
final scheduleFoldersProvider =
    FutureProvider.autoDispose<List<ScheduleTemplateEntity>>((ref) async {
      final scheduleRepo = ref.watch(scheduleRepositoryProvider);
      return scheduleRepo.getAllTemplates();
    });

/// Screen displaying tasks organized in a Folder (Schedule) -> File (Task) hierarchy.
class TaskListScreen extends ConsumerWidget {
  const TaskListScreen({super.key});

  IconData _iconForTaskType(TaskType type) {
    return switch (type) {
      TaskType.time => Icons.timer_outlined,
      TaskType.application => Icons.apps_outlined,
      TaskType.movement => Icons.directions_walk_outlined,
    };
  }

  String _formatTodayDateKey() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final taskListAsync = ref.watch(taskListControllerProvider);
    final foldersAsync = ref.watch(scheduleFoldersProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Tasks & Schedules',
          style: TextStyle(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: colorScheme.surface,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('open_one_time_schedule_button'),
            icon: Icon(
              Icons.calendar_month_outlined,
              color: colorScheme.onSurface,
            ),
            tooltip: 'Schedule Session',
            onPressed: () => context.push('/schedules/new/one-time'),
          ),
          IconButton(
            key: const Key('open_recurring_schedule_button'),
            icon: Icon(Icons.repeat_outlined, color: colorScheme.onSurface),
            tooltip: 'Schedule Recurring',
            onPressed: () => context.push('/schedules/new/recurring'),
          ),
          IconButton(
            key: const Key('open_agenda_button'),
            icon: Icon(
              Icons.view_agenda_outlined,
              color: colorScheme.onSurface,
            ),
            tooltip: 'View Agenda',
            onPressed: () => context.push('/agenda'),
          ),
          IconButton(
            key: const Key('refresh_tasks_button'),
            icon: Icon(Icons.refresh, color: colorScheme.onSurface),
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(scheduleFoldersProvider);
              ref.read(taskListControllerProvider.notifier).loadTasks();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('create_task_fab'),
        onPressed: () => context.push('/tasks/new'),
        tooltip: 'Create Task',
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        child: const Icon(Icons.add),
      ),
      body: taskListAsync.when(
        loading: () => const AppLoadingState(message: 'Loading tasks...'),
        error: (error, _) => AppErrorState(
          errorMessage: error.toString(),
          onRetry: () {
            ref.invalidate(scheduleFoldersProvider);
            ref.read(taskListControllerProvider.notifier).loadTasks();
          },
        ),
        data: (allTasks) {
          final activeTasks = allTasks.where((t) => !t.isArchived).toList();

          return foldersAsync.when(
            loading: () => const AppLoadingState(message: 'Loading folders...'),
            error: (err, _) => AppErrorState(
              errorMessage: err.toString(),
              onRetry: () => ref.invalidate(scheduleFoldersProvider),
            ),
            data: (folders) {
              final todayDateKey = _formatTodayDateKey();

              // Map tasks to their parent schedule template folder
              final folderMap = {for (final f in folders) f.id: f};
              final tasksByFolder = <String, List<TaskEntity>>{};
              final unassignedTasks = <TaskEntity>[];

              for (final task in activeTasks) {
                if (task.templateId != null &&
                    folderMap.containsKey(task.templateId)) {
                  tasksByFolder
                      .putIfAbsent(task.templateId!, () => [])
                      .add(task);
                } else {
                  unassignedTasks.add(task);
                }
              }

              final hasNoContent = folders.isEmpty && unassignedTasks.isEmpty;

              if (hasNoContent) {
                return AppEmptyState(
                  title: 'No Active Tasks',
                  message: 'Create a study task or schedule to begin active focus sessions.',
                  actionLabel: 'Create Task',
                  onAction: () => context.push('/tasks/new'),
                );
              }

              return ListView(
                padding: AppSpacing.paddingLg,
                children: [
                  // Section description
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Text(
                      'DAILY SCHEDULE FOLDERS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),

                  // Render each ScheduleTemplate as a Folder
                  for (final folder in folders) ...[
                    _buildFolderCard(
                      context: context,
                      ref: ref,
                      folder: folder,
                      tasks: tasksByFolder[folder.id] ?? [],
                      isToday: folder.dateKey == todayDateKey,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  // Unassigned / Legacy Tasks
                  if (unassignedTasks.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        'UNASSIGNED TASKS',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final task in unassignedTasks)
                            _buildTaskFileItem(
                              context: context,
                              ref: ref,
                              task: task,
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFolderCard({
    required BuildContext context,
    required WidgetRef ref,
    required ScheduleTemplateEntity folder,
    required List<TaskEntity> tasks,
    required bool isToday,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final folderDisplayName = folder.name.isNotEmpty
        ? folder.name
        : (folder.dateKey ?? 'Schedule Folder');

    return Card(
      color: isToday
          ? colorScheme.surfaceContainerHighest
          : colorScheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isToday
              ? colorScheme.primary.withValues(alpha: 0.5)
              : colorScheme.outlineVariant,
          width: isToday ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        // Remove expansion tile default dividers
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: Key('folder_tile_${folder.id}'),
          initiallyExpanded: isToday || tasks.isNotEmpty,
          leading: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: isToday
                  ? colorScheme.primaryContainer
                  : colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.folder_outlined,
              size: 24,
              color: isToday
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.primary,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  folderDisplayName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              if (isToday)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'TODAY',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimary,
                    ),
                  ),
                ),
            ],
          ),
          subtitle: Text(
            '${tasks.length} file${tasks.length == 1 ? '' : 's'} • ${folder.startTime} - ${folder.endTime}',
            style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant),
          ),
          children: [
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'No task files inside this folder yet.',
                  style: TextStyle(
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final task in tasks)
                _buildTaskFileItem(context: context, ref: ref, task: task),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskFileItem({
    required BuildContext context,
    required WidgetRef ref,
    required TaskEntity task,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLocked = task.isLockedForEditing;

    void handleLockedTap() {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.lock, color: colorScheme.error),
              const SizedBox(width: 8),
              const Text('Task Locked'),
            ],
          ),
          content: const Text(
            'To maintain your schedule accountability, tasks cannot be edited or deleted within 30 minutes of their start time.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Understood'),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant, width: 0.5),
        ),
      ),
      child: ListTile(
        key: Key('task_card_${task.id}'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        onTap: isLocked
            ? handleLockedTap
            : () => context.push('/tasks/edit/${task.id}'),
        leading: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            _iconForTaskType(task.taskType),
            size: 20,
            color: colorScheme.primary,
          ),
        ),
        title: Text(
          task.title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (task.description.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                task.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                StatusIndicator(
                  label: task.taskType.name.toUpperCase(),
                  status: StatusType.active,
                ),
                if (task.durationMinutes != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${task.durationMinutes} min',
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (task.targetSteps != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${task.targetSteps} steps',
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(
                isLocked ? Icons.lock_outline : Icons.edit_outlined,
                color: isLocked ? colorScheme.outline : colorScheme.primary,
                size: 20,
              ),
              tooltip: isLocked ? 'Locked (Starts Soon)' : 'Edit Task',
              onPressed: isLocked
                  ? handleLockedTap
                  : () => context.push('/tasks/edit/${task.id}'),
            ),
            IconButton(
              icon: Icon(
                isLocked ? Icons.lock_outline : Icons.delete_outline,
                color: isLocked ? colorScheme.outline : colorScheme.error,
                size: 20,
              ),
              tooltip: isLocked ? 'Locked (Starts Soon)' : 'Delete Task',
              onPressed: isLocked
                  ? handleLockedTap
                  : () async {
                      final confirmed = await showConfirmationDialog(
                        context: context,
                        title: 'Delete Task',
                        content:
                            'Are you sure you want to delete "${task.title}"? This cannot be undone.',
                        confirmLabel: 'Delete',
                        isDestructive: true,
                      );
                      if (confirmed == true) {
                        await ref
                            .read(taskListControllerProvider.notifier)
                            .deleteTask(task.id);
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
