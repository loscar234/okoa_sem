import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../controllers/agenda_controller.dart';

/// Screen displaying the complete details of a specific schedule occurrence,
/// including its parent task, timing specifications, and recurrence pattern.
class ScheduleDetailScreen extends ConsumerWidget {
  final String occurrenceId;

  const ScheduleDetailScreen({super.key, required this.occurrenceId});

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

  String _formatWeekdays(List<int> rules) {
    if (rules.isEmpty) return 'None (One-time)';
    const dayNames = {
      1: 'Monday',
      2: 'Tuesday',
      3: 'Wednesday',
      4: 'Thursday',
      5: 'Friday',
      6: 'Saturday',
      7: 'Sunday',
    };
    final sorted = List<int>.from(rules)..sort();
    return sorted.map((d) => dayNames[d] ?? 'Day $d').join(', ');
  }

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final occurrenceAsync = ref.watch(occurrenceByIdProvider(occurrenceId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Schedule Details'),
        actions: [
          IconButton(
            key: const Key('refresh_schedule_detail_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => ref.refresh(occurrenceByIdProvider(occurrenceId)),
          ),
        ],
      ),
      body: occurrenceAsync.when(
        loading: () =>
            const AppLoadingState(message: 'Loading schedule details...'),
        error: (error, _) => AppErrorState(
          errorMessage: 'Failed to load schedule occurrence: $error',
          onRetry: () => ref.refresh(occurrenceByIdProvider(occurrenceId)),
        ),
        data: (occurrence) {
          if (occurrence == null) {
            return AppErrorState(
              errorMessage: 'Schedule occurrence not found.',
              onRetry: () => ref.refresh(occurrenceByIdProvider(occurrenceId)),
            );
          }

          final templateAsync = ref.watch(
            templateByIdProvider(occurrence.templateId),
          );
          final taskAsync = ref.watch(
            taskForTemplateProvider(occurrence.templateId),
          );

          final template = templateAsync.value;
          final task = taskAsync.value;

          final dateFormatted = occurrence.scheduledDate
              .toLocal()
              .toString()
              .split(' ')
              .first;

          final timeWindow =
              (occurrence.actualStartTime != null &&
                  occurrence.actualEndTime != null)
              ? '${_formatTime(occurrence.actualStartTime!)} - ${_formatTime(occurrence.actualEndTime!)}'
              : template != null
              ? '${template.startTime} - ${template.endTime}'
              : 'Time not specified';

          return SingleChildScrollView(
            padding: AppSpacing.paddingLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Task Card
                AppCard(
                  key: const Key('detail_task_card'),
                  padding: AppSpacing.paddingMd,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeading(title: 'Associated Task'),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        task?.title ?? 'Loading task...',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (task?.description.isNotEmpty ?? false) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          task!.description,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      if (task != null)
                        StatusIndicator(
                          label: 'TYPE: ${task.taskType.name.toUpperCase()}',
                          status: StatusType.active,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Timing & Recurrence Card
                AppCard(
                  key: const Key('detail_timing_card'),
                  padding: AppSpacing.paddingMd,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeading(
                        title: 'Timing & Execution',
                        trailing: StatusIndicator(
                          label: occurrence.status.toUpperCase(),
                          status: _mapStatus(occurrence.status),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _DetailRow(
                        label: 'Scheduled Date',
                        value: dateFormatted,
                        icon: Icons.calendar_today_outlined,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _DetailRow(
                        label: 'Time Window',
                        value: timeWindow,
                        icon: Icons.access_time_outlined,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _DetailRow(
                        label: 'Recurrence Pattern',
                        value: template != null
                            ? _formatWeekdays(template.recurrenceRules)
                            : 'Loading...',
                        icon: Icons.repeat_outlined,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _DetailRow(
                        label: 'Timezone Policy',
                        value: template?.timezonePolicy ?? 'Local',
                        icon: Icons.public_outlined,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                if (occurrence.status.toLowerCase() == 'pending' ||
                    occurrence.status.toLowerCase() == 'active') ...[
                  AppButton.primary(
                    key: const Key('open_paid_resolution_button'),
                    label: 'Resolve with M-Pesa (KES 20)',
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    onPressed: () => context.push('/payments/${occurrence.id}'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Technical Identifiers Card
                AppCard(
                  key: const Key('detail_identifiers_card'),
                  padding: AppSpacing.paddingMd,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeading(title: 'System Metadata'),
                      const SizedBox(height: AppSpacing.sm),
                      _DetailRow(
                        label: 'Occurrence ID',
                        value: occurrence.id,
                        icon: Icons.tag,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _DetailRow(
                        label: 'Template ID',
                        value: occurrence.templateId,
                        icon: Icons.bookmark_border,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                if (task != null)
                  AppButton.secondary(
                    key: const Key('edit_associated_task_button'),
                    label: 'View / Edit Task',
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => context.push('/tasks/edit/${task.id}'),
                  ),
                const SizedBox(height: AppSpacing.sm),
                AppButton.primary(
                  key: const Key('back_to_agenda_button'),
                  label: 'Back to Agenda',
                  onPressed: () => context.pop(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _DetailRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}
