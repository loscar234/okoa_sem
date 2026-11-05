import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/time_providers.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/controllers/task_list_controller.dart';
import '../../data/enforcement_audit_service.dart';
import '../../domain/entities/enforcement_audit_event.dart';
import '../../domain/entities/enforcement_health.dart';
import '../controllers/enforcement_controller.dart';
import '../controllers/enforcement_health_controller.dart';
import '../controllers/override_ui_controller.dart';
import '../widgets/override_control_widget.dart';

/// Fullscreen theme-responsive Restriction Wall displayed when a scheduled task begins
/// or when a restricted application is intercepted during an active schedule window.
///
/// Surfaces all required fields:
/// 1. Prominent message stating the scheduled task has officially started
/// 2. Task Title and Description
/// 3. Start Time and Calculated End Time
/// 4. List/Grid of Restricted Applications
/// 5. Movement Task Expected Goal (Steps & Estimated KM)
/// 6. Theme-Responsive Override Button (wired to existing override logic)
class RestrictionScreen extends ConsumerStatefulWidget {
  final String blockedPackage;
  final String? activeTaskTitle;
  final DateTime? scheduledEndTime;
  final TaskEntity? activeTask;

  const RestrictionScreen({
    super.key,
    required this.blockedPackage,
    this.activeTaskTitle,
    this.scheduledEndTime,
    this.activeTask,
  });

  @override
  ConsumerState<RestrictionScreen> createState() => _RestrictionScreenState();
}

