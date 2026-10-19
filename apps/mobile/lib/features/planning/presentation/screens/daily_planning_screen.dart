import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failures.dart';
import '../../../../shared/layout/keyboard_dismiss_wrapper.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/presentation/controllers/agenda_controller.dart';
import '../../domain/entities/planning_status.dart';
import '../controllers/daily_plan_controller.dart';

/// Screen allowing the student to review, adjust, and explicitly confirm
/// tomorrow's daily plan before the configured planning deadline cutoff.
class DailyPlanningScreen extends ConsumerWidget {
  final DateTime? targetDate;

  const DailyPlanningScreen({super.key, this.targetDate});

  DateTime get _effectiveTargetDate {
    if (targetDate != null) {
      return DateTime(targetDate!.year, targetDate!.month, targetDate!.day);
    }
    final now = DateTime.now();
    final tomorrow = now.add(const Duration(days: 1));
    return DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
  }

  static String formatDate(DateTime date) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final dayName = days[date.weekday - 1];
    final monthName = months[date.month - 1];
    return '$dayName, $monthName ${date.day}, ${date.year}';
  }

  static String formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  StatusType _mapStatusToType(PlanningStatus status) {
    return switch (status) {
      PlanningStatus.planningOpen => StatusType.pending,
      PlanningStatus.planComplete => StatusType.completed,
      PlanningStatus.locked => StatusType.error,
      PlanningStatus.recoveryRequired => StatusType.warning,
      PlanningStatus.notConfigured => StatusType.unavailable,
    };
  }

  String _mapStatusToLabel(PlanningStatus status) {
    return switch (status) {
      PlanningStatus.planningOpen => 'PLANNING OPEN',
      PlanningStatus.planComplete => 'PLAN COMPLETE',
      PlanningStatus.locked => 'PLAN LOCKED',
      PlanningStatus.recoveryRequired => 'RECOVERY REQUIRED',
      PlanningStatus.notConfigured => 'NOT CONFIGURED',
    };
  }

  String _mapStatusToDescription(PlanningStatus status) {
    return switch (status) {
      PlanningStatus.planningOpen => 'Planning is open. Build your study schedule and confirm before the deadline.',
      PlanningStatus.planComplete => 'Plan confirmed! Your study schedule is locked in and ready for tomorrow.',
      PlanningStatus.locked => 'The daily planning deadline has passed. Planning is locked for tomorrow.',
      PlanningStatus.recoveryRequired => 'A timezone or clock discrepancy was detected. Please verify your system settings and re-check.',
      PlanningStatus.notConfigured => 'No daily planning deadline configured. Set a deadline in Settings to enable automated enforcement.',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveDate = _effectiveTargetDate;
    final planAsync = ref.watch(dailyPlanControllerProvider(effectiveDate));

    return Scaffold(
      appBar: AppBar(
        title: const Text("Tomorrow's Daily Plan"),
        actions: [
          IconButton(
            key: const Key('refresh_planning_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Plan',
            onPressed: () => ref
                .read(dailyPlanControllerProvider(effectiveDate).notifier)
                .refresh(),
          ),
        ],
      ),
      body: planAsync.when(
        loading: () =>
            const AppLoadingState(message: "Loading tomorrow's plan..."),
        error: (error, _) => AppErrorState(
          errorMessage: error.toString(),
          onRetry: () => ref
              .read(dailyPlanControllerProvider(effectiveDate).notifier)
              .refresh(),
        ),
        data: (plan) {
          final isConfirmDisabled =
              plan.isLocked ||
              plan.isComplete ||
              plan.status == PlanningStatus.recoveryRequired ||
              plan.occurrences.isEmpty;

          return KeyboardDismissWrapper(
            child: ResponsiveLayout(
              padding: AppSpacing.paddingLg,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Status Banner
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Planning Status',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              StatusIndicator(
                                label: _mapStatusToLabel(plan.status),
                                status: _mapStatusToType(plan.status),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _mapStatusToDescription(plan.status),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Deadline Information Card
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionHeading(
                            title: 'Schedule Target & Deadline',
                            description: 'Cutoff time for finalizing tomorrow’s enforcement plan.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: AppColors.accent,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  formatDate(plan.targetDate),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              const Icon(
                                Icons.timer_outlined,
                                size: 18,
                                color: AppColors.accent,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  plan.status == PlanningStatus.notConfigured
                                      ? 'No deadline configured'
                                      : 'Cutoff: ${formatTime(plan.deadline)} (${plan.deadline.year == plan.targetDate.year && plan.deadline.month == plan.targetDate.month && plan.deadline.day == plan.targetDate.day ? 'Same day' : 'Day prior'})',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (plan.completionRecordedAt != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                const Icon(
                                  Icons.check_circle,
                                  size: 18,
                                  color: AppColors.success,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  'Confirmed at: ${formatTime(plan.completionRecordedAt!)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Sessions List Section
                    SectionHeading(
                      title: 'Scheduled Sessions (${plan.occurrenceCount})',
                      trailing: plan.canEdit
                          ? IconButton(
                              key: const Key('add_session_button'),
                              icon: const Icon(
                                Icons.add,
                                color: AppColors.accent,
                              ),
                              tooltip: 'Add Session',
                              onPressed: () =>
                                  context.push('/schedules/new/one-time'),
                            )
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    if (plan.occurrences.isEmpty)
                      AppEmptyState(
                        key: const Key('planning_empty_state'),
                        title: 'No Sessions Scheduled',
                        message: 'You must schedule at least one focus session for tomorrow before confirming your plan.',
                        actionLabel: plan.canEdit ? 'Add Session' : null,
                        onAction: plan.canEdit
                            ? () => context.push('/schedules/new/one-time')
                            : null,
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: plan.occurrences.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          return _PlanOccurrenceItem(
                            occurrence: plan.occurrences[index],
                          );
                        },
                      ),
                    const SizedBox(height: AppSpacing.xl),

                    // Recovery Action Button (Timezone Anomaly)
                    if (plan.status == PlanningStatus.recoveryRequired) ...[
                      AppButton.secondary(
                        key: const Key('recheck_timezone_button'),
                        label: 'Re-check Timezone',
                        icon: const Icon(Icons.sync, size: 18),
                        onPressed: () => ref
                            .read(
                              dailyPlanControllerProvider(effectiveDate)
                                  .notifier,
                            )
                            .reconcileState(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Confirm Plan Primary Button
                    AppButton.primary(
                      key: const Key('confirm_plan_button'),
                      label: plan.isComplete
                          ? 'Plan Confirmed'
                          : 'Confirm Plan',
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      isDisabled: isConfirmDisabled,
                      onPressed: () async {
                        try {
                          await ref
                              .read(
                                dailyPlanControllerProvider(effectiveDate)
                                    .notifier,
                              )
                              .markPlanComplete();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..clearSnackBars()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text('Plan confirmed successfully!'),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                          }
                        } on ValidationFailure catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..clearSnackBars()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(e.message),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..clearSnackBars()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text('Error confirming plan: $e'),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PlanOccurrenceItem extends ConsumerWidget {
  final ScheduleOccurrenceEntity occurrence;

  const _PlanOccurrenceItem({required this.occurrence});

  StatusType _mapOccurrenceStatus(String status) {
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

    final timeString =
        (occurrence.actualStartTime != null && occurrence.actualEndTime != null)
        ? '${_formatTime(occurrence.actualStartTime!)} - ${_formatTime(occurrence.actualEndTime!)}'
        : templateAsync.value != null
        ? '${templateAsync.value!.startTime} - ${templateAsync.value!.endTime}'
        : 'Scheduled Session';

    return AppCard(
      key: Key('plan_occurrence_card_${occurrence.id}'),
      onTap: () => context.push('/schedule/${occurrence.id}'),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.schedule,
              size: 22,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  taskAsync.value?.title ?? 'Scheduled Session',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  timeString,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                StatusIndicator(
                  label: occurrence.status.toUpperCase(),
                  status: _mapOccurrenceStatus(occurrence.status),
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
