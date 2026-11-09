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

/// Screen displaying the complete details of a specific schedule occurrence or template,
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
    final templateDirectAsync = ref.watch(templateByIdProvider(occurrenceId));

    // Handle loading state
    if (occurrenceAsync.isLoading && templateDirectAsync.isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Schedule Details')),
        body: const AppLoadingState(message: 'Loading schedule details...'),
      );
    }

    final occurrence = occurrenceAsync.value;
    final directTemplate = templateDirectAsync.value;

    // Both not found or error
    if (occurrence == null && directTemplate == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Schedule Details'),
          actions: [
            IconButton(
              key: const Key('refresh_schedule_detail_button'),
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
              onPressed: () {
                ref.invalidate(occurrenceByIdProvider(occurrenceId));
                ref.invalidate(templateByIdProvider(occurrenceId));
              },
            ),
          ],
        ),
        body: AppErrorState(
          errorMessage: 'Schedule occurrence not found.',
          onRetry: () {
            ref.invalidate(occurrenceByIdProvider(occurrenceId));
            ref.invalidate(templateByIdProvider(occurrenceId));
          },
        ),
      );
    }

    // Render occurrence view if occurrence exists
    if (occurrence != null) {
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

      return Scaffold(
        appBar: AppBar(
          title: const Text('Schedule Details'),
          actions: [
            IconButton(
              key: const Key('refresh_schedule_detail_button'),
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
              onPressed: () =>
                  ref.invalidate(occurrenceByIdProvider(occurrenceId)),
            ),
          ],
        ),
        body: SingleChildScrollView(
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
                      task?.title ??
                          (template?.name.isNotEmpty == true
                              ? template!.name
                              : 'Task unavailable'),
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
        ),
      );
    }

    // Direct recurring template view
    final template = directTemplate!;
    final taskAsync = ref.watch(taskForTemplateProvider(template.id));
    final task = taskAsync.value;
    final status = (task != null && task.isArchived) ? 'PAUSED' : 'ACTIVE';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recurring Schedule Details'),
        actions: [
          IconButton(
            key: const Key('refresh_schedule_detail_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(templateByIdProvider(occurrenceId)),
          ),
        ],
      ),
      body: SingleChildScrollView(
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
                    task?.title ??
                        (template.name.isNotEmpty
                            ? template.name
                            : 'Task unavailable'),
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
                    title: 'Timing & Recurrence',
                    trailing: StatusIndicator(
                      label: status,
                      status: status == 'ACTIVE'
                          ? StatusType.active
                          : StatusType.warning,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _DetailRow(
                    label: 'Time Window',
                    value: '${template.startTime} - ${template.endTime}',
                    icon: Icons.access_time_outlined,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _DetailRow(
                    label: 'Recurrence Pattern',
                    value: _formatWeekdays(template.recurrenceRules),
                    icon: Icons.repeat_outlined,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _DetailRow(
                    label: 'Timezone Policy',
                    value: template.timezonePolicy.isNotEmpty
                        ? template.timezonePolicy
                        : 'Local',
                    icon: Icons.public_outlined,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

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
                    label: 'Template ID',
                    value: template.id,
                    icon: Icons.bookmark_border,
                  ),
                  if (template.taskId.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    _DetailRow(
                      label: 'Task ID',
                      value: template.taskId,
                      icon: Icons.task_alt,
                    ),
                  ],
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
