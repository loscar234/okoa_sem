import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../../schedules/domain/entities/schedule_template_entity.dart';
import '../../domain/entities/task_entity.dart';
import '../controllers/schedule_folder_controller.dart';
import '../controllers/task_list_controller.dart';

/// Legacy provider alias for backward compatibility with existing tests.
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final taskListAsync = ref.watch(taskListControllerProvider);
    final foldersAsync = ref.watch(scheduleFoldersWithTasksProvider);
    final unassignedTasks = ref.watch(unassignedTasksProvider);
    final mutationStatus = ref.watch(taskMutationStatusProvider);

    ref.listen<TaskMutationStatus>(taskMutationStatusProvider, (_, next) {
      if (next.hasError) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text('Task operation failed: ${next.errorMessage}'),
              backgroundColor: AppColors.error,
            ),
          );
      }
    });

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
              ref.invalidate(scheduleFoldersWithTasksProvider);
              ref.invalidate(scheduleFoldersProvider);
              ref.read(taskListControllerProvider.notifier).loadTasks();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'task_list_create_task_fab',
        key: const Key('create_task_fab'),
        onPressed: () => context.push('/tasks/new'),
        tooltip: 'Create Task',
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        child: const Icon(Icons.add),
      ),
      body: Stack(
        children: [
          taskListAsync.when(
            loading: () => const AppLoadingState(message: 'Loading tasks...'),
            error: (error, _) => AppErrorState(
              errorMessage: error.toString(),
              onRetry: () {
                ref.invalidate(scheduleFoldersWithTasksProvider);
                ref.invalidate(scheduleFoldersProvider);
                ref.read(taskListControllerProvider.notifier).loadTasks();
              },
            ),
            data: (_) {
              return foldersAsync.when(
                loading: () =>
                    const AppLoadingState(message: 'Loading folders...'),
                error: (err, _) => AppErrorState(
                  errorMessage: err.toString(),
                  onRetry: () {
                    ref.invalidate(scheduleFoldersWithTasksProvider);
                    ref.invalidate(scheduleFoldersProvider);
                  },
                ),
                data: (folders) {
                  final hasNoContent =
                      folders.isEmpty && unassignedTasks.isEmpty;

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
                      if (folders.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Row(
                            children: [
                              Icon(
                                Icons.folder_shared_outlined,
                                size: 16,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  'SCHEDULE FOLDERS',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.1,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Render each ScheduleTemplate as a Folder
                        for (final folder in folders) ...[
                          _buildFolderCard(
                            context: context,
                            ref: ref,
                            folder: folder,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ],

                      // Unassigned / Standalone Tasks
                      if (unassignedTasks.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            children: [
                              Icon(
                                Icons.insert_drive_file_outlined,
                                size: 16,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  'STANDALONE TASKS',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.1,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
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
          if (mutationStatus.isInProgress)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(),
            ),
        ],
      ),
    );
  }

  Widget _buildFolderStatusBadge(
    ScheduleFolderEntity folder,
    ColorScheme colorScheme,
  ) {
    if (folder.isRunning) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.success,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.play_arrow, size: 10, color: Colors.white),
            SizedBox(width: 2),
            Text(
              'RUNNING',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    } else if (folder.isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 10, color: AppColors.textMuted),
            SizedBox(width: 2),
            Text(
              'COMPLETED',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule, size: 10, color: colorScheme.primary),
            const SizedBox(width: 2),
            Text(
              'UPCOMING',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildTodayBadge(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
    );
  }

  Widget _buildFolderCard({
    required BuildContext context,
    required WidgetRef ref,
    required ScheduleFolderEntity folder,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isToday = folder.isToday;
    final isRunning = folder.isRunning;

    return Card(
      color: isToday
          ? colorScheme.surfaceContainerHighest
          : colorScheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isRunning
              ? AppColors.success
              : (isToday
                    ? colorScheme.primary.withValues(alpha: 0.6)
                    : colorScheme.outlineVariant),
          width: (isRunning || isToday) ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: Key('folder_tile_${folder.id}'),
          initiallyExpanded: isToday || folder.tasks.isNotEmpty,
          leading: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: isRunning
                  ? AppColors.success.withValues(alpha: 0.15)
                  : (isToday
                        ? colorScheme.primaryContainer
                        : colorScheme.surfaceContainerHighest),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isRunning ? Icons.folder_open_outlined : Icons.folder_outlined,
              size: 24,
              color: isRunning
                  ? AppColors.success
                  : (isToday
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.primary),
            ),
          ),
          title: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              final textScaler = MediaQuery.textScalerOf(context);

              final titleStyle = TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              );

              final badges = Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildFolderStatusBadge(folder, colorScheme),
                  if (isToday) _buildTodayBadge(colorScheme),
                ],
              );

              Widget buildTitleText() => Text(
                folder.displayName,
                softWrap: true,
                maxLines: null,
                style: titleStyle,
              );

              // Calculate width required for secondary badges with font scaling applied
              final statusBadgeWidth = textScaler.scale(70.0) + 28.0;
              final todayBadgeWidth = isToday
                  ? (textScaler.scale(40.0) + 20.0)
                  : 0.0;
              final totalBadgesWidth =
                  statusBadgeWidth +
                  todayBadgeWidth +
                  (isToday ? AppSpacing.xs : 0.0);

              // Measure single-line text width to check whether side-by-side fits without crowding
              final textPainter = TextPainter(
                text: TextSpan(text: folder.displayName, style: titleStyle),
                textDirection:
                    Directionality.maybeOf(context) ?? TextDirection.ltr,
                textScaler: textScaler,
                maxLines: 1,
              )..layout(maxWidth: double.infinity);

              final canFitSideBySide =
                  !maxWidth.isInfinite &&
                  (textPainter.width + totalBadgesWidth + AppSpacing.md <=
                      maxWidth);

              if (canFitSideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: buildTitleText()),
                    const SizedBox(width: AppSpacing.xs),
                    badges,
                  ],
                );
              }

              // When space is limited or title is long, the title gets priority and full horizontal space;
              // secondary badges reflow below onto their own line without truncating the title.
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  buildTitleText(),
                  const SizedBox(height: AppSpacing.xs),
                  badges,
                ],
              );
            },
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              '${folder.taskCount} task file${folder.taskCount == 1 ? '' : 's'} • ${folder.completedTaskCount} completed • ${folder.template.startTime} - ${folder.template.endTime}',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          children: [
            if (folder.tasks.isEmpty)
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
              for (final task in folder.tasks)
                _buildTaskFileItem(context: context, ref: ref, task: task),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: OutlinedButton.icon(
                key: Key('add_task_to_folder_${folder.id}'),
                onPressed: () =>
                    context.push('/tasks/new?templateId=${folder.id}'),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Task to this Schedule'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  side: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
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
        onTap: () {
          if (task.canEdit) {
            context.push('/tasks/edit/${task.id}');
          } else {
            final reason = task.isRunning
                ? 'This task is currently running and locked for editing.'
                : (task.isCompleted
                      ? 'This task is completed and in read-only mode.'
                      : 'This task begins in less than 30 minutes and is locked.');
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content: Text(reason),
                  backgroundColor: AppColors.info,
                ),
              );
          }
        },
        leading: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: task.isRunning
                ? AppColors.success.withValues(alpha: 0.15)
                : colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            _iconForTaskType(task.taskType),
            size: 20,
            color: task.isRunning ? AppColors.success : colorScheme.primary,
          ),
        ),
        title: Text(
          task.title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
            decoration: task.isCompleted ? TextDecoration.lineThrough : null,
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
            const SizedBox(height: 6),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Type Badge
                StatusIndicator(
                  label: task.taskType.name.toUpperCase(),
                  status: StatusType.active,
                ),

                // Lifecycle State Badge
                _buildLifecycleBadge(task, colorScheme),

                // Start / Duration display
                if (task.startTime != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${task.startTime} (${task.durationMinutes ?? 0}m)',
                      style: TextStyle(
                        fontSize: 11,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),

                // Restricted Apps Badge
                if (task.restrictedApps.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${task.restrictedApps.length} restricted',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        trailing: IconButton(
          key: Key('archive_task_${task.id}'),
          icon: Icon(
            task.canDelete ? Icons.archive_outlined : Icons.lock_outline,
            color: task.canDelete
                ? colorScheme.onSurfaceVariant
                : colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            size: 20,
          ),
          tooltip: task.canDelete
              ? 'Archive Task'
              : (task.isRunning
                    ? 'Running tasks cannot be archived'
                    : 'Locked against removal'),
          onPressed:
              task.canDelete &&
                  !ref.read(taskMutationStatusProvider).isInProgress
              ? () async {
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
                }
              : null,
        ),
      ),
    );
  }

  Widget _buildLifecycleBadge(TaskEntity task, ColorScheme colorScheme) {
    if (task.isRunning) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.success, width: 0.8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.play_arrow, size: 12, color: AppColors.success),
            SizedBox(width: 2),
            Text(
              'RUNNING',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: AppColors.success,
              ),
            ),
          ],
        ),
      );
    } else if (task.isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 12, color: AppColors.textMuted),
            SizedBox(width: 2),
            Text(
              'COMPLETED',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      );
    } else {
      final isLocked = task.isLockedForEditing;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: isLocked
              ? AppColors.warning.withValues(alpha: 0.12)
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isLocked ? Icons.lock_clock_outlined : Icons.schedule_outlined,
              size: 12,
              color: isLocked ? AppColors.warning : colorScheme.primary,
            ),
            const SizedBox(width: 2),
            Text(
              isLocked ? 'LOCKED (30m)' : 'UPCOMING',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isLocked ? AppColors.warning : colorScheme.primary,
              ),
            ),
          ],
        ),
      );
    }
  }
}
