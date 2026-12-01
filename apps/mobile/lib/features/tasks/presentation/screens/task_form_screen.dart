import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/validators/task_duration_validator.dart';
import '../../../../shared/layout/keyboard_dismiss_wrapper.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../../enforcement/presentation/widgets/app_selector_widget.dart';
import '../../../enforcement/presentation/controllers/lockdown_controller.dart';
import '../../../movement/domain/entities/movement_task_configuration.dart';
import '../../../movement/domain/services/movement_distance_calculator.dart';
import '../../domain/entities/task_entity.dart';
import '../controllers/task_list_controller.dart';

/// Screen for creating a new task or editing an existing task.
class TaskFormScreen extends ConsumerStatefulWidget {
  final String? taskId;
  final String? templateId;

  const TaskFormScreen({super.key, this.taskId, this.templateId});

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _durationController = TextEditingController();
  final _targetStepsController = TextEditingController();

  TaskType _selectedType = TaskType.time;
  TimeOfDay? _selectedStartTime = const TimeOfDay(hour: 9, minute: 0);
  bool _enforceWithTime = false;
  Set<String> _restrictedApps = {};
  Set<String> _permittedApps = {};

  bool _isLoading = false;
  bool _isSaving = false;
  String? _requirementErrorMessage;
  String? _durationErrorMessage;
  TaskEntity? _existingTask;

