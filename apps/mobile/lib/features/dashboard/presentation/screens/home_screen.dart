import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/time_providers.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/theme_controller.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../planning/domain/entities/daily_plan_entity.dart';
import '../../../planning/domain/entities/planning_deadline_config.dart';
import '../../../planning/domain/entities/planning_status.dart';
import '../../../planning/presentation/controllers/daily_plan_controller.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/presentation/controllers/agenda_controller.dart';
import '../../../settings/presentation/controllers/deadline_settings_controller.dart';

/// Primary Home Dashboard for OKOA SEM students.
///
/// Presents a focused, high-contrast daily overview:
/// 1. Academic header with student identity and account action.
/// 2. Today's progress overview derived from real schedule occurrences.
/// 3. Quick action tiles to key academic workflows.
/// 4. Planning reminder reflecting real daily planning deadlines and state.
/// 5. Preview of upcoming activities linked directly to the full agenda.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeAsync = ref.watch(themeControllerProvider);
    final accentColor = themeAsync.value ?? AppColors.accent;

    final timeService = ref.watch(timeServiceProvider);
    final now = timeService.now();

    final authState = ref.watch(authControllerProvider);
    final user = authState.value;

    final agendaAsync = ref.watch(agendaControllerProvider);

    final tomorrow = now.add(const Duration(days: 1));
    final tomorrowNormalized = DateTime(
      tomorrow.year,
      tomorrow.month,
      tomorrow.day,
    );
    final dailyPlanAsync = ref.watch(
      dailyPlanControllerProvider(tomorrowNormalized),
    );
    final deadlineAsync = ref.watch(deadlineSettingsControllerProvider);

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
              top: AppSpacing.lg,
              bottom: AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HomeHeader(
                  displayName: user?.displayName,
                  accentColor: accentColor,
                  onLogout: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                ),
                const SizedBox(height: AppSpacing.xl),
                _TodayProgressSection(
                  now: now,
                  agendaAsync: agendaAsync,
                  accentColor: accentColor,
                ),
                const SizedBox(height: AppSpacing.xl),
                _QuickActionsSection(accentColor: accentColor),
                const SizedBox(height: AppSpacing.xl),
                _PlanningReminderSection(
                  dailyPlanAsync: dailyPlanAsync,
                  deadlineAsync: deadlineAsync,
                  accentColor: accentColor,
                ),
                const SizedBox(height: AppSpacing.xl),
                _UpcomingActivitiesSection(
                  now: now,
                  agendaAsync: agendaAsync,
                  accentColor: accentColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// A. Header
// =============================================================================

class _HomeHeader extends StatelessWidget {
  final String? displayName;
  final Color accentColor;
  final VoidCallback onLogout;

  const _HomeHeader({
    required this.displayName,
    required this.accentColor,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final hasName = displayName != null && displayName!.trim().isNotEmpty;
    final subtitle = hasName
        ? 'Welcome back, ${displayName!.trim()}. Stay intentional.'
        : 'Stay intentional. Keep moving forward.';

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
                  color: accentColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'Your day, your goals.',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Semantics(
          label: 'Logout',
          button: true,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface,
              border: Border.all(color: AppColors.border),
            ),
            child: IconButton(
              key: const Key('home_logout_button'),
              icon: const Icon(Icons.person_outline, size: 22),
              color: AppColors.textSecondary,
              tooltip: 'Logout',
              onPressed: onLogout,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// B. Today's Progress Overview
// =============================================================================

class _TodayProgressSection extends StatelessWidget {
  final DateTime now;
  final AsyncValue<List<ScheduleOccurrenceEntity>> agendaAsync;
  final Color accentColor;

  const _TodayProgressSection({
    required this.now,
    required this.agendaAsync,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "TODAY'S PROGRESS",
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          key: const Key('home_progress_card'),
          backgroundColor: AppColors.surface,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: agendaAsync.hasError
              ? const Row(
                  children: [
                    Icon(Icons.error_outline, color: AppColors.error, size: 20),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Unable to load schedule data.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                )
              : agendaAsync.isLoading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    'Loading schedule...',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                )
              : _buildProgressContent(occurrences: agendaAsync.value ?? []),
        ),
      ],
    );
  }

  Widget _buildProgressContent({
    required List<ScheduleOccurrenceEntity> occurrences,
  }) {
    final todayOccurrences = occurrences.where((occ) {
      final d = occ.scheduledDate.toLocal();
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }).toList();

    final scheduledCount = todayOccurrences.length;
    final completedCount = todayOccurrences
        .where((occ) => occ.status.toLowerCase() == 'completed')
        .length;

    final scheduledText = scheduledCount > 0 ? '$scheduledCount' : '—';
    final completedText = scheduledCount > 0 ? '$completedCount' : '—';
    final progressPercent = scheduledCount > 0
        ? ((completedCount / scheduledCount) * 100).round()
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Your progress',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Icon(Icons.show_chart, color: accentColor, size: 22),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: 'Scheduled',
                value: scheduledText,
                valueKey: const Key('home_scheduled_count'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _StatTile(
                label: 'Completed',
                value: completedText,
                valueKey: const Key('home_completed_count'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (scheduledCount > 0) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: completedCount / scheduledCount,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '$completedCount of $scheduledCount activities completed ($progressPercent%)',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ] else ...[
          Text(
            occurrences.isEmpty
                ? 'Live figures will come from your existing application data.'
                : 'No activities scheduled for today.',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  const _StatTile({required this.label, required this.value, this.valueKey});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            key: valueKey,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// C. Quick Actions
// =============================================================================

class _QuickActionsSection extends StatelessWidget {
  final Color accentColor;

  const _QuickActionsSection({required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick actions',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                key: const Key('quick_action_create_task'),
                title: 'Create task',
                subtitle: 'Add a commitment',
                icon: Icons.add_circle_outline,
                accentColor: accentColor,
                onTap: () => context.push('/tasks/new'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _QuickActionCard(
                key: const Key('quick_action_view_agenda'),
                title: 'View agenda',
                subtitle: 'See your schedule',
                icon: Icons.calendar_today_outlined,
                accentColor: accentColor,
                onTap: () => context.go('/agenda'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                key: const Key('quick_action_focus'),
                title: 'Focus & protection',
                subtitle: 'Check your status',
                icon: Icons.center_focus_strong_outlined,
                accentColor: accentColor,
                onTap: () => context.go('/focus'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _QuickActionCard(
                key: const Key('quick_action_movement'),
                title: 'Movement',
                subtitle: 'Open movement tracking',
                icon: Icons.directions_walk_outlined,
                accentColor: accentColor,
                onTap: () => context.push('/movement'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _QuickActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      backgroundColor: AppColors.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accentColor, size: 24),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// D. Planning Reminder
// =============================================================================

class _PlanningReminderSection extends StatelessWidget {
  final AsyncValue<DailyPlanEntity> dailyPlanAsync;
  final AsyncValue<PlanningDeadlineConfig?> deadlineAsync;
  final Color accentColor;

  const _PlanningReminderSection({
    required this.dailyPlanAsync,
    required this.deadlineAsync,
    required this.accentColor,
  });

  String _formatDeadline(TimeOfDay? time) {
    if (time == null) return '9:00 PM';
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final status = dailyPlanAsync.value?.status ?? PlanningStatus.planningOpen;
    final deadlineConfig = deadlineAsync.value;
    final deadlineFormatted = _formatDeadline(deadlineConfig?.time);

    final (label, statusType, guidance, actionLabel) = switch (status) {
      PlanningStatus.planComplete => (
        'Plan complete',
        StatusType.completed,
        'Tomorrow\'s plan is confirmed and locked in.',
        'View tomorrow\'s plan',
      ),
      PlanningStatus.planningOpen => (
        'Planning open',
        StatusType.pending,
        'Prepare your next-day commitments before your configured deadline ($deadlineFormatted).',
        'Prepare tomorrow\'s plan',
      ),
      PlanningStatus.locked => (
        'Locked',
        StatusType.error,
        'The planning deadline ($deadlineFormatted) has passed for tomorrow.',
        'Review plan status',
      ),
      PlanningStatus.recoveryRequired => (
        'Recovery required',
        StatusType.warning,
        'Timezone or temporal change detected. Schedule reconciliation required.',
        'Resolve planning',
      ),
      PlanningStatus.notConfigured => (
        'Not configured',
        StatusType.unavailable,
        'Configure your daily planning deadline to establish daily focus habits.',
        'Configure deadline',
      ),
    };

    return AppCard(
      key: const Key('home_planning_reminder_card'),
      backgroundColor: AppColors.surface,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.calendar_month_outlined,
                  size: 22,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        const Text(
                          'Tomorrow starts today',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        StatusIndicator(label: label, status: statusType),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      guidance,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          InkWell(
            key: const Key('home_prepare_plan_button'),
            onTap: () => context.push('/planning'),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      actionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(Icons.arrow_forward, color: accentColor, size: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// E. Upcoming Activities
// =============================================================================

class _UpcomingActivitiesSection extends StatelessWidget {
  final DateTime now;
  final AsyncValue<List<ScheduleOccurrenceEntity>> agendaAsync;
  final Color accentColor;

  const _UpcomingActivitiesSection({
    required this.now,
    required this.agendaAsync,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Coming up',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          key: const Key('home_upcoming_card'),
          backgroundColor: AppColors.surface,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: agendaAsync.hasError
              ? const Text(
                  'Unable to load upcoming activities.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                )
              : agendaAsync.isLoading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    'Loading schedule...',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                )
              : _buildUpcomingContent(
                  occurrences: agendaAsync.value ?? [],
                  context: context,
                ),
        ),
      ],
    );
  }

  Widget _buildUpcomingContent({
    required List<ScheduleOccurrenceEntity> occurrences,
    required BuildContext context,
  }) {
    final upcoming = occurrences.where((occ) {
      final occDate = occ.scheduledDate.toLocal();
      final isFutureOrToday =
          occDate.isAfter(now.subtract(const Duration(minutes: 30))) ||
          (occDate.year == now.year &&
              occDate.month == now.month &&
              occDate.day == now.day);
      final isUnfinished =
          occ.status.toLowerCase() != 'completed' &&
          occ.status.toLowerCase() != 'cancelled';
      return isFutureOrToday && isUnfinished;
    }).toList();

    upcoming.sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
    final previewItems = upcoming.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (previewItems.isEmpty) ...[
          const Text(
            'Upcoming scheduled activities will appear here.',
            key: Key('home_upcoming_empty_state'),
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.md),
        ] else ...[
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: previewItems.length,
            separatorBuilder: (_, _) =>
                const Divider(color: AppColors.border, height: AppSpacing.lg),
            itemBuilder: (context, index) {
              final item = previewItems[index];
              return _UpcomingPreviewItem(
                occurrence: item,
                accentColor: accentColor,
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        InkWell(
          key: const Key('home_view_full_agenda_button'),
          onTap: () => context.go('/agenda'),
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    'View full agenda',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(Icons.arrow_forward, color: accentColor, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _UpcomingPreviewItem extends ConsumerWidget {
  final ScheduleOccurrenceEntity occurrence;
  final Color accentColor;

  const _UpcomingPreviewItem({
    required this.occurrence,
    required this.accentColor,
  });

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  StatusType _mapStatus(String status) {
    return switch (status.toLowerCase()) {
      'completed' => StatusType.completed,
      'active' || 'in_progress' => StatusType.active,
      'pending' => StatusType.pending,
      'cancelled' => StatusType.warning,
      'failed' || 'missed' => StatusType.error,
      _ => StatusType.unknown,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskAsync = ref.watch(taskForTemplateProvider(occurrence.templateId));
    final templateAsync = ref.watch(
      templateByIdProvider(occurrence.templateId),
    );

    final timeString =
        (occurrence.actualStartTime != null && occurrence.actualEndTime != null)
        ? '${_formatTime(occurrence.actualStartTime!)} - ${_formatTime(occurrence.actualEndTime!)}'
        : templateAsync.value != null
        ? '${templateAsync.value!.startTime} - ${templateAsync.value!.endTime}'
        : _formatTime(occurrence.scheduledDate);

    final title = taskAsync.value?.title ?? 'Scheduled Activity';

    return InkWell(
      key: Key('home_upcoming_item_${occurrence.id}'),
      onTap: () => context.push('/schedule/${occurrence.id}'),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.event_outlined, size: 20, color: accentColor),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  timeString,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          StatusIndicator(
            label: occurrence.status,
            status: _mapStatus(occurrence.status),
          ),
        ],
      ),
    );
  }
}