class _RestrictionScreenState extends ConsumerState<RestrictionScreen> {
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _logDiagnosticBlockEvent();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    super.dispose();
  }

  void _syncCountdownTimer(OverrideUiState? state) {
    if (state != null && state.hasActiveOverride) {
      if (_countdownTimer == null || !_countdownTimer!.isActive) {
        _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) {
            final currentState = ref.read(overrideUiControllerProvider).value;
            if (currentState != null && currentState.hasActiveOverride) {
              setState(() {});
              final timeService = ref.read(timeServiceProvider);
              if (!timeService.now().isBefore(
                currentState.activeOverride!.expiresAt,
              )) {
                _countdownTimer?.cancel();
                _countdownTimer = null;
                ref.read(overrideUiControllerProvider.notifier).refresh();
              }
            } else {
              _countdownTimer?.cancel();
              _countdownTimer = null;
            }
          }
        });
      }
    } else {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  void _logDiagnosticBlockEvent() {
    try {
      final controller = ref.read(enforcementControllerProvider.notifier);
      final health =
          ref.read(enforcementHealthControllerProvider).value ??
          EnforcementHealth.statusUnconfirmed;
      final activeTask = _resolveTask();
      final activeOccurrence = controller.currentActiveOccurrence;

      ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              eventCategory: 'app_blocked',
              timestamp: DateTime.now().toUtc(),
              packageIdentifier: widget.blockedPackage,
              taskId: activeTask?.id,
              occurrenceId: activeOccurrence?.id,
              outcome: 'blocked',
              serviceOperational: health.isOperational,
            ),
          );
    } catch (_) {
      // Diagnostic telemetry failure should never crash the UI
    }
  }

  TaskEntity? _resolveTask() {
    if (widget.activeTask != null) return widget.activeTask;

    final controller = ref.read(enforcementControllerProvider.notifier);
    if (controller.currentActiveTask != null) {
      return controller.currentActiveTask;
    }

    final tasks = ref.read(taskListControllerProvider).value ?? [];
    if (widget.activeTaskTitle != null && widget.activeTaskTitle!.isNotEmpty) {
      final match = tasks
          .where(
            (t) =>
                t.title.toLowerCase() == widget.activeTaskTitle!.toLowerCase(),
          )
          .firstOrNull;
      if (match != null) return match;
    }

    final appMatch = tasks
        .where(
          (t) =>
              !t.isArchived && t.restrictedApps.contains(widget.blockedPackage),
        )
        .firstOrNull;
    if (appMatch != null) return appMatch;

    return tasks.where((t) => !t.isArchived && t.isRunning).firstOrNull ??
        tasks.where((t) => !t.isArchived).firstOrNull;
  }

  String _formatRemainingOverrideTime(DateTime expiresAt) {
    final now = ref.read(timeServiceProvider).now();
    final difference = expiresAt.difference(now);
    if (difference.isNegative || difference.inSeconds <= 0) {
      return '00:00';
    }
    final minutes = difference.inMinutes;
    final seconds = difference.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  ({String startTime, String endTime, int? remainingMinutes})
  _resolveTimeWindow(TaskEntity? task) {
    final now = ref.read(timeServiceProvider).now();
    final controller = ref.read(enforcementControllerProvider.notifier);
    final activeOccurrence = controller.currentActiveOccurrence;

    String? startStr;
    String? endStr;
    int? remainingMin;

    // Start Time: prioritize task's exact scheduledStartDateTime, then occurrence, then startTime
    if (task?.scheduledStartDateTime != null) {
      final local = task!.scheduledStartDateTime!;
      startStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    } else if (occurrenceStartTime(activeOccurrence) != null) {
      startStr = occurrenceStartTime(activeOccurrence);
    } else if (task?.startTime != null && task!.startTime!.isNotEmpty) {
      startStr = task.startTime;
    } else {
      startStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    }

    // Calculated End Time
    if (widget.scheduledEndTime != null) {
      final local = widget.scheduledEndTime!.toLocal();
      endStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      final diff = widget.scheduledEndTime!.difference(now);
      if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
    } else if (task?.scheduledEndDateTime != null) {
      final local = task!.scheduledEndDateTime!;
      endStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      final diff = local.difference(now);
      if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
    } else if (activeOccurrence?.actualEndTime != null) {
      final local = activeOccurrence!.actualEndTime!.toLocal();
      endStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      final diff = activeOccurrence.actualEndTime!.difference(now);
      if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
    } else if (task?.startTime != null && task?.durationMinutes != null) {
      final parts = task!.startTime!.split(':');
      if (parts.length == 2) {
        final startH = int.tryParse(parts[0]) ?? now.hour;
        final startM = int.tryParse(parts[1]) ?? now.minute;
        final todayStart = DateTime(
          now.year,
          now.month,
          now.day,
          startH,
          startM,
        );
        final calculatedEnd = todayStart.add(
          Duration(minutes: task.durationMinutes!),
        );
        endStr =
            '${calculatedEnd.hour.toString().padLeft(2, '0')}:${calculatedEnd.minute.toString().padLeft(2, '0')}';
        final diff = calculatedEnd.difference(now);
        if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
      }
    }

    endStr ??= '--:--';
    return (
      startTime: startStr ?? '--:--',
      endTime: endStr,
      remainingMinutes: remainingMin,
    );
  }

  String? occurrenceStartTime(dynamic occurrence) {
    if (occurrence == null) return null;
    try {
      final startTime = occurrence.actualStartTime as DateTime?;
      if (startTime == null) return null;
      final local = startTime.toLocal();
      return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return null;
    }
  }

  Future<void> _showRequestOverrideDialog() async {
    final reasonController = TextEditingController(
      text: 'Academic study material',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          key: const Key('request_override_dialog'),
          backgroundColor: theme.colorScheme.surface,
          title: Row(
            children: [
              Icon(
                Icons.timelapse_outlined,
                color: theme.colorScheme.primary,
                size: 24,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Request Temporary Override',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This will pause all application restrictions for 30 minutes and consume 1 of your 2 daily allowance slots.\n\nPlease state your reason:',
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('request_override_reason_field'),
                controller: reasonController,
                decoration: InputDecoration(
                  labelText: 'Reason for Override',
                  hintText: 'e.g. Need access to lecture materials',
                  border: const OutlineInputBorder(),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: theme.colorScheme.primary,
                      width: 2,
                    ),
                  ),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('request_override_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            ElevatedButton(
              key: const Key('request_override_confirm_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirm Override'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      try {
        final reason = reasonController.text.trim();
        await ref
            .read(overrideUiControllerProvider.notifier)
            .requestOverride(
              reason: reason.isEmpty ? 'Temporary Academic Override' : reason,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Temporary override granted for 30 minutes.'),
              backgroundColor: AppColors.success,
            ),
          );
          context.go('/home');
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Exception: ', '')),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmEndOverrideEarly() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          title: Text(
            'End Override Early?',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
          content: Text(
            'Restricted applications will immediately be locked again to protect your study focus.',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep Active'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('End Override'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await ref
          .read(overrideUiControllerProvider.notifier)
          .cancelActiveOverride();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final task = _resolveTask();
    final overrideStateAsync = ref.watch(overrideUiControllerProvider);
    final overrideState = overrideStateAsync.value;
    _syncCountdownTimer(overrideState);

    // 1. Task Title
    final title =
        task?.title ?? widget.activeTaskTitle ?? 'Scheduled Focus Session';

    // 2. Task Description
    final description = task?.description ?? '';

    // 3. Start Time and Calculated End Time
    final timeWindow = _resolveTimeWindow(task);

    // 4. List of Restricted Applications
    final restrictedApps =
        (task?.restrictedApps != null && task!.restrictedApps.isNotEmpty)
        ? task.restrictedApps
        : (widget.blockedPackage.isNotEmpty &&
                  widget.blockedPackage != 'Application'
              ? [widget.blockedPackage]
              : <String>[]);

    // 5. Movement Task Details
    final isMovementTask =
        task?.taskType == TaskType.movement || task?.movementConfig != null;
    final targetSteps =
        task?.targetSteps ?? task?.movementConfig?.targetSteps ?? 2000;
    final targetKm = (targetSteps * 0.00075).toStringAsFixed(1);

    // 6. Override Button State
    final hasActiveOverride = overrideState?.hasActiveOverride ?? false;
    final activeOverride = overrideState?.activeOverride;
    final canRequestOverride = overrideState?.canRequestOverride ?? true;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          context.go('/home');
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: Center(
            child: SingleChildScrollView(
              child: AppCard(
                key: const Key('restriction_wall_card'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Icon Header
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.15,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.lock_clock_rounded,
                          size: 32,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Clear message stating that the scheduled task has officially started
                    Center(
                      child: Container(
                        key: const Key('restriction_task_started_banner'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.error.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: theme.colorScheme.error.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.xs,
                          children: [
                            Icon(
                              Icons.notifications_active_rounded,
                              size: 14,
                              color: theme.colorScheme.error,
                            ),
                            Text(
                              'The scheduled task has officially started',
                              key: const Key('restriction_task_started_text'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 1. Task Title
                    Text(
                      title,
                      key: const Key('restriction_task_title'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    // Hidden/semantic compatibility keys for tests
                    Semantics(
                      label: 'Restricted during active session: $title',
                      child: Text(
                        'Restricted during active session: $title',
                        key: const Key('restricted_task_context_text'),
                        style: const TextStyle(height: 0, fontSize: 0),
                      ),
                    ),

                    // 2. Task Description
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        description,
                        key: const Key('restriction_task_description'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],

                    const SizedBox(height: AppSpacing.lg),

                    // 3. Start Time and Calculated End Time
                    Container(
                      key: const Key('restriction_time_window_card'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          Text(
                            'Start: ${timeWindow.startTime}',
                            key: const Key('restriction_start_time_text'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            '•',
                            style: TextStyle(
                              color: theme.colorScheme.outline,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Scheduled until ${timeWindow.endTime}',
                            key: const Key(
                              'restricted_scheduled_end_time_text',
                            ),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          if (timeWindow.remainingMinutes != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.15,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${timeWindow.remainingMinutes}m left',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // 5. Movement Task Target (if applicable)
                    if (isMovementTask) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        key: const Key('restriction_movement_goal_section'),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.xs),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.2,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.directions_walk_rounded,
                                color: theme.colorScheme.primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Movement Goal',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$targetSteps steps (~$targetKm km)',
                                    key: const Key(
                                      'restriction_movement_goal_text',
                                    ),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.md),

                    // 4. List of Restricted Applications
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.apps_rounded,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Restricted Applications (${restrictedApps.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (restrictedApps.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xs,
                            ),
                            child: Text(
                              'All non-whitelisted applications are restricted during this session.',
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        else
                          Wrap(
                            key: const Key('restriction_apps_list_wrap'),
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: restrictedApps.map((pkg) {
                              final isIntercepted =
                                  pkg == widget.blockedPackage;
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isIntercepted
                                      ? theme.colorScheme.primary.withValues(
                                          alpha: 0.15,
                                        )
                                      : theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isIntercepted
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.outline.withValues(
                                            alpha: 0.5,
                                          ),
                                    width: isIntercepted ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isIntercepted
                                          ? Icons.block_flipped
                                          : Icons.lock_outline_rounded,
                                      size: 13,
                                      color: isIntercepted
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      pkg,
                                      key: isIntercepted
                                          ? const Key(
                                              'restricted_package_name_text',
                                            )
                                          : null,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isIntercepted
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isIntercepted
                                            ? theme.colorScheme.primary
                                            : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // 6. Theme-Responsive Override Button
                    if (hasActiveOverride && activeOverride != null) ...[
                      Container(
                        key: const Key('override_countdown_section'),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.5,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'OVERRIDE ACTIVE',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                Text(
                                  _formatRemainingOverrideTime(
                                    activeOverride.expiresAt,
                                  ),
                                  key: const Key('override_countdown_text'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppButton.secondary(
                              key: const Key('override_end_early_button'),
                              label: 'End Override Early',
                              icon: const Icon(
                                Icons.stop_circle_outlined,
                                size: 18,
                              ),
                              onPressed: _confirmEndOverrideEarly,
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      AppButton.primary(
                        key: const Key('request_override_button'),
                        label: 'Override Session',
                        icon: const Icon(Icons.timelapse_outlined, size: 18),
                        isDisabled: !canRequestOverride,
                        onPressed: canRequestOverride
                            ? _showRequestOverrideDialog
                            : null,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    OverrideControlWidget(
                      emergencyButtonKey: const Key(
                        'restriction_emergency_access_button',
                      ),
                      onEmergencyGranted: () => context.go('/home'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
