import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/time_providers.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/presentation/controllers/agenda_controller.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/controllers/schedule_folder_controller.dart';
import '../../../tasks/presentation/controllers/task_list_controller.dart';

/// Primary Home Dashboard for OKOA SEM students.
///
/// Refactored to match the streamlined, high-contrast UI with live, reactive data:
/// 1. Top Header: "OKOA SEM" branding, dynamic student greeting, subtitle,
///    and circular action buttons (Refresh and Logout), responding to active theme tokens.
/// 2. Today's Progress Card: prominent circular progress indicator dynamically
///    wired to the local SQLite database, showing actual completed and uncompleted tasks.
/// 3. Quick Actions: 2-button horizontal layout for "New Task" and "Agenda".
/// 4. Today's Commitments Section: actively renders tasks created for today,
///    displaying read-only verified running/completed/upcoming status.
/// 5. "Tomorrow is unwritten" highlighted gold card routing to tomorrow's planning.
/// 6. "MOVEMENT & ACTIVITY" section linking to the GPS/Movement tracker.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}

    // Periodic tick every 15s to silently refresh data from SQLite,
    // re-evaluate active time windows, and keep UI live and responsive.
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        ref.read(taskListControllerProvider.notifier).refreshSilently();
        try {
          ref.read(agendaControllerProvider.notifier).refresh();
        } catch (_) {}
        setState(() {});
      }
    });

    // Actively refresh tasks and occurrences on initial display
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _triggerFullRefresh();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _triggerFullRefresh();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    super.dispose();
  }

  Future<void> _triggerFullRefresh() async {
    await ref.read(taskListControllerProvider.notifier).loadTasks();
    ref.invalidate(scheduleFoldersWithTasksProvider);
    try {
      await ref.read(agendaControllerProvider.notifier).refresh();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final timeService = ref.watch(timeServiceProvider);
    final now = timeService.now();

    final authState = ref.watch(authControllerProvider);
    final user = authState.value;

    final taskListAsync = ref.watch(taskListControllerProvider);
    final foldersAsync = ref.watch(scheduleFoldersWithTasksProvider);
    final agendaAsync = ref.watch(agendaControllerProvider);

    final tasks = taskListAsync.value ?? const <TaskEntity>[];
    final folders = foldersAsync.value ?? const <ScheduleFolderEntity>[];
    final occurrences = agendaAsync.value ?? const <ScheduleOccurrenceEntity>[];

    final commitments = _computeTodayCommitments(
      allTasks: tasks,
      folders: folders,
      allOccurrences: occurrences,
      now: now,
    );

    return Scaffold(
      key: const Key('home_screen'),
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: ResponsiveLayout(
          maxWidth: 600,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: RefreshIndicator(
            onRefresh: () async {
              await _triggerFullRefresh();
              if (mounted) setState(() {});
            },
            color: colorScheme.primary,
            backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(
                top: AppSpacing.md,
                bottom: AppSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HomeHeader(
                    user: user,
                    onRefresh: () {
                      _triggerFullRefresh();
                      setState(() {});
                    },
                    onLogout: () =>
                        ref.read(authControllerProvider.notifier).logout(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _TodayProgressCard(commitments: commitments),
                  const SizedBox(height: AppSpacing.lg),
                  const _QuickActionsRow(),
                  _TodayTasksSection(
                    commitments: commitments,
                    hasError: taskListAsync.hasError,
                    onRetry: () => _triggerFullRefresh(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _TomorrowUnwrittenCard(),
                  const SizedBox(height: AppSpacing.xl),
                  const _MovementSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Helper Functions and State for Canonical Current-Day Commitments
// =============================================================================

/// Canonical state representing the user's current-day commitments and derived progress metrics.
class TodayCommitmentsState {
  final List<TaskEntity> tasks;
  final int total;
  final int completed;
  final int notCompleted;
  final int percentage;
  final double progressValue;
  final bool Function(TaskEntity task) isTaskCompleted;

  const TodayCommitmentsState({
    required this.tasks,
    required this.total,
    required this.completed,
    required this.notCompleted,
    required this.percentage,
    required this.progressValue,
    required this.isTaskCompleted,
  });
}

/// Parses a 'YYYY-MM-DD' date string into a local [DateTime] at midnight.
DateTime? _parseDateKey(String? dateKey) {
  if (dateKey == null || dateKey.trim().isEmpty) return null;
  final parts = dateKey.trim().split('-');
  if (parts.length == 3) {
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y != null && m != null && d != null) {
      return DateTime(y, m, d);
    }
  }
  return null;
}

/// Checks whether [dateTime] belongs within the current local calendar day:
/// [startOfToday, startOfTomorrow).
bool _isDateInTodayRange(
  DateTime dateTime,
  DateTime startOfToday,
  DateTime startOfTomorrow,
) {
  final local = dateTime.toLocal();
  return !local.isBefore(startOfToday) && local.isBefore(startOfTomorrow);
}

/// Filters [allTasks] to return ONLY tasks whose scheduled occurrence belongs within
/// the user's current local calendar day: [startOfToday, startOfTomorrow).
List<TaskEntity> _getTodayTasks({
  required List<TaskEntity> allTasks,
  required List<ScheduleFolderEntity> folders,
  required DateTime now,
}) {
  final startOfToday = DateTime(now.year, now.month, now.day);
  final startOfTomorrow = DateTime(now.year, now.month, now.day + 1);

  return allTasks.where((t) {
    if (t.isArchived && t.status.toUpperCase() != 'OVERRIDDEN') {
      return false;
    }

    // 1. Explicit authoritative dateKey assigned to this task
    final explicitDate = _parseDateKey(t.dateKey);
    if (explicitDate != null) {
      return _isDateInTodayRange(explicitDate, startOfToday, startOfTomorrow);
    }

    // 2. Parent schedule folder dateKey or recurring recurrence rules
    if (t.templateId != null && t.templateId!.isNotEmpty) {
      final folder = folders.where((f) => f.id == t.templateId).firstOrNull;
      if (folder != null) {
        final folderDate = _parseDateKey(folder.template.dateKey);
        if (folderDate != null) {
          return _isDateInTodayRange(folderDate, startOfToday, startOfTomorrow);
        }
        if (folder.template.isRecurring) {
          return folder.template.recurrenceRules.contains(now.weekday);
        }
      }
    }

    // 3. Fallback for standalone/legacy tasks or unit-test fixtures without dateKey:
    // strictly bound createdAt local calendar date to [startOfToday, startOfTomorrow)
    return _isDateInTodayRange(t.createdAt, startOfToday, startOfTomorrow);
  }).toList();
}

bool _isTaskCompleted(TaskEntity task) {
  return task.isCompleted ||
      task.status.toUpperCase() == 'COMPLETED' ||
      task.status.toUpperCase() == 'OVERRIDDEN';
}

/// Establishes the single canonical source of truth for the Home Dashboard:
/// Computes today's commitments, progress ratio, and completion status identically.
TodayCommitmentsState _computeTodayCommitments({
  required List<TaskEntity> allTasks,
  required List<ScheduleFolderEntity> folders,
  required List<ScheduleOccurrenceEntity> allOccurrences,
  required DateTime now,
}) {
  final startOfToday = DateTime(now.year, now.month, now.day);
  final startOfTomorrow = DateTime(now.year, now.month, now.day + 1);

  // 1. Authoritative today's tasks
  final tasksToday = _getTodayTasks(
    allTasks: allTasks,
    folders: folders,
    now: now,
  );

  // 2. Authoritative today's occurrences (for occurrence-based completion or standalone occurrences)
  final todayOccurrences = allOccurrences.where((occ) {
    if (occ.status.toLowerCase() == 'cancelled') return false;
    final occDate = occ.scheduledDate.toLocal();
    return !occDate.isBefore(startOfToday) && occDate.isBefore(startOfTomorrow);
  }).toList();

  // 3. Resolve completed occurrences and templates
  final completedOccurrences = todayOccurrences
      .where((occ) => occ.status.toLowerCase() == 'completed')
      .toList();
  final completedTemplateIds = completedOccurrences
      .map((occ) => occ.templateId)
      .toSet();

  final completedTaskIdsFromOccurrences = <String>{};
  for (final folder in folders) {
    if (completedTemplateIds.contains(folder.id)) {
      completedTaskIdsFromOccurrences.add(folder.template.taskId);
      for (final t in folder.tasks) {
        completedTaskIdsFromOccurrences.add(t.id);
      }
    }
  }

  bool isTaskItemCompleted(TaskEntity task) {
    if (_isTaskCompleted(task)) return true;
    if (completedTaskIdsFromOccurrences.contains(task.id)) return true;
    if (task.templateId != null &&
        completedTemplateIds.contains(task.templateId)) {
      return true;
    }
    return false;
  }

  // 4. Single canonical source of truth for total & completed metrics:
  // When tasks are scheduled for today, tasksToday is the authoritative dataset.
  // When only schedule occurrences exist (e.g. pure calendar occurrences without tasks),
  // todayOccurrences serves as the data source.
  final int total;
  final int completed;

  if (tasksToday.isNotEmpty) {
    total = tasksToday.length;
    completed = tasksToday.where(isTaskItemCompleted).length;
  } else if (todayOccurrences.isNotEmpty) {
    total = todayOccurrences.length;
    completed = completedOccurrences.length;
  } else {
    total = 0;
    completed = 0;
  }

  final int notCompleted = (total - completed).clamp(0, total);
  final int percentage = total > 0 ? ((completed / total) * 100).round() : 0;
  final double progressValue = total > 0
      ? (completed / total).clamp(0.0, 1.0)
      : 0.0;

  return TodayCommitmentsState(
    tasks: tasksToday,
    total: total,
    completed: completed,
    notCompleted: notCompleted,
    percentage: percentage,
    progressValue: progressValue,
    isTaskCompleted: isTaskItemCompleted,
  );
}

// =============================================================================
// 1. Header Section
// =============================================================================

class _HomeHeader extends StatelessWidget {
  final UserEntity? user;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;

  const _HomeHeader({
    required this.user,
    required this.onRefresh,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final hasName =
        user?.displayName != null && user!.displayName.trim().isNotEmpty;
    final greetingName = hasName ? user!.displayName.trim() : 'Carlos nduva';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OKOA SEM',
                style: TextStyle(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Hello, $greetingName.',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your day, your goals.',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 15,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CircularHeaderButton(
              key: const Key('home_refresh_button'),
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh',
              onPressed: onRefresh,
            ),
            const SizedBox(width: 10),
            _CircularHeaderButton(
              key: const Key('home_logout_button'),
              icon: Icons.logout_rounded,
              tooltip: 'Logout',
              onPressed: onLogout,
            ),
          ],
        ),
      ],
    );
  }
}

class _CircularHeaderButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _CircularHeaderButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      label: tooltip,
      button: true,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.cardTheme.color ?? colorScheme.surface,
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.5),
            width: 1,
          ),
        ),
        child: IconButton(
          icon: Icon(icon, size: 22, color: colorScheme.onSurface),
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          onPressed: onPressed,
        ),
      ),
    );
  }
}

