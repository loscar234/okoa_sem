import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../controllers/agenda_controller.dart';

/// Screen displaying dedicated recurring schedules created by the student,
/// providing real-time recurrence rules, next session calculation, and management.
class AgendaScreen extends ConsumerWidget {
  const AgendaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final recurringAsync = ref.watch(recurringAgendaControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Recurring Schedules',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            key: const Key('open_recurring_schedule_button'),
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Add Recurring Schedule',
            onPressed: () => context.push('/schedules/new/recurring'),
          ),
          IconButton(
            key: const Key('refresh_agenda_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Schedules',
            onPressed: () =>
                ref.read(recurringAgendaControllerProvider.notifier).refresh(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'agenda_schedule_recurring_fab',
        key: const Key('schedule_session_fab'),
        onPressed: () => context.push('/schedules/new/recurring'),
        icon: const Icon(Icons.add),
        label: const Text('Add Recurring Schedule'),
      ),
      body: recurringAsync.when(
        loading: () =>
            const AppLoadingState(message: 'Loading recurring schedules...'),
        error: (error, _) => AppErrorState(
          errorMessage: 'Unable to load recurring schedules.',
          onRetry: () =>
              ref.read(recurringAgendaControllerProvider.notifier).refresh(),
        ),
        data: (schedules) {
          if (schedules.isEmpty) {
            return AppEmptyState(
              key: const Key('agenda_empty_state'),
              title: 'No recurring schedules yet',
              message: 'Create a repeating schedule to organize your regular study and focus sessions.',
              actionLabel: 'Create Recurring Schedule',
              onAction: () => context.push('/schedules/new/recurring'),
            );
          }

          final now = DateTime.now();

          return RefreshIndicator(
            onRefresh: () =>
                ref.read(recurringAgendaControllerProvider.notifier).refresh(),
            child: ListView(
              key: const Key('agenda_occurrences_list'),
              padding: const EdgeInsets.only(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                top: AppSpacing.md,
                bottom: AppSpacing.xxl * 2,
              ),
              children: [
                // Header section
                _AgendaHeader(totalCount: schedules.length),
                const SizedBox(height: AppSpacing.md),

                // Metrics Summary Card
                _AgendaSummaryCard(schedules: schedules, now: now),
                const SizedBox(height: AppSpacing.lg),

                // Section Label
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ACTIVE SCHEDULES (${schedules.length})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // List of recurring schedule cards
                ...schedules.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _RecurringScheduleCard(item: item, now: now),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Responsive header displaying title and dynamic subtitle.
class _AgendaHeader extends StatelessWidget {
  final int totalCount;

  const _AgendaHeader({required this.totalCount});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recurring Schedules',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Your repeating study and focus schedule',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

/// Summary card displaying verified metrics calculated from real recurring schedules.
class _AgendaSummaryCard extends StatelessWidget {
  final List<RecurringScheduleItem> schedules;
  final DateTime now;

  const _AgendaSummaryCard({required this.schedules, required this.now});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final totalCount = schedules.length;
    final activeCount = schedules.where((s) => s.status == 'ACTIVE').length;
    final todayCount = schedules
        .where((s) => s.recurrenceDays.contains(now.weekday))
        .length;

    // Find the earliest upcoming session
    DateTime? nextSession;
    for (final s in schedules) {
      if (s.nextOccurrence != null) {
        if (nextSession == null || s.nextOccurrence!.isBefore(nextSession)) {
          nextSession = s.nextOccurrence;
        }
      }
    }

    return AppCard(
      key: const Key('agenda_summary_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.repeat, size: 18, color: colorScheme.primary),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Schedule Summary',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              _MetricItem(label: 'Total', value: '$totalCount'),
              _MetricItem(label: 'Active', value: '$activeCount'),
              _MetricItem(label: 'Today', value: '$todayCount'),
            ],
          ),
          if (nextSession != null) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.timelapse_outlined,
                  size: 14,
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Next session: ${_formatNextSession(nextSession, now)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface.withValues(alpha: 0.8),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  final String label;
  final String value;

  const _MetricItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 13,
            color: colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

/// Clean, responsive recurring schedule card adhering to OKOA SEM visual standards.
class _RecurringScheduleCard extends StatelessWidget {
  final RecurringScheduleItem item;
  final DateTime now;

  const _RecurringScheduleCard({required this.item, required this.now});

  StatusType _mapStatus(String status) {
    return switch (status.toUpperCase()) {
      'ACTIVE' => StatusType.active,
      'PAUSED' => StatusType.warning,
      'COMPLETED' => StatusType.completed,
      _ => StatusType.unknown,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final nextSessionText = item.nextOccurrence != null
        ? _formatNextSession(item.nextOccurrence!, now)
        : null;

    final timeString = '${item.startTime} – ${item.endTime}';

    return AppCard(
      key: Key('schedule_occurrence_card_${item.id}'),
      onTap: () => context.push('/schedule/${item.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Title, Icon, Status Indicator
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.repeat, size: 20, color: colorScheme.primary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.description != null &&
                        item.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.description!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusIndicator(
                label: item.status,
                status: _mapStatus(item.status),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Repeat Days Chips (Wrap layout guarantees no overflow on small screens)
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: item.recurrenceDays
                .map((day) => _DayChip(day: day, isToday: day == now.weekday))
                .toList(),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Timing Row
          Row(
            children: [
              const Icon(
                Icons.access_time_outlined,
                size: 14,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                timeString,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              if (item.taskType != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    item.taskType!.name.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),

          // Next Session Text if present
          if (nextSessionText != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(
                  Icons.timelapse_outlined,
                  size: 14,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Next session: $nextSessionText',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.primary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.xs),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact Day chip representing a day of week in recurrence rules.
class _DayChip extends StatelessWidget {
  final int day;
  final bool isToday;

  const _DayChip({required this.day, this.isToday = false});

  static const _dayNames = {
    1: 'MON',
    2: 'TUE',
    3: 'WED',
    4: 'THU',
    5: 'FRI',
    6: 'SAT',
    7: 'SUN',
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = _dayNames[day] ?? 'D$day';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isToday
            ? colorScheme.primary.withValues(alpha: 0.22)
            : colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isToday
              ? colorScheme.primary
              : colorScheme.primary.withValues(alpha: 0.3),
          width: isToday ? 1.2 : 0.8,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
          color: colorScheme.primary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

String _formatNextSession(DateTime nextOcc, DateTime now) {
  final hour = nextOcc.hour;
  final minute = nextOcc.minute.toString().padLeft(2, '0');
  final period = hour >= 12 ? 'PM' : 'AM';
  final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
  final timeStr = '$displayHour:$minute $period';

  final today = DateTime(now.year, now.month, now.day);
  final sessionDay = DateTime(nextOcc.year, nextOcc.month, nextOcc.day);
  final diffDays = sessionDay.difference(today).inDays;

  if (diffDays == 0) {
    if (now.isAfter(nextOcc)) {
      return 'Active now';
    }
    return 'Today, $timeStr';
  } else if (diffDays == 1) {
    return 'Tomorrow, $timeStr';
  } else {
    const dayNames = {
      1: 'Monday',
      2: 'Tuesday',
      3: 'Wednesday',
      4: 'Thursday',
      5: 'Friday',
      6: 'Saturday',
      7: 'Sunday',
    };
    final dayName = dayNames[nextOcc.weekday] ?? 'Day ${nextOcc.weekday}';
    return '$dayName, $timeStr';
  }
}
