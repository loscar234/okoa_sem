import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../domain/entities/task_entity.dart';
import '../controllers/task_list_controller.dart';

/// Screen displaying the list of active tasks with navigation to create and edit workflows.
class TaskListScreen extends ConsumerWidget {
  const TaskListScreen({super.key});

  IconData _iconForTaskType(TaskType type) {
    return switch (type) {
      TaskType.time => Icons.timer_outlined,
      TaskType.application => Icons.apps_outlined,
      TaskType.movement => Icons.directions_walk_outlined,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskListAsync = ref.watch(taskListControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [
          IconButton(
            key: const Key('open_one_time_schedule_button'),
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Schedule Session',
            onPressed: () => context.push('/schedules/new/one-time'),
          ),
          IconButton(
            key: const Key('open_recurring_schedule_button'),
            icon: const Icon(Icons.repeat_outlined),
            tooltip: 'Schedule Recurring',
            onPressed: () => context.push('/schedules/new/recurring'),
          ),
          IconButton(
            key: const Key('open_agenda_button'),
            icon: const Icon(Icons.view_agenda_outlined),
            tooltip: 'View Agenda',
            onPressed: () => context.push('/agenda'),
          ),
          IconButton(
            key: const Key('refresh_tasks_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Tasks',
            onPressed: () =>
                ref.read(taskListControllerProvider.notifier).loadTasks(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('create_task_fab'),
        onPressed: () => context.push('/tasks/new'),
        tooltip: 'Create Task',
        child: const Icon(Icons.add),
      ),
      body: taskListAsync.when(
        loading: () => const AppLoadingState(message: 'Loading tasks...'),
        error: (error, _) => AppErrorState(
          errorMessage: error.toString(),
          onRetry: () =>
              ref.read(taskListControllerProvider.notifier).loadTasks(),
        ),
        data: (tasks) {
          final activeTasks = tasks.where((t) => !t.isArchived).toList();

          if (activeTasks.isEmpty) {
            return AppEmptyState(
              title: 'No Active Tasks',
              message: 'Create study sessions to schedule active enforcement.',
              actionLabel: 'Create Task',
              onAction: () => context.push('/tasks/new'),
            );
          }

          return ListView.separated(
            padding: AppSpacing.paddingLg,
            itemCount: activeTasks.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final task = activeTasks[index];

              return AppCard(
                key: Key('task_card_${task.id}'),
                onTap: () => context.push('/tasks/edit/${task.id}'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        _iconForTaskType(task.taskType),
                        size: 24,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (task.description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              task.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.xs),
                          StatusIndicator(
                            label: task.taskType.name,
                            status: StatusType.active,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: Key('archive_task_${task.id}'),
                      icon: const Icon(
                        Icons.archive_outlined,
                        color: AppColors.textSecondary,
                      ),
                      tooltip: 'Archive Task',
                      onPressed: () async {
                        final confirmed = await showConfirmationDialog(
                          context: context,
                          title: 'Archive Task',
                          content:
                              'Are you sure you want to archive "${task.title}"?',
                          confirmLabel: 'Archive',
                          isDestructive: true,
                        );

                        if (confirmed == true) {
                          await ref
                              .read(taskListControllerProvider.notifier)
                              .archiveTask(task.id);
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
