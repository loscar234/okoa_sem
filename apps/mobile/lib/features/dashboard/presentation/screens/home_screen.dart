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
/// Refactored to match the streamlined, high-contrast dark UI with live, reactive data:
/// 1. Top Header: "OKOA SEM" branding, dynamic student greeting, subtitle,
///    and circular action buttons (Refresh and Logout).
/// 2. Today's Progress Card: prominent circular progress indicator dynamically
///    wired to the local SQLite database, showing actual completed and uncompleted tasks.
/// 3. Quick Actions: 2-button horizontal layout for "New Task" and "Agenda".
/// 4. Today's Commitments Section: actively renders tasks created for today,
///    allowing inline completion toggles and displaying running/completed/upcoming status.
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

    // Periodic tick every 15s to re-evaluate active time windows,
    // transitions from UPCOMING -> RUNNING -> COMPLETED, and keep UI fresh.
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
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
    final timeService = ref.watch(timeServiceProvider);
    final now = timeService.now();

    final authState = ref.watch(authControllerProvider);
    final user = authState.value;

    return Scaffold(
      key: const Key('home_screen'),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ResponsiveLayout(
          maxWidth: 600,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: RefreshIndicator(
            onRefresh: () async {
              await _triggerFullRefresh();
              if (mounted) setState(() {});
            },
            color: const Color(0xFF1D72FE),
            backgroundColor: const Color(0xFF1C1D22),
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
                  _TodayProgressCard(now: now),
                  const SizedBox(height: AppSpacing.lg),
                  const _QuickActionsRow(),
                  _TodayTasksSection(now: now),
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
// Helper Functions for Dynamic Task Filtering and Status Evaluation
// =============================================================================

List<TaskEntity> _getTodayTasks({
  required List<TaskEntity> allTasks,
  required List<ScheduleFolderEntity> folders,
  required DateTime now,
}) {
  final todayKey =
      '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  return allTasks.where((t) {
    if (t.isArchived && t.status.toUpperCase() != 'OVERRIDDEN') {
      return false;
    }
    // 1. Explicit dateKey matching today
    if (t.dateKey != null && t.dateKey!.isNotEmpty) {
      if (t.dateKey == todayKey) return true;
    }
    // 2. Belongs to a schedule folder that is scheduled for today
    if (t.templateId != null && t.templateId!.isNotEmpty) {
      final folder = folders.where((f) => f.id == t.templateId).firstOrNull;
      if (folder != null && folder.isToday) return true;
    }
    // 3. Has a scheduled start time matching today's calendar date
    if (t.scheduledStartDateTime != null) {
      final start = t.scheduledStartDateTime!.toLocal();
      if (start.year == now.year &&
          start.month == now.month &&
          start.day == now.day) {
        return true;
      }
    }
    // 4. Was created today
    final created = t.createdAt.toLocal();
    return created.year == now.year &&
        created.month == now.month &&
        created.day == now.day;
  }).toList();
}

bool _isTaskCompleted(TaskEntity task) {
  return task.isCompleted ||
      task.status.toUpperCase() == 'COMPLETED' ||
      task.status.toUpperCase() == 'OVERRIDDEN';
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
              const Text(
                'OKOA SEM',
                style: TextStyle(
                  color: Color(0xFF1D72FE),
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Hello, $greetingName.',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Your day, your goals.',
                style: TextStyle(
                  color: Color(0xFF9CA3AF),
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
    return Semantics(
      label: tooltip,
      button: true,
      child: Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF22242B),
        ),
        child: IconButton(
          icon: Icon(icon, size: 22, color: Colors.white),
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

class _TodayProgressCard extends ConsumerWidget {
  final DateTime now;

  const _TodayProgressCard({required this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Listen to TaskListController (backed by local SQLite database)
    final taskListAsync = ref.watch(taskListControllerProvider);
    // 2. Listen to Schedule Folders (backed by joined SQLite template + tasks)
    final foldersAsync = ref.watch(scheduleFoldersWithTasksProvider);
    // 3. Listen to AgendaController (backed by local SQLite occurrences)
    final agendaAsync = ref.watch(agendaControllerProvider);

    final tasks = taskListAsync.value ?? const <TaskEntity>[];
    final folders = foldersAsync.value ?? const <ScheduleFolderEntity>[];

    final tasksToday = _getTodayTasks(
      allTasks: tasks,
      folders: folders,
      now: now,
    );

    final occurrences = agendaAsync.value ?? const <ScheduleOccurrenceEntity>[];
    final todayOccurrences = occurrences.where((occ) {
      final d = occ.scheduledDate.toLocal();
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }).toList();

    int totalTasks = 0;
    int completedTasks = 0;

    // Scheduled occurrences are authoritative when available because their
    // completion status changes independently of the parent task record.
    if (todayOccurrences.isNotEmpty) {
      totalTasks = todayOccurrences.length;
      completedTasks = todayOccurrences
          .where((occ) => occ.status.toLowerCase() == 'completed')
          .length;
    } else if (tasksToday.isNotEmpty) {
      // Unscheduled tasks still contribute to the daily progress card.
      totalTasks = tasksToday.length;
      completedTasks = tasksToday.where(_isTaskCompleted).length;
    }

    final int uncompletedTasks = (totalTasks - completedTasks).clamp(
      0,
      totalTasks,
    );

    final int percentage = totalTasks > 0
        ? ((completedTasks / totalTasks) * 100).round()
        : 0;

    final double progressValue = totalTasks > 0
        ? (completedTasks / totalTasks).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      key: const Key('home_progress_card'),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D22),
        borderRadius: BorderRadius.circular(24),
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
                    backgroundColor: const Color(0xFF0F265C),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF1D72FE),
                    ),
                  ),
                ),
                Text(
                  '$percentage%',
                  style: const TextStyle(
                    color: Colors.white,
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
                const Text(
                  "Today's Progress",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$completedTasks of $totalTasks commitments met',
                  key: const Key('home_commitments_ratio_text'),
                  style: const TextStyle(
                    color: Color(0xFF9CA3AF),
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
                          color: const Color(0xFF0F2B48),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$completedTasks completed',
                          style: const TextStyle(
                            color: Color(0xFF60A5FA),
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
                              ? const Color(0xFF2C2208)
                              : const Color(0xFF0F2B1D),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$uncompletedTasks not completed',
                          key: const Key('home_uncompleted_count_text'),
                          style: TextStyle(
                            color: uncompletedTasks > 0
                                ? const Color(0xFFFBBF24)
                                : const Color(0xFF34D399),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                // Off-screen semantics keys for compatibility
                Opacity(
                  opacity: 0.0,
                  child: SizedBox(
                    width: 0,
                    height: 0,
                    child: Row(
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
                color: const Color(0xFF071F4D),
                border: Border.all(color: const Color(0xFF164CB6), width: 1.5),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_circle_outline_rounded,
                        color: Color(0xFF2563EB),
                        size: 22,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'New Task',
                        style: TextStyle(
                          color: Color(0xFF2563EB),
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
                color: const Color(0xFF22242B),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Agenda',
                        style: TextStyle(
                          color: Colors.white,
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

class _TodayTasksSection extends ConsumerWidget {
  final DateTime now;

  const _TodayTasksSection({required this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskListAsync = ref.watch(taskListControllerProvider);
    final foldersAsync = ref.watch(scheduleFoldersWithTasksProvider);

    final tasks = taskListAsync.value ?? const <TaskEntity>[];
    final folders = foldersAsync.value ?? const <ScheduleFolderEntity>[];

    final tasksToday = _getTodayTasks(
      allTasks: tasks,
      folders: folders,
      now: now,
    );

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
            const Text(
              "TODAY'S COMMITMENTS",
              style: TextStyle(
                color: Color(0xFF9CA3AF),
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            Text(
              '${tasksToday.length} task${tasksToday.length == 1 ? '' : 's'}',
              style: const TextStyle(
                color: Color(0xFF1D72FE),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Column(
          children: tasksToday.map((task) {
            final isCompleted = _isTaskCompleted(task);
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
                color: const Color(0xFF1C1D22),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isRunning
                      ? const Color(0xFF10B981)
                      : (isCompleted
                            ? const Color(0xFF282A33)
                            : const Color(0xFF1E3A8A)),
                  width: isRunning ? 1.5 : 1.0,
                ),
              ),
              child: InkWell(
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
                          backgroundColor: const Color(0xFF1D72FE),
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
                      // Quick Completion Toggle Button
                      IconButton(
                        key: Key('toggle_task_completion_${task.id}'),
                        icon: Icon(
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
                        onPressed: () {
                          ref
                              .read(taskListControllerProvider.notifier)
                              .toggleTaskCompletion(task.id);
                        },
                        tooltip: isCompleted
                            ? 'Mark as pending'
                            : 'Mark as completed',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 10),
                      // Task icon badge
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isRunning
                              ? const Color(0xFF064E3B)
                              : const Color(0xFF22242B),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          typeIcon,
                          size: 18,
                          color: isRunning
                              ? const Color(0xFF34D399)
                              : const Color(0xFF1D72FE),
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
                                    ? const Color(0xFF6B7280)
                                    : Colors.white,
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
                                    style: const TextStyle(
                                      color: Color(0xFF9CA3AF),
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
                                        ? const Color(0xFF064E3B)
                                        : (isCompleted
                                              ? const Color(0xFF1F2937)
                                              : const Color(0xFF172554)),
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
                                          ? const Color(0xFF34D399)
                                          : (isCompleted
                                                ? const Color(0xFF9CA3AF)
                                                : const Color(0xFF60A5FA)),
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
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFF4B5563),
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
    return InkWell(
      key: const Key('home_tomorrow_unwritten_card'),
      onTap: () => context.push('/planning'),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        decoration: BoxDecoration(
          color: const Color(0xFF19160A),
          border: Border.all(color: const Color(0xFF6E520B), width: 1.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF382905),
              ),
              child: const Icon(
                Icons.lock_clock,
                color: Color(0xFFFBBF24),
                size: 26,
              ),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Tomorrow is unwritten',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "Tap to configure tomorrow's schedule.",
                    style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF1D72FE),
              size: 24,
            ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'MOVEMENT & ACTIVITY',
          style: TextStyle(
            color: Color(0xFF9CA3AF),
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
              color: const Color(0xFF1C1D22),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF102859),
                  ),
                  child: const Icon(
                    Icons.directions_run_rounded,
                    color: Color(0xFF1D72FE),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Open Movement Tracker',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Track physical activity & GPS.',
                        style: TextStyle(
                          color: Color(0xFF9CA3AF),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF1D72FE),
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
