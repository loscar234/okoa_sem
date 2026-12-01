import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/utilities/task_duration_validator.dart';
import '../../../../shared/layout/keyboard_dismiss_wrapper.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../../../shared/widgets/weekday_selector.dart';
import '../../../tasks/presentation/controllers/task_list_controller.dart';
import '../controllers/schedule_form_controller.dart';

/// Screen allowing the user to configure and persist a weekly recurring schedule template.
class RecurringScheduleScreen extends ConsumerStatefulWidget {
  final String? preselectedTaskId;

  const RecurringScheduleScreen({super.key, this.preselectedTaskId});

  @override
  ConsumerState<RecurringScheduleScreen> createState() =>
      _RecurringScheduleScreenState();
}

class _RecurringScheduleScreenState
    extends ConsumerState<RecurringScheduleScreen> {
  String? _selectedTaskId;
  List<int> _selectedDays = [];
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 10, minute: 0);
  String _timezonePolicy = 'UTC';

  @override
  void initState() {
    super.initState();
    _selectedTaskId = widget.preselectedTaskId;
    final localTz = DateTime.now().timeZoneName;
    if (localTz.isNotEmpty) {
      _timezonePolicy = localTz;
    }
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String? get _scheduleDurationError =>
      TaskDurationValidator.validateScheduleDuration(
        _formatTimeOfDay(_startTime),
        _formatTimeOfDay(_endTime),
      );

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked != null) {
      setState(() => _endTime = picked);
    }
  }

  Future<void> _submitSchedule() async {
    if (_selectedTaskId == null || _selectedTaskId!.trim().isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please select a task to schedule.'),
            backgroundColor: AppColors.error,
          ),
        );
      return;
    }

    if (_selectedDays.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please select at least one day for recurrence.'),
            backgroundColor: AppColors.error,
          ),
        );
      return;
    }

    try {
      await ref
          .read(scheduleFormControllerProvider.notifier)
          .submitRecurringSchedule(
            taskId: _selectedTaskId!,
            startTime: _startTime,
            endTime: _endTime,
            recurrenceDays: _selectedDays,
            timezonePolicy: _timezonePolicy,
          );

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Recurring schedule saved successfully.'),
              backgroundColor: AppColors.success,
            ),
          );
        context.pop();
      }
    } on Failure catch (e) {
      if (mounted) {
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
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text('Error saving recurring schedule: $e'),
              backgroundColor: AppColors.error,
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final taskListAsync = ref.watch(taskListControllerProvider);
    final formState = ref.watch(scheduleFormControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Recurring Session')),
      body: KeyboardDismissWrapper(
        child: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeading(
                        title: 'Select Task',
                        description: 'Choose the study task for this recurring schedule.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      taskListAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (err, _) => Text(
                          'Error loading tasks: $err',
                          style: const TextStyle(color: AppColors.error),
                        ),
                        data: (tasks) {
                          final activeTasks = tasks
                              .where((t) => !t.isArchived)
                              .toList();

                          if (activeTasks.isEmpty) {
                            return const Text(
                              'No active tasks available. Please create a task first.',
                              style: TextStyle(color: AppColors.warning),
                            );
                          }

                          return DropdownButtonFormField<String>(
                            key: const Key('recurring_schedule_task_dropdown'),
                            initialValue: _selectedTaskId,
                            isExpanded: true,
                            dropdownColor: AppColors.surfaceElevated,
                            decoration: InputDecoration(
                              labelText: 'Task *',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            items: activeTasks.map((t) {
                              return DropdownMenuItem<String>(
                                value: t.id,
                                child: Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() => _selectedTaskId = val);
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeading(
                        title: 'Weekly Recurrence',
                        description:
                            'Select the days of the week this session repeats.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      WeekdaySelector(
                        selectedDays: _selectedDays,
                        onChanged: (days) {
                          setState(() => _selectedDays = days);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeading(
                        title: 'Active Time Window',
                        description: 'Define when the recurring session will begin and conclude each selected day.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              key: const Key(
                                'select_recurring_start_time_button',
                              ),
                              onTap: _pickStartTime,
                              borderRadius: BorderRadius.circular(8),
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText: 'Start Time',
                                  prefixIcon: const Icon(Icons.access_time),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(_formatTimeOfDay(_startTime)),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: InkWell(
                              key: const Key(
                                'select_recurring_end_time_button',
                              ),
                              onTap: _pickEndTime,
                              borderRadius: BorderRadius.circular(8),
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText: 'End Time',
                                  prefixIcon: const Icon(Icons.access_time),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(_formatTimeOfDay(_endTime)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Timezone Policy: $_timezonePolicy',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        'Minimum schedule duration: 30 minutes',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_scheduleDurationError != null)
                        const Text(
                          'Schedule duration is too short. The minimum allowed duration is 30 minutes.',
                          key: Key('recurring_schedule_duration_error'),
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.error,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton.primary(
                  key: const Key('submit_recurring_schedule_button'),
                  label: 'Save Recurring Schedule',
                  icon: const Icon(Icons.check, size: 18),
                  isLoading: formState.isLoading,
                  onPressed: _scheduleDurationError == null
                      ? _submitSchedule
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