// =============================================================================
// 2. Today's Progress Card (Live Dynamic Database Binding)
// =============================================================================

class _TodayProgressCard extends StatelessWidget {
  final TodayCommitmentsState commitments;

  const _TodayProgressCard({required this.commitments});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;
    final cardBg = theme.cardTheme.color ?? colorScheme.surface;
    final onSurface = colorScheme.onSurface;
    final onSurfaceVariant = colorScheme.onSurfaceVariant;
    final outline = colorScheme.outline;

    final totalTasks = commitments.total;
    final completedTasks = commitments.completed;
    final uncompletedTasks = commitments.notCompleted;
    final percentage = commitments.percentage;
    final progressValue = commitments.progressValue;

    return Container(
      key: const Key('home_progress_card'),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: outline.withValues(alpha: 0.5), width: 1),
      ),
      child: Row(
        children: [
          // Circular Progress Indicator with centered percentage
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CircularProgressIndicator(
                    value: progressValue,
                    strokeWidth: 8.5,
                    strokeCap: StrokeCap.round,
                    backgroundColor: primaryColor.withValues(alpha: 0.15),
                    valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  ),
                ),
                Text(
                  '$percentage%',
                  style: TextStyle(
                    color: onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Today's Progress",
                  style: TextStyle(
                    color: onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$completedTasks of $totalTasks commitments met',
                  key: const Key('home_commitments_ratio_text'),
                  style: TextStyle(
                    color: onSurfaceVariant,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (totalTasks > 0) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$completedTasks completed',
                          style: TextStyle(
                            color: primaryColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: uncompletedTasks > 0
                              ? AppColors.warning.withValues(alpha: 0.15)
                              : AppColors.success.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$uncompletedTasks not completed',
                          key: const Key('home_uncompleted_count_text'),
                          style: TextStyle(
                            color: uncompletedTasks > 0
                                ? AppColors.warning
                                : AppColors.success,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                // Semantic compatibility keys for testing without layout overflow
                SizedBox(
                  width: 0,
                  height: 0,
                  child: OverflowBox(
                    minWidth: 0,
                    maxWidth: 0,
                    minHeight: 0,
                    maxHeight: 0,
                    child: Stack(
                      children: [
                        Text(
                          '$totalTasks',
                          key: const Key('home_scheduled_count'),
                        ),
                        Text(
                          '$completedTasks',
                          key: const Key('home_completed_count'),
                        ),
                        Text(
                          '$uncompletedTasks',
                          key: const Key('home_pending_count'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. Quick Actions (New Task & Agenda)
// =============================================================================

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;

    return Row(
      children: [
        Expanded(
          child: InkWell(
            key: const Key('quick_action_create_task'),
            onTap: () => context.push('/tasks/new'),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 58,
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.12),
                border: Border.all(
                  color: primaryColor.withValues(alpha: 0.6),
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_circle_outline_rounded,
                        color: primaryColor,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'New Task',
                        style: TextStyle(
                          color: primaryColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: InkWell(
            key: const Key('quick_action_view_agenda'),
            onTap: () => context.go('/agenda'),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 58,
              decoration: BoxDecoration(
                color: theme.cardTheme.color ?? colorScheme.surface,
                border: Border.all(
                  color: colorScheme.outline.withValues(alpha: 0.6),
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        color: colorScheme.onSurface,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Agenda',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 4. Today's Commitments Section (Active Task Overview)
// =============================================================================

class _TodayTasksSection extends StatelessWidget {
  final TodayCommitmentsState commitments;
  final bool hasError;
  final VoidCallback? onRetry;

  const _TodayTasksSection({
    required this.commitments,
    this.hasError = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;
    final cardBg = theme.cardTheme.color ?? colorScheme.surface;
    final onSurface = colorScheme.onSurface;
    final onSurfaceVariant = colorScheme.onSurfaceVariant;
    final outline = colorScheme.outline;

    final tasksToday = commitments.tasks;

    if (hasError && tasksToday.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.lg),
          Text(
            "TODAY'S COMMITMENTS",
            style: TextStyle(
              color: onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: colorScheme.error.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: colorScheme.error, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Failed to load commitments for today.',
                    style: TextStyle(color: colorScheme.error, fontSize: 13),
                  ),
                ),
                if (onRetry != null)
                  TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
        ],
      );
    }

    if (tasksToday.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "TODAY'S COMMITMENTS",
              style: TextStyle(
                color: onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            Text(
              '${tasksToday.length} task${tasksToday.length == 1 ? '' : 's'}',
              style: TextStyle(
                color: primaryColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Column(
          children: tasksToday.map((task) {
            final isCompleted = commitments.isTaskCompleted(task);
            final isRunning = task.isRunning && !isCompleted;

            final IconData typeIcon = switch (task.taskType) {
              TaskType.time => Icons.timer_outlined,
              TaskType.application => Icons.apps_outlined,
              TaskType.movement => Icons.directions_walk_outlined,
            };

            return Container(
              key: Key('home_task_item_${task.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isRunning
                      ? AppColors.success
                      : (isCompleted
                            ? outline.withValues(alpha: 0.4)
                            : primaryColor.withValues(alpha: 0.4)),
                  width: isRunning ? 1.5 : 1.0,
                ),
              ),
              child: InkWell(
                onTap: () {
                  if (task.canEdit && !isCompleted) {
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
                          backgroundColor: primaryColor,
                        ),
                      );
                  }
                },
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      // Read-only Completion Status Indicator (Non-interactive)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {}, // Isolate indicator so taps cannot trigger completion or accidental navigation
                        child: Container(
                          key: Key('task_completion_status_${task.id}'),
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Icon(
                            key: Key('toggle_task_completion_${task.id}'),
                            isCompleted
                                ? Icons.check_circle_rounded
                                : (isRunning
                                      ? Icons.play_circle_filled_rounded
                                      : Icons.radio_button_unchecked_rounded),
                            color: isCompleted
                                ? const Color(0xFF10B981)
                                : (isRunning
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF9CA3AF)),
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Task icon badge
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isRunning
                              ? AppColors.success.withValues(alpha: 0.15)
                              : primaryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          typeIcon,
                          size: 18,
                          color: isRunning ? AppColors.success : primaryColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Task info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isCompleted
                                    ? onSurfaceVariant.withValues(alpha: 0.6)
                                    : onSurface,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                decoration: isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (task.startTime != null &&
                                    task.startTime!.isNotEmpty)
                                  Text(
                                    '${task.startTime} (${task.durationMinutes ?? 0}m)',
                                    style: TextStyle(
                                      color: onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isRunning
                                        ? AppColors.success.withValues(
                                            alpha: 0.15,
                                          )
                                        : (isCompleted
                                              ? outline.withValues(alpha: 0.3)
                                              : primaryColor.withValues(
                                                  alpha: 0.15,
                                                )),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    isRunning
                                        ? 'RUNNING'
                                        : (isCompleted
                                              ? 'COMPLETED'
                                              : (task.isLockedForEditing
                                                    ? 'LOCKED'
                                                    : 'UPCOMING')),
                                    style: TextStyle(
                                      color: isRunning
                                          ? AppColors.success
                                          : (isCompleted
                                                ? onSurfaceVariant
                                                : primaryColor),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: onSurfaceVariant.withValues(alpha: 0.5),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// =============================================================================
// 5. "Tomorrow is unwritten" Card
// =============================================================================

class _TomorrowUnwrittenCard extends StatelessWidget {
  const _TomorrowUnwrittenCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;
    final onSurface = colorScheme.onSurface;
    final onSurfaceVariant = colorScheme.onSurfaceVariant;

    return InkWell(
      key: const Key('home_tomorrow_unwritten_card'),
      onTap: () => context.push('/planning'),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.1),
          border: Border.all(
            color: AppColors.warning.withValues(alpha: 0.4),
            width: 1.2,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.warning.withValues(alpha: 0.2),
              ),
              child: const Icon(
                Icons.lock_clock,
                color: AppColors.warning,
                size: 26,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Tomorrow is unwritten',
                    style: TextStyle(
                      color: onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Tap to configure tomorrow's schedule.",
                    style: TextStyle(color: onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: primaryColor, size: 24),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 6. "MOVEMENT & ACTIVITY" Section
// =============================================================================

class _MovementSection extends StatelessWidget {
  const _MovementSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;
    final cardBg = theme.cardTheme.color ?? colorScheme.surface;
    final onSurface = colorScheme.onSurface;
    final onSurfaceVariant = colorScheme.onSurfaceVariant;
    final outline = colorScheme.outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'MOVEMENT & ACTIVITY',
          style: TextStyle(
            color: onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 14),
        InkWell(
          key: const Key('quick_action_movement'),
          onTap: () => context.push('/movement'),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: outline.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primaryColor.withValues(alpha: 0.15),
                  ),
                  child: Icon(
                    Icons.directions_run_rounded,
                    color: primaryColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Open Movement Tracker',
                        style: TextStyle(
                          color: onSurface,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Track physical activity & GPS.',
                        style: TextStyle(color: onSurfaceVariant, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: primaryColor,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
