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
/// Refactored to match the streamlined, high-contrast dark UI:
/// 1. Top Header: "OKOA SEM" branding, dynamic student greeting, subtitle,
///    and circular action buttons (Refresh and Logout).
/// 2. Today's Progress Card: prominent circular progress indicator dynamically
///    wired to the local SQLite database.
/// 3. Quick Actions: 2-button horizontal layout for "New Task" and "Agenda".
/// 4. "Tomorrow is unwritten" highlighted gold card routing to tomorrow's planning.
/// 5. "MOVEMENT & ACTIVITY" section linking to the GPS/Movement tracker.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                    ref.read(taskListControllerProvider.notifier).loadTasks();
                    ref.invalidate(scheduleFoldersWithTasksProvider);
                    ref.read(agendaControllerProvider.notifier).refresh();
                  },
                  onLogout: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                ),
                const SizedBox(height: AppSpacing.lg),
                _TodayProgressCard(now: now),
                const SizedBox(height: AppSpacing.lg),
                const _QuickActionsRow(),
                const SizedBox(height: AppSpacing.lg),
                const _TomorrowUnwrittenCard(),
                const SizedBox(height: AppSpacing.xl),
                const _MovementSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
// 2. Today's Progress Card (Dynamic Database Binding)
// =============================================================================

class _TodayProgressCard extends ConsumerWidget {
  final DateTime now;

  const _TodayProgressCard({required this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Listen to TaskListController (backed by local SQLite database)
    final taskListAsync = ref.watch(taskListControllerProvider);
    // 2. Listen to AgendaController (backed by local SQLite occurrences)
    final agendaAsync = ref.watch(agendaControllerProvider);

    final todayKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final tasks = taskListAsync.value ?? const <TaskEntity>[];

    final tasksToday = tasks.where((t) {
      if (t.isArchived && t.status != 'OVERRIDDEN') return false;
      if (t.dateKey != null && t.dateKey!.isNotEmpty) {
        return t.dateKey == todayKey;
      }
      final created = t.createdAt.toLocal();
      return created.year == now.year &&
          created.month == now.month &&
          created.day == now.day;
    }).toList();

    final occurrences = agendaAsync.value ?? const <ScheduleOccurrenceEntity>[];
    final todayOccurrences = occurrences.where((occ) {
      final d = occ.scheduledDate.toLocal();
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }).toList();

    int totalTasks = 0;
    int completedTasks = 0;

    if (todayOccurrences.isNotEmpty) {
      totalTasks = todayOccurrences.length;
      completedTasks = todayOccurrences
          .where((occ) => occ.status.toLowerCase() == 'completed')
          .length;
    } else if (tasksToday.isNotEmpty) {
      totalTasks = tasksToday.length;
      completedTasks = tasksToday
          .where(
            (t) =>
                t.isCompleted ||
                t.status == 'COMPLETED' ||
                t.status == 'OVERRIDDEN',
          )
          .length;
    }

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
// 4. "Tomorrow is unwritten" Card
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
// 5. "MOVEMENT & ACTIVITY" Section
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
