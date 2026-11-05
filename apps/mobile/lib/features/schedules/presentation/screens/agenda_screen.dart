import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../domain/entities/schedule_occurrence_entity.dart';
import '../controllers/agenda_controller.dart';

/// Screen displaying the upcoming 7-day schedule agenda with direct navigation
/// to detailed occurrence views and session creation.
class AgendaScreen extends ConsumerWidget {
  const AgendaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agendaAsync = ref.watch(agendaControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Upcoming Agenda'),
        actions: [
          IconButton(
            key: const Key('open_one_time_schedule_button'),
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Schedule One-Time',
            onPressed: () => context.push('/schedules/new/one-time'),
          ),
          IconButton(
            key: const Key('open_recurring_schedule_button'),
            icon: const Icon(Icons.repeat_outlined),
            tooltip: 'Schedule Recurring',
            onPressed: () => context.push('/schedules/new/recurring'),
          ),
          IconButton(
            key: const Key('refresh_agenda_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Agenda',
            onPressed: () =>
                ref.read(agendaControllerProvider.notifier).refresh(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'agenda_schedule_session_fab',
        key: const Key('schedule_session_fab'),
        onPressed: () => _showScheduleTypeDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Schedule Session'),
      ),
      body: agendaAsync.when(
        loading: () =>
            const AppLoadingState(message: 'Loading upcoming agenda...'),
        error: (error, _) => AppErrorState(
          errorMessage: error.toString(),
          onRetry: () => ref.read(agendaControllerProvider.notifier).refresh(),
        ),
        data: (occurrences) {
          if (occurrences.isEmpty) {
            return AppEmptyState(
              key: const Key('agenda_empty_state'),
              title: 'No Upcoming Sessions',
              message:
                  'You have no scheduled focus sessions in the next 7 days.',
              actionLabel: 'Schedule Session',
              onAction: () => context.push('/schedules/new/one-time'),
            );
          }

          return ListView.separated(
            key: const Key('agenda_occurrences_list'),
            padding: AppSpacing.paddingLg,
            itemCount: occurrences.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              return _OccurrenceListItem(occurrence: occurrences[index]);
            },
          );
        },
      ),
    );
  }

  void _showScheduleTypeDialog(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: AppSpacing.paddingLg,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Create Schedule',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  leading: const Icon(
                    Icons.calendar_today,
                    color: AppColors.accent,
                  ),
                  title: const Text('One-Time Session'),
                  subtitle: const Text(
                    'Schedule a single dedicated enforcement session',
                  ),
                  onTap: () {
                    Navigator.of(bottomSheetContext).pop();
                    context.push('/schedules/new/one-time');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.repeat, color: AppColors.accent),
                  title: const Text('Recurring Schedule'),
                  subtitle: const Text('Repeat weekly on specified days'),
                  onTap: () {
                    Navigator.of(bottomSheetContext).pop();
                    context.push('/schedules/new/recurring');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OccurrenceListItem extends ConsumerWidget {
  final ScheduleOccurrenceEntity occurrence;

  const _OccurrenceListItem({required this.occurrence});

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

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskAsync = ref.watch(taskForTemplateProvider(occurrence.templateId));
    final templateAsync = ref.watch(
      templateByIdProvider(occurrence.templateId),
    );

    final dateFormatted = occurrence.scheduledDate
        .toLocal()
        .toString()
        .split(' ')
        .first;

    final timeString =
        (occurrence.actualStartTime != null && occurrence.actualEndTime != null)
        ? '${_formatTime(occurrence.actualStartTime!)} - ${_formatTime(occurrence.actualEndTime!)}'
        : templateAsync.value != null
        ? '${templateAsync.value!.startTime} - ${templateAsync.value!.endTime}'
        : 'Scheduled Time';

    return AppCard(
      key: Key('schedule_occurrence_card_${occurrence.id}'),
      onTap: () => context.push('/schedule/${occurrence.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.event_outlined,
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
                  taskAsync.value?.title ?? 'Loading task...',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dateFormatted,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Icon(
                      Icons.schedule_outlined,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      timeString,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                StatusIndicator(
                  label: occurrence.status.toUpperCase(),
                  status: _mapStatus(occurrence.status),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