  @override
  void initState() {
    super.initState();
    if (widget.taskId != null) {
      _loadExistingTask();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _durationController.dispose();
    _targetStepsController.dispose();
    super.dispose();
  }

  TimeOfDay? _parseTimeString(String? timeStr) {
    if (timeStr == null || timeStr.trim().isEmpty) return null;
    final clean = timeStr.trim();
    final isPm = clean.toUpperCase().contains('PM');
    final isAm = clean.toUpperCase().contains('AM');
    final stripped = clean.replaceAll(RegExp(r'[a-zA-Z\s]'), '');
    final parts = stripped.split(':');
    if (parts.length >= 2) {
      int hour = int.tryParse(parts[0]) ?? 0;
      final minute = int.tryParse(parts[1]) ?? 0;
      if (isPm && hour < 12) hour += 12;
      if (isAm && hour == 12) hour = 0;
      return TimeOfDay(hour: hour, minute: minute);
    }
    return null;
  }

  String _formatTimeOfDay12(TimeOfDay time) {
    final period = time.period == DayPeriod.pm ? 'PM' : 'AM';
    final hourOfPeriod = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final hourStr = hourOfPeriod.toString().padLeft(2, '0');
    final minuteStr = time.minute.toString().padLeft(2, '0');
    return '$hourStr:$minuteStr $period';
  }

  String _formatTimeOfDay24(TimeOfDay time) {
    final hourStr = time.hour.toString().padLeft(2, '0');
    final minuteStr = time.minute.toString().padLeft(2, '0');
    return '$hourStr:$minuteStr';
  }

  String _calculateEndTimeDisplay() {
    if (_selectedStartTime == null) {
      return 'End Time: --:--';
    }
    final duration = int.tryParse(_durationController.text);
    if (duration == null || duration <= 0) {
      return 'End Time: --:--';
    }

    final totalMinutes =
        _selectedStartTime!.hour * 60 + _selectedStartTime!.minute + duration;
    final endHour = (totalMinutes ~/ 60) % 24;
    final endMinute = totalMinutes % 60;
    final endTime = TimeOfDay(hour: endHour, minute: endMinute);
    return 'End Time: ${_formatTimeOfDay12(endTime)}';
  }

  String _calculateEstimatedDistanceDisplay() {
    final steps = int.tryParse(_targetStepsController.text) ?? 0;
    return 'Estimated Distance: ${MovementDistanceCalculator.formatDistanceKm(steps)}';
  }

  Future<void> _loadExistingTask() async {
    setState(() => _isLoading = true);
    try {
      // First try to look up in loaded tasks state
      final tasks = ref.read(taskListControllerProvider).value;
      TaskEntity? found;
      if (tasks != null) {
        found = tasks.where((t) => t.id == widget.taskId).firstOrNull;
      }

      // If not present in memory, fetch directly from repository
      found ??= await ref
          .read(taskRepositoryProvider)
          .getTaskById(widget.taskId!);

      if (mounted) {
        setState(() {
          _existingTask = found;
          _titleController.text = found!.title;
          _descriptionController.text = found.description;
          _selectedType = found.taskType;
          _restrictedApps = found.restrictedApps.toSet();
          _permittedApps = found.permittedApps.toSet();
          _selectedStartTime = _parseTimeString(found.startTime);
          if (found.durationMinutes != null) {
            _durationController.text = found.durationMinutes.toString();
          }
          if (found.targetSteps != null) {
            _targetStepsController.text = found.targetSteps.toString();
          } else if (found.movementConfig != null) {
            _targetStepsController.text = found.movementConfig!.targetSteps
                .toString();
          }
          _enforceWithTime = found.enforceWithTime;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _hasVisibleTargetStepsField() {
    if (_selectedType == TaskType.movement || _selectedType == TaskType.time) {
      return true;
    }
    return _existingTask?.taskType == TaskType.application &&
        ((_existingTask?.targetSteps ?? 0) > 0 ||
            (_existingTask?.movementConfig?.targetSteps ?? 0) > 0);
  }

  int? _parsedPositiveTargetSteps() {
    if (!_hasVisibleTargetStepsField()) {
      return null;
    }
    final parsed = int.tryParse(_targetStepsController.text.trim());
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  /// Whether the currently selected task type requires a minimum duration of 30 minutes.
  bool _requiresDurationValidation() {
    // Time and Application tasks always require duration validation
    if (_selectedType == TaskType.time ||
        _selectedType == TaskType.application) {
      return true;
    }
    // Movement tasks only require duration if enforceWithTime is true
    if (_selectedType == TaskType.movement) {
      return _enforceWithTime;
    }
    return false;
  }

  /// Validates the current duration input and updates the error message state.
  void _validateDuration() {
    final requiresValidation = _requiresDurationValidation();
    if (!requiresValidation) {
      if (_durationErrorMessage != null) {
        setState(() => _durationErrorMessage = null);
      }
      return;
    }

    final duration = int.tryParse(_durationController.text.trim());
    if (duration == null ||
        duration < TaskDurationValidator.minDurationMinutes) {
      if (_durationErrorMessage != TaskDurationValidator.errorMessage) {
        setState(
          () => _durationErrorMessage = TaskDurationValidator.errorMessage,
        );
      }
    } else {
      if (_durationErrorMessage != null) {
        setState(() => _durationErrorMessage = null);
      }
    }
  }

  List<String> _cleanedRestrictedApps() =>
      _restrictedApps.where((pkg) => pkg.trim().isNotEmpty).toList();

  void _clearRequirementErrorIfSatisfied() {
    if (_requirementErrorMessage == null) return;
    final hasValid = TaskEntity.hasValidRequirements(
      restrictedApps: _cleanedRestrictedApps(),
      targetSteps: _parsedPositiveTargetSteps(),
    );
    if (hasValid) {
      _requirementErrorMessage = null;
    }
  }

  Future<void> _saveTask() async {
    final title = _titleController.text;
    final description = _descriptionController.text;
    final restrictedApps = _cleanedRestrictedApps();
    final permittedApps = _permittedApps
        .where((pkg) => pkg.trim().isNotEmpty)
        .toList();
    final targetSteps = _parsedPositiveTargetSteps();

    if (title.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Task title cannot be empty.'),
              backgroundColor: AppColors.error,
            ),
          );
      }
      return;
    }

    if (!TaskEntity.hasValidRequirements(
      restrictedApps: restrictedApps,
      targetSteps: targetSteps,
    )) {
      if (mounted) {
        setState(() {
          _requirementErrorMessage = TaskEntity.missingRequirementMessage;
        });
      }
      return;
    }

    // Validate duration for time-based tasks
    if (_requiresDurationValidation()) {
      final durationMinutes = int.tryParse(_durationController.text.trim());
      if (durationMinutes == null ||
          durationMinutes < TaskDurationValidator.minDurationMinutes) {
        if (mounted) {
          setState(() {
            _durationErrorMessage = TaskDurationValidator.errorMessage;
          });
        }
        return;
      }
    }

    setState(() {
      _requirementErrorMessage = null;
      _isSaving = true;
    });
    try {
      String? startTime;
      int? durationMinutes;
      bool enforceWithTime = false;
      MovementTaskConfiguration? movementConfig;

      if (_selectedType == TaskType.time ||
          _selectedType == TaskType.application) {
        startTime = _selectedStartTime != null
            ? _formatTimeOfDay24(_selectedStartTime!)
            : null;
        durationMinutes = int.tryParse(_durationController.text);
        if (targetSteps != null) {
          movementConfig = MovementTaskConfiguration(
            targetSteps: targetSteps,
            minimumQualifyingDurationMinutes: durationMinutes ?? 0,
          );
        }
      } else if (_selectedType == TaskType.movement) {
        enforceWithTime = _enforceWithTime;
        if (_enforceWithTime) {
          startTime = _selectedStartTime != null
              ? _formatTimeOfDay24(_selectedStartTime!)
              : null;
          durationMinutes = int.tryParse(_durationController.text);
        }
        if (targetSteps != null) {
          movementConfig = MovementTaskConfiguration(
            targetSteps: targetSteps,
            minimumQualifyingDurationMinutes: _enforceWithTime
                ? (durationMinutes ?? 0)
                : 0,
          );
        }
      }

      final wasLocked = ref.read(lockdownControllerProvider).value ?? false;

      if (_existingTask != null) {
        final updated = _existingTask!.copyWith(
          title: title,
          description: description,
          taskType: _selectedType,
          restrictedApps: restrictedApps,
          permittedApps: permittedApps,
          movementConfig: movementConfig,
          clearMovementRequirement:
              movementConfig == null && targetSteps == null,
          startTime: startTime,
          durationMinutes: durationMinutes,
          targetSteps: targetSteps,
          enforceWithTime: enforceWithTime,
        );
        await ref.read(taskListControllerProvider.notifier).updateTask(updated);
      } else {
        await ref
            .read(taskListControllerProvider.notifier)
            .addTask(
              title,
              description,
              _selectedType,
              templateId: widget.templateId,
              restrictedApps: restrictedApps,
              permittedApps: permittedApps,
              movementConfig: movementConfig,
              startTime: startTime,
              durationMinutes: durationMinutes,
              targetSteps: targetSteps,
              enforceWithTime: enforceWithTime,
            );
      }

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                _existingTask != null
                    ? 'Task updated successfully'
                    : 'Task created successfully',
              ),
              backgroundColor: AppColors.success,
            ),
          );

        // If we were in lockdown mode before saving or still remain locked, route via /home
        // so GoRouter cleanly enters /home (unlocked) or returns to /locked (still unplanned).
        final isLockedNow = ref.read(lockdownControllerProvider).value ?? false;
        if (wasLocked || isLockedNow) {
          context.go('/home');
        } else {
          context.pop(); // Normal back navigation
        }
      }
    } on ValidationFailure catch (e) {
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
              content: Text('Failed to save task: $e'),
              backgroundColor: AppColors.error,
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildTimeEnforcementFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Start Time *',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          key: const Key('task_start_time_selector'),
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: _selectedStartTime ?? TimeOfDay.now(),
            );
            if (picked != null && mounted) {
              setState(() {
                _selectedStartTime = picked;
              });
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time_outlined,
                  size: 20,
                  color: AppColors.accent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    _selectedStartTime != null
                        ? _formatTimeOfDay12(_selectedStartTime!)
                        : 'Select Start Time',
                    style: TextStyle(
                      fontSize: 15,
                      color: _selectedStartTime != null
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          key: const Key('task_duration_input'),
          controller: _durationController,
          keyboardType: TextInputType.number,
          labelText: 'Duration (Minutes) *',
          hintText: 'e.g., 60',
          onChanged: (_) {
            setState(() {});
            _validateDuration();
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          key: const Key('task_end_time_display'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.update_outlined,
                size: 18,
                color: AppColors.info,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  _calculateEndTimeDisplay(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _buildDurationInfoBanner(),
      ],
    );
  }

  /// Builds the informational banner about minimum duration requirement.
  Widget _buildDurationInfoBanner() {
    if (!_requiresDurationValidation()) {
      return const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('task_min_duration_info_banner'),
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.info.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.info.withValues(alpha: 0.4)),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: AppColors.info, size: 20),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                TaskDurationValidator.infoMessage,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTargetStepsFields({required bool isRequired}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          key: const Key('task_target_steps_input'),
          controller: _targetStepsController,
          keyboardType: TextInputType.number,
          labelText: isRequired
              ? 'Target Steps *'
              : 'Movement Goal (Steps - Optional)',
          hintText: 'e.g., 2000',
          onChanged: (_) => setState(_clearRequirementErrorIfSatisfied),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          key: const Key('task_estimated_distance_display'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.straighten_outlined,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  _calculateEstimatedDistanceDisplay(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMovementEnforcementFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        const Divider(color: AppColors.border),
        const SizedBox(height: AppSpacing.sm),
        const SectionHeading(
          title: 'Movement Parameters',
          description: 'Set step targets and optional schedule constraints.',
        ),
        const SizedBox(height: AppSpacing.sm),
        _buildTargetStepsFields(isRequired: true),
        const SizedBox(height: AppSpacing.md),
        SwitchListTile(
          key: const Key('enforce_with_time_toggle'),
          value: _enforceWithTime,
          onChanged: (val) {
            setState(() {
              _enforceWithTime = val;
            });
            _validateDuration();
          },
          title: const Text(
            'Enforce with Time Schedule',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: const Text(
            'Require steps to be completed within a specific scheduled window.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          contentPadding: EdgeInsets.zero,
        ),
        _buildRestrictedAppsFields(
          title: 'Conditionally Restricted Apps (Optional)',
          description: 'Selected apps remain blocked while stationary and unlock only during verified walking.',
        ),
        const SizedBox(height: AppSpacing.md),
        if (_enforceWithTime) ...[
          const SizedBox(height: AppSpacing.xs),
          _buildTimeEnforcementFields(),
        ],
      ],
    );
  }

  Widget _buildRestrictedAppsFields({
    String title = 'Restricted Applications',
    String description =
        'Select installed apps to block during this study session.',
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        const Divider(color: AppColors.border),
        const SizedBox(height: AppSpacing.sm),
        SectionHeading(title: title, description: description),
        const SizedBox(height: AppSpacing.sm),
        if (_restrictedApps.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Text(
              'No applications restricted yet.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          )
        else
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: _restrictedApps.map((pkg) {
              return Chip(
                key: Key('restricted_app_chip_$pkg'),
                label: Text(pkg, style: const TextStyle(fontSize: 12)),
                deleteIcon: const Icon(Icons.close, size: 14),
                onDeleted: () {
                  setState(() {
                    _restrictedApps.remove(pkg);
                    _clearRequirementErrorIfSatisfied();
                  });
                },
              );
            }).toList(),
          ),
        const SizedBox(height: AppSpacing.sm),
        AppButton.secondary(
          key: const Key('select_restricted_apps_button'),
          label: _restrictedApps.isEmpty
              ? 'Select Restricted Apps'
              : 'Edit Restricted Apps (${_restrictedApps.length})',
          icon: const Icon(Icons.apps_outlined, size: 18),
          onPressed: () async {
            final result = await showAppSelectorModal(
              context: context,
              initialSelectedPackages: _restrictedApps,
              title: 'Select Restricted Apps',
            );
            if (result != null && mounted) {
              setState(() {
                _restrictedApps = result;
                _clearRequirementErrorIfSatisfied();
              });
            }
          },
        ),
      ],
    );
  }

  Widget _buildLifecycleLockBanner() {
    if (_existingTask == null || _existingTask!.canEdit) {
      return const SizedBox.shrink();
    }

    final String message;
    final IconData icon;
    if (_existingTask!.isRunning) {
      message = 'This task is actively executing. Editing is disabled while enforcement is active.';
      icon = Icons.play_circle_fill_outlined;
    } else if (_existingTask!.isCompleted) {
      message = 'This task has completed its scheduled duration and is now read-only.';
      icon = Icons.check_circle_outline;
    } else {
      message = 'This task starts in less than 30 minutes. Editing is locked per pre-lockdown security policy.';
      icon = Icons.lock_clock_outlined;
    }

    return Container(
      key: const Key('task_lifecycle_lock_banner'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.warning, size: 24),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequirementValidationBanner(BuildContext context) {
    if (_requirementErrorMessage == null) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accentColor = colorScheme.primary;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('task_requirement_validation_banner'),
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colorScheme.error.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accentColor.withValues(alpha: 0.55)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.rule_folder_outlined, color: accentColor, size: 22),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    TaskEntity.missingRequirementTitle,
                    style: (textTheme.titleSmall ?? const TextStyle()).copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _requirementErrorMessage!,
                    style: (textTheme.bodySmall ?? const TextStyle()).copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the duration validation error banner when duration is below 30 minutes.
  Widget _buildDurationValidationBanner(BuildContext context) {
    if (_durationErrorMessage == null) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final accentColor = colorScheme.primary;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('task_duration_validation_banner'),
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colorScheme.error.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accentColor.withValues(alpha: 0.55)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.schedule, color: accentColor, size: 22),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                _durationErrorMessage!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.taskId != null;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(isEditing ? 'Edit Task' : 'New Task')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit Task' : 'New Task')),
      body: KeyboardDismissWrapper(
        child: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLifecycleLockBanner(),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeading(
                        title: isEditing ? 'Edit Task Details' : 'Task Details',
                        description: 'Define what study or focus session will be scheduled and monitored.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const Key('task_title_input'),
                        controller: _titleController,
                        autofocus: !isEditing,
                        labelText: 'Task Title *',
                        hintText: 'e.g., Study Operating Systems',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const Key('task_description_input'),
                        controller: _descriptionController,
                        labelText: 'Description',
                        hintText: 'e.g., Read chapters 4-6 on virtual memory',
                        maxLines: 3,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text(
                        'Enforcement Type',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SegmentedButton<TaskType>(
                        key: const Key('task_type_selector'),
                        segments: const [
                          ButtonSegment(
                            value: TaskType.time,
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Time'),
                            ),
                            icon: Icon(Icons.timer_outlined),
                          ),
                          ButtonSegment(
                            value: TaskType.application,
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('App'),
                            ),
                            icon: Icon(Icons.apps_outlined),
                          ),
                          ButtonSegment(
                            value: TaskType.movement,
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Move'),
                            ),
                            icon: Icon(Icons.directions_walk_outlined),
                          ),
                        ],
                        selected: {_selectedType},
                        onSelectionChanged: (newSelection) {
                          setState(() {
                            _selectedType = newSelection.first;
                            _requirementErrorMessage = null;
                          });
                          _validateDuration();
                        },
                      ),
                      if (_selectedType == TaskType.time) ...[
                        const SizedBox(height: AppSpacing.lg),
                        const Divider(color: AppColors.border),
                        const SizedBox(height: AppSpacing.sm),
                        const SectionHeading(
                          title: 'Time Schedule Parameters',
                          description: 'Specify the active window and duration for this focus session.',
                        ),
                        _buildTimeEnforcementFields(),
                        _buildRestrictedAppsFields(
                          title: 'Restricted Applications',
                          description: 'Choose apps to block during this focus window, or set a movement goal below.',
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Divider(color: AppColors.border),
                        const SizedBox(height: AppSpacing.sm),
                        const SectionHeading(
                          title: 'Movement Goal (Optional)',
                          description: 'Optionally require walking steps in addition to or instead of restricting apps.',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _buildTargetStepsFields(isRequired: false),
                      ],
                      if (_selectedType == TaskType.movement) ...[
                        _buildMovementEnforcementFields(),
                      ],
                      if (_selectedType == TaskType.application) ...[
                        _buildRestrictedAppsFields(),
                        const SizedBox(height: AppSpacing.lg),
                        const Divider(color: AppColors.border),
                        const SizedBox(height: AppSpacing.sm),
                        const SectionHeading(
                          title: 'Enforcement Time Schedule',
                          description: 'Specify the active window and duration when these applications will be restricted.',
                        ),
                        _buildTimeEnforcementFields(),
                        if (_hasVisibleTargetStepsField()) ...[
                          const SizedBox(height: AppSpacing.lg),
                          const Divider(color: AppColors.border),
                          const SizedBox(height: AppSpacing.sm),
                          const SectionHeading(
                            title: 'Movement Goal (Optional)',
                            description:
                                'Step target associated with this task.',
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _buildTargetStepsFields(isRequired: false),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                _buildRequirementValidationBanner(context),
                _buildDurationValidationBanner(context),
                AppButton.primary(
                  key: const Key('save_task_button'),
                  label: isEditing ? 'Save Changes' : 'Create Task',
                  icon: const Icon(Icons.check, size: 18),
                  isLoading: _isSaving,
                  onPressed:
                      _isSaving ||
                          (isEditing &&
                              _existingTask != null &&
                              !_existingTask!.canEdit)
                      ? null
                      : _saveTask,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
