import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/time_providers.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_shapes.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../movement/domain/entities/movement_session_status.dart';
import '../../../movement/domain/services/movement_distance_calculator.dart';
import '../../../movement/presentation/controllers/movement_tracking_controller.dart';
import '../../../movement/presentation/controllers/movement_tracking_state.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/presentation/controllers/agenda_controller.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/controllers/schedule_folder_controller.dart';
import '../../../tasks/presentation/controllers/task_list_controller.dart';
import '../../domain/entities/enforcement_status.dart';
import '../../domain/entities/user_enforcement_status.dart';
import '../../domain/services/enforcement_policy_engine.dart';
import '../controllers/enforcement_controller.dart';
import '../controllers/enforcement_health_controller.dart';

/// Primary Focus & Protection Dashboard for OKOA SEM students.
///
/// Serves as the real-time command center answering:
/// 1. What commitment is active right now?
/// 2. Is OKOA SEM successfully protecting/enforcing it?
/// 3. What is coming next?
///
/// Features:
/// - Professional, theme-responsive Header with live dynamic status subtitle.
/// - Primary Active Focus Card (App Restriction, Movement session, or Free/Idle state).
/// - Protection Health Section consuming [userEnforcementStatusProvider] and
///   [enforcementHealthControllerProvider] with strict honesty (never faking active state).
/// - Current Commitment Details (type, schedule window, restricted apps count & chips, overrides).
/// - Live progress displays (safely clamped [0.0, 1.0], no divide-by-zero).
/// - "Up Next" upcoming commitment section with direct agenda navigation.
/// - Today's Verified Focus Activity (strictly read-only, no manual checkbox completion bypass).
/// - 15-second live ticker for real-time progress and remaining time updates.
class FocusDashboardScreen extends ConsumerStatefulWidget {
  const FocusDashboardScreen({super.key});

  @override
  ConsumerState<FocusDashboardScreen> createState() =>
      _FocusDashboardScreenState();
}

class _FocusDashboardScreenState extends ConsumerState<FocusDashboardScreen>
    with WidgetsBindingObserver {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}

    // Periodic 15-second tick to keep remaining time, progress bars,
    // and live session metrics accurate and updated.
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        ref.read(taskListControllerProvider.notifier).refreshSilently();
        try {
          ref.read(enforcementControllerProvider.notifier).refreshEnforcement();
        } catch (_) {}
        setState(() {});
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _triggerFullRefresh();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _triggerFullRefresh();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    super.dispose();
  }

  Future<void> _triggerFullRefresh() async {
    await Future.wait([
      ref.read(taskListControllerProvider.notifier).loadTasks(),
      ref.read(enforcementControllerProvider.notifier).refreshEnforcement(),
      ref.read(enforcementHealthControllerProvider.notifier).checkHealth(),
      Future.sync(() {
        try {
          return ref.read(agendaControllerProvider.notifier).refresh();
        } catch (_) {}
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final timeService = ref.watch(timeServiceProvider);
    final now = timeService.now();

    // Watch core data providers
    final enforcementStatus = ref.watch(userEnforcementStatusProvider);
    final policyState = ref.watch(enforcementControllerProvider);
    final tasksAsync = ref.watch(taskListControllerProvider);
    final rawTasks = tasksAsync.value ?? const <TaskEntity>[];
    final folders =
        ref.watch(scheduleFoldersWithTasksProvider).value ??
        const <ScheduleFolderEntity>[];
    final folderDateKeys = <String, String>{};
    for (final folder in folders) {
      final dateKey = folder.template.dateKey;
      if (dateKey != null && dateKey.trim().isNotEmpty) {
        for (final t in folder.tasks) {
          folderDateKeys.putIfAbsent(t.id, () => dateKey);
        }
      }
    }
    final allTasks = rawTasks.map((t) {
      if (t.dateKey != null && t.dateKey!.trim().isNotEmpty) return t;
      final resolvedKey = folderDateKeys[t.id];
      return resolvedKey != null ? t.copyWith(dateKey: resolvedKey) : t;
    }).toList();

    final movementAsync = ref.watch(movementTrackingControllerProvider);
    final movementState = movementAsync.value;

    // Resolve active task from single authoritative EnforcementController source of truth
    final enforcementController = ref.watch(
      enforcementControllerProvider.notifier,
    );
    final rawEnforcementTask =
        enforcementController.currentFocusTask ??
        enforcementController.currentActiveTask;
    final enforcementActiveTask = rawEnforcementTask == null
        ? null
        : (rawEnforcementTask.dateKey != null &&
                  rawEnforcementTask.dateKey!.trim().isNotEmpty
              ? rawEnforcementTask
              : (folderDateKeys[rawEnforcementTask.id] != null
                    ? rawEnforcementTask.copyWith(
                        dateKey: folderDateKeys[rawEnforcementTask.id],
                      )
                    : rawEnforcementTask));
    final activeOccurrence = enforcementController.currentActiveOccurrence;
    final activeOverride = enforcementController.currentActiveOverride;
    final policyStatus = policyState.value?.status;

    final activeTask = _resolveActiveTask(
      enforcementTask: enforcementActiveTask,
      activeOccurrence: activeOccurrence,
      policyStatus: policyStatus,
      tasks: allTasks,
      movementState: movementState,
      now: now,
    );

    // Resolve next upcoming task
    final upcomingTask = _resolveUpcomingTask(
      tasks: allTasks,
      now: now,
      activeTaskId: activeTask?.id,
    );

    // Filter today's verified activity (completed or currently running)
    final todayActivity = _getTodayActivity(tasks: allTasks, now: now);

    return Scaffold(
      key: const Key('focus_dashboard_screen'),
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: ResponsiveLayout(
          maxWidth: 600,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: RefreshIndicator(
            onRefresh: () async {
              await _triggerFullRefresh();
              if (mounted) setState(() {});
            },
            color: colorScheme.primary,
            backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(
                top: AppSpacing.md,
                bottom: AppSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FocusHeader(
                    activeTask: activeTask,
                    enforcementStatus: enforcementStatus,
                    onRefresh: () {
                      _triggerFullRefresh();
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _ProtectionHealthSection(
                    enforcementStatus: enforcementStatus,
                    onGrantPermission: () async {
                      await ref
                          .read(enforcementHealthControllerProvider.notifier)
                          .requestAccessibilitySettings();
                      if (context.mounted) {
                        unawaited(context.push('/permissions'));
                      }
                    },
                    onFixService: () async {
                      await ref
                          .read(enforcementHealthControllerProvider.notifier)
                          .requestAccessibilitySettings();
                    },
                    onCheckStatus: () async {
                      await ref
                          .read(enforcementHealthControllerProvider.notifier)
                          .checkHealth();
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _PrimaryFocusCard(
                    activeTask: activeTask,
                    movementState: movementState,
                    upcomingTask: upcomingTask,
                    now: now,
                  ),
                  if (activeTask != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _CurrentCommitmentDetailsSection(
                      activeTask: activeTask,
                      activeOverride: activeOverride,
                      now: now,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  _UpNextSection(upcomingTask: upcomingTask, now: now),
                  const SizedBox(height: AppSpacing.lg),
                  _TodayFocusSummarySection(
                    todayActivity: todayActivity,
                    activeTaskId: activeTask?.id,
                    now: now,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Helper Resolution Functions
// =============================================================================

DateTime? _getTaskStartAt(TaskEntity task, DateTime now) {
  final window = EnforcementPolicyEngine.resolveTaskWindow(task);
  if (window != null) return window.start;
  if (task.startTime == null || task.startTime!.trim().isEmpty) {
    return task.scheduledStartDateTime;
  }
  return null;
}

DateTime? _getTaskEndAt(TaskEntity task, DateTime now) {
  final window = EnforcementPolicyEngine.resolveTaskWindow(task);
  if (window != null) return window.end;
  final start = _getTaskStartAt(task, now);
  if (start == null) return null;
  final duration = (task.durationMinutes != null && task.durationMinutes! > 0)
      ? task.durationMinutes!
      : 30;
  return start.add(Duration(minutes: duration));
}

bool _isTaskRunningAt(TaskEntity task, DateTime now) {
  return EnforcementPolicyEngine.isTaskCurrentlyEnforceable(
    task,
    now,
    logDecision: false,
  );
}

bool _isTaskCompletedAt(TaskEntity task, DateTime now) {
  final normalized = task.status.trim().toUpperCase();
  if (normalized == 'COMPLETED' ||
      normalized == 'OVERRIDDEN' ||
      normalized == 'EXPIRED') {
    return true;
  }
  final end = _getTaskEndAt(task, now);
  if (end != null) {
    return !now.isBefore(end);
  }
  return false;
}

TaskEntity? _resolveActiveTask({
  required TaskEntity? enforcementTask,
  required ScheduleOccurrenceEntity? activeOccurrence,
  required EnforcementStatus? policyStatus,
  required List<TaskEntity> tasks,
  required MovementTrackingState? movementState,
  required DateTime now,
}) {
  if (policyStatus == EnforcementStatus.overridden) {
    return null;
  }

  // 1. Authoritative active session from EnforcementController
  if (enforcementTask != null) {
    if (activeOccurrence != null) {
      if (EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(
        activeOccurrence,
        now,
        relatedTask: enforcementTask,
        logDecision: false,
      )) {
        return enforcementTask;
      }
    } else if (_isTaskRunningAt(enforcementTask, now)) {
      return enforcementTask;
    }
  }

  // 2. Actively tracking movement task (must pass full DateTime window & eligibility)
  if (movementState != null &&
      (movementState.status.isActivelyTracking ||
          movementState.status == MovementSessionStatus.ready ||
          movementState.status == MovementSessionStatus.paused)) {
    final moveTask = tasks
        .where(
          (t) =>
              t.taskType == TaskType.movement &&
              _isTaskRunningAt(t, now) &&
              (movementState.occurrenceId == null ||
                  t.id == movementState.occurrenceId ||
                  activeOccurrence?.id == movementState.occurrenceId),
        )
        .firstOrNull;
    if (moveTask != null) return moveTask;
  }

  // 3. Any running eligible task for the current calendar date & window.
  //    Never blindly fall back to an expired/completed/historical enforcementTask.
  return tasks.where((t) => _isTaskRunningAt(t, now)).firstOrNull;
}

TaskEntity? _resolveUpcomingTask({
  required List<TaskEntity> tasks,
  required DateTime now,
  String? activeTaskId,
}) {
  final upcoming = tasks.where((t) {
    if (!EnforcementPolicyEngine.isTaskStatusEligible(t)) return false;
    if (activeTaskId != null && t.id == activeTaskId) return false;
    if (_isTaskRunningAt(t, now) || _isTaskCompletedAt(t, now)) return false;

    final start = _getTaskStartAt(t, now);
    if (start == null) return false;
    return start.isAfter(now);
  }).toList();

  upcoming.sort((a, b) {
    final aStart = _getTaskStartAt(a, now)!;
    final bStart = _getTaskStartAt(b, now)!;
    return aStart.compareTo(bStart);
  });

  return upcoming.firstOrNull;
}

List<TaskEntity> _getTodayActivity({
  required List<TaskEntity> tasks,
  required DateTime now,
}) {
  final localNow = now.isUtc ? now.toLocal() : now;

  final list = tasks.where((t) {
    final normalizedStatus = t.status.trim().toUpperCase();
    if (t.isArchived && normalizedStatus != 'OVERRIDDEN') {
      return false;
    }
    if (normalizedStatus == 'CANCELLED' || normalizedStatus == 'CANCELED') {
      return false;
    }

    final resolvedDate = EnforcementPolicyEngine.resolveTaskDate(t);
    final start = _getTaskStartAt(t, now);
    final isToday =
        (resolvedDate != null &&
            resolvedDate.year == localNow.year &&
            resolvedDate.month == localNow.month &&
            resolvedDate.day == localNow.day) ||
        (start != null &&
            start.year == localNow.year &&
            start.month == localNow.month &&
            start.day == localNow.day);
    if (!isToday) return false;

    return _isTaskCompletedAt(t, now) || _isTaskRunningAt(t, now);
  }).toList();

  // Return up to 5 most relevant items
  return list.take(5).toList();
}

String _formatTime(DateTime dt) {
  return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

String _formatScheduleWindow(TaskEntity task, DateTime now) {
  final start = _getTaskStartAt(task, now);
  final end = _getTaskEndAt(task, now);
  if (start != null && end != null) {
    return '${_formatTime(start)} - ${_formatTime(end)}';
  }
  if (task.durationMinutes != null && task.durationMinutes! > 0) {
    return '${task.durationMinutes} min block';
  }
  return 'Scheduled Focus';
}

double _calculateTimeProgress(TaskEntity task, DateTime now) {
  final start = _getTaskStartAt(task, now);
  final end = _getTaskEndAt(task, now);
  if (start == null || end == null) return 0.0;
  final totalMs = end.difference(start).inMilliseconds;
  if (totalMs <= 0) return 1.0;
  final elapsedMs = now.difference(start).inMilliseconds;
  if (elapsedMs <= 0) return 0.0;
  final progress = elapsedMs / totalMs;
  return progress.clamp(0.0, 1.0);
}

// =============================================================================
// 1. Header Section
// =============================================================================

class _FocusHeader extends StatelessWidget {
  final TaskEntity? activeTask;
  final UserEnforcementStatus enforcementStatus;
  final VoidCallback onRefresh;

  const _FocusHeader({
    required this.activeTask,
    required this.enforcementStatus,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final String dynamicSubtitle;
    if (activeTask != null) {
      if (activeTask!.taskType == TaskType.movement) {
        dynamicSubtitle = 'Movement tracking session in progress';
      } else {
        dynamicSubtitle = 'Focus session active • Stay on track';
      }
    } else {
      dynamicSubtitle = switch (enforcementStatus) {
        UserEnforcementStatus.protectionActive =>
          'Protection active and verified',
        UserEnforcementStatus.noRestrictionScheduled =>
          'Protection ready • Standing by for focus',
        UserEnforcementStatus.permissionRequired =>
          'Action needed • Accessibility permission required',
        UserEnforcementStatus.recoveryNeeded =>
          'Action needed • Service recovery required',
        UserEnforcementStatus.protectionStatusUnknown =>
          'Checking protection status...',
      };
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FOCUS',
                style: TextStyle(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Focus & Protection',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dynamicSubtitle,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 14,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Semantics(
          label: 'Refresh Focus Status',
          button: true,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.cardTheme.color ?? colorScheme.surface,
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: IconButton(
              key: const Key('focus_refresh_button'),
              icon: Icon(
                Icons.refresh_rounded,
                size: 22,
                color: colorScheme.onSurface,
              ),
              tooltip: 'Refresh',
              padding: EdgeInsets.zero,
              onPressed: onRefresh,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 2. Protection Health Section
// =============================================================================

class _ProtectionHealthSection extends StatelessWidget {
  final UserEnforcementStatus enforcementStatus;
  final VoidCallback onGrantPermission;
  final VoidCallback onFixService;
  final VoidCallback onCheckStatus;

  const _ProtectionHealthSection({
    required this.enforcementStatus,
    required this.onGrantPermission,
    required this.onFixService,
    required this.onCheckStatus,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Strict Honesty Mapping
    final (
      IconData icon,
      Color statusColor,
      String title,
      String badgeText,
      String description,
      String? actionLabel,
      VoidCallback? onAction,
      Key? actionKey,
    ) = switch (enforcementStatus) {
      UserEnforcementStatus.protectionActive => (
        Icons.verified_user_rounded,
        AppColors.success,
        'Protection Active',
        'ACTIVE',
        'App restriction is actively enforced on your device.',
        null,
        null,
        null,
      ),
      UserEnforcementStatus.noRestrictionScheduled => (
        Icons.check_circle_outline_rounded,
        colorScheme.primary,
        'Protection Ready',
        'READY',
        'Accessibility service is healthy and standing by for scheduled blocks.',
        null,
        null,
        null,
      ),
      UserEnforcementStatus.permissionRequired => (
        Icons.warning_amber_rounded,
        AppColors.warning,
        'Permission Required',
        'ACTION REQUIRED',
        'Android Accessibility permission is required to detect and block distracting applications.',
        'Grant Permission',
        onGrantPermission,
        const Key('focus_grant_permission_button'),
      ),
      UserEnforcementStatus.recoveryNeeded => (
        Icons.error_outline_rounded,
        colorScheme.error,
        'Recovery Needed',
        'ATTENTION',
        'Accessibility service is disconnected or encountered an error. Reconnection is required.',
        'Fix Service',
        onFixService,
        const Key('focus_fix_service_button'),
      ),
      UserEnforcementStatus.protectionStatusUnknown => (
        Icons.sync_rounded,
        colorScheme.onSurfaceVariant,
        'Protection Status Unknown',
        'CHECKING',
        'Evaluating device capabilities and background enforcement binding with the host OS...',
        'Check Status',
        onCheckStatus,
        const Key('focus_check_status_button'),
      ),
    };

    return AppCard(
      key: const Key('focus_protection_health_card'),
      backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
      borderSide: BorderSide(
        color: statusColor.withValues(alpha: 0.4),
        width: 1.2,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor.withValues(alpha: 0.15),
                ),
                child: Icon(icon, color: statusColor, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.3),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: AppButton.secondary(
                key: actionKey,
                label: actionLabel,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                onPressed: onAction,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// 3. Primary Active Focus Card
// =============================================================================

class _PrimaryFocusCard extends StatelessWidget {
  final TaskEntity? activeTask;
  final MovementTrackingState? movementState;
  final TaskEntity? upcomingTask;
  final DateTime now;

  const _PrimaryFocusCard({
    required this.activeTask,
    required this.movementState,
    required this.upcomingTask,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    if (activeTask == null) {
      return _IdleFocusCard(upcomingTask: upcomingTask, now: now);
    }

    if (activeTask!.taskType == TaskType.movement ||
        (movementState?.status.isActivelyTracking ?? false)) {
      return _ActiveMovementCard(
        task: activeTask!,
        movementState: movementState,
        now: now,
      );
    }

    return _ActiveTimeOrAppCard(task: activeTask!, now: now);
  }
}

/// Active App Restriction or Time Focus Card.
class _ActiveTimeOrAppCard extends StatelessWidget {
  final TaskEntity task;
  final DateTime now;

  const _ActiveTimeOrAppCard({required this.task, required this.now});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;

    final scheduleWindow = _formatScheduleWindow(task, now);
    final progress = _calculateTimeProgress(task, now);

    final end = _getTaskEndAt(task, now);
    final remainingMinutes = end?.difference(now).inMinutes;
    final remainingText = remainingMinutes != null && remainingMinutes > 0
        ? '$remainingMinutes mins remaining'
        : 'Finishing up';

    final isAppRestriction =
        EnforcementPolicyEngine.isStrictAppRestrictionTaskType(task.taskType) &&
        task.hasAppRestrictions;
    final typeBadge = isAppRestriction ? 'APP RESTRICTION' : 'FOCUS SESSION';

    return AppCard(
      key: const Key('focus_primary_active_card'),
      backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
      borderSide: BorderSide(
        color: primaryColor.withValues(alpha: 0.5),
        width: 1.5,
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  typeBadge,
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'ACTIVE NOW',
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            task.title,
            softWrap: true,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
              height: 1.2,
            ),
          ),
          if (task.description.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              task.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                Icons.access_time_filled_rounded,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 3,
                child: Text(
                  scheduleWindow,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Text(
                  remainingText,
                  textAlign: TextAlign.end,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppShapes.badgeRadius,
            child: LinearProgressIndicator(
              key: const Key('focus_time_progress_indicator'),
              value: progress,
              minHeight: 8,
              backgroundColor: colorScheme.outline.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                '${(progress * 100).toInt()}% Elapsed',
                style: TextStyle(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                'Protected by OKOA SEM',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Active Movement Task Card.
class _ActiveMovementCard extends StatelessWidget {
  final TaskEntity task;
  final MovementTrackingState? movementState;
  final DateTime now;

  const _ActiveMovementCard({
    required this.task,
    required this.movementState,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;

    final accumulatedSteps = movementState?.accumulatedSteps ?? 0;
    final targetSteps =
        movementState?.targetSteps ??
        (task.targetSteps != null && task.targetSteps! > 0
            ? task.targetSteps!
            : 2000);
    final progressFraction = targetSteps > 0
        ? (accumulatedSteps / targetSteps).clamp(0.0, 1.0)
        : 1.0;
    final remainingSteps = targetSteps - accumulatedSteps > 0
        ? targetSteps - accumulatedSteps
        : 0;
    final estimatedDistanceLabel = MovementDistanceCalculator.formatDistanceKm(
      accumulatedSteps,
    );

    final (statusLabel, statusColor) = switch (movementState?.activityStatus) {
      MovementActivityStatus.moving => ('MOVING', AppColors.success),
      MovementActivityStatus.verifying => ('VERIFYING', AppColors.warning),
      MovementActivityStatus.stationary => ('STATIONARY', AppColors.warning),
      MovementActivityStatus.sensorUnavailable => (
        'SENSOR UNAVAILABLE',
        AppColors.error,
      ),
      _ =>
        (movementState?.taskProgressStatus ==
                    MovementTaskProgressStatus.completed ||
                movementState?.status == MovementSessionStatus.completed)
            ? ('COMPLETED', AppColors.success)
            : ('TRACKING', AppColors.success),
    };

    final scheduleWindow = _formatScheduleWindow(task, now);

    return AppCard(
      key: const Key('focus_primary_active_card'),
      backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
      borderSide: BorderSide(
        color: primaryColor.withValues(alpha: 0.5),
        width: 1.5,
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'MOVEMENT COMMITMENT',
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            task.title,
            softWrap: true,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
              height: 1.2,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$accumulatedSteps',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '/ $targetSteps steps',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$remainingSteps left',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Est. Distance: $estimatedDistanceLabel',
                key: const Key('focus_movement_distance_text'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (task.isMovementGatedRestriction)
                Text(
                  movementState?.isMoving == true
                      ? '${task.restrictedApps.length} app(s) unlocked'
                      : '${task.restrictedApps.length} app(s) locked until walking',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: movementState?.isMoving == true
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppShapes.badgeRadius,
            child: LinearProgressIndicator(
              key: const Key('focus_movement_progress_indicator'),
              value: progressFraction,
              minHeight: 8,
              backgroundColor: colorScheme.outline.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: AppButton.primary(
              key: const Key('focus_continue_movement_button'),
              label: 'Continue Movement',
              icon: const Icon(Icons.directions_walk_rounded, size: 20),
              onPressed: () {
                final uri = Uri(
                  path: '/movement',
                  queryParameters: {
                    if (movementState?.occurrenceId != null)
                      'occurrenceId': movementState!.occurrenceId!,
                    'taskTitle': task.title,
                    'scheduleWindow': scheduleWindow,
                  },
                );
                context.push(uri.toString());
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Idle/Free State Card when no task is active.
class _IdleFocusCard extends StatelessWidget {
  final TaskEntity? upcomingTask;
  final DateTime now;

  const _IdleFocusCard({required this.upcomingTask, required this.now});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;

    return AppCard(
      key: const Key('focus_primary_active_card'),
      backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primaryColor.withValues(alpha: 0.12),
                ),
                child: Icon(Icons.spa_rounded, color: primaryColor, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No Active Focus Session',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "You're currently free.",
                      style: TextStyle(
                        fontSize: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (upcomingTask != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.3,
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: colorScheme.outline.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 18, color: primaryColor),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Up next: ${upcomingTask!.title} (${upcomingTask!.startTime ?? "Upcoming"})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: AppButton.secondary(
                  key: const Key('focus_idle_view_agenda_button'),
                  label: 'View Agenda',
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  onPressed: () => context.go('/agenda'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: AppButton.primary(
                  key: const Key('focus_idle_schedule_task_button'),
                  label: 'New Task',
                  icon: const Icon(Icons.add_rounded, size: 18),
                  onPressed: () => context.push('/tasks/new'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 4. Current Commitment Details Section
// =============================================================================

class _CurrentCommitmentDetailsSection extends StatelessWidget {
  final TaskEntity activeTask;
  final dynamic activeOverride;
  final DateTime now;

  const _CurrentCommitmentDetailsSection({
    required this.activeTask,
    required this.activeOverride,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;

    final typeLabel = switch (activeTask.taskType) {
      TaskType.application => 'App Restriction Block',
      TaskType.time => 'Time Focus Session',
      TaskType.movement => 'Physical Movement Goal',
    };

    final scheduleWindow = _formatScheduleWindow(activeTask, now);

    return AppCard(
      key: const Key('focus_commitment_details_section'),
      backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COMMITMENT DETAILS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurfaceVariant,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _DetailRow(
            icon: Icons.category_rounded,
            title: 'Commitment Type',
            value: typeLabel,
          ),
          const SizedBox(height: AppSpacing.sm),
          _DetailRow(
            icon: Icons.schedule_rounded,
            title: 'Schedule Window',
            value: scheduleWindow,
          ),
          if (activeTask.restrictedApps.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Restricted Applications (${activeTask.restrictedApps.length})',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: activeTask.restrictedApps.map((pkg) {
                final displayLabel = pkg.contains('.')
                    ? pkg.split('.').last
                    : pkg;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.4,
                    ),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: colorScheme.outline.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_rounded, size: 12, color: primaryColor),
                      const SizedBox(width: 4),
                      Text(
                        displayLabel,
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (activeTask.taskType == TaskType.movement) ...[
            const SizedBox(height: AppSpacing.sm),
            _DetailRow(
              icon: Icons.flag_rounded,
              title: 'Target Steps',
              value: '${activeTask.targetSteps ?? 2000} steps',
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          _DetailRow(
            icon: Icons.security_rounded,
            title: 'Emergency Overrides',
            value: '${activeTask.overrideCount} of 3 used',
          ),
          if (activeOverride != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.timer_rounded, size: 16, color: AppColors.warning),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Emergency Override Active: temporary app access granted',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              title,
              softWrap: true,
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Text(
              value,
              textAlign: TextAlign.end,
              softWrap: true,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 5. Up Next Section
// =============================================================================

class _UpNextSection extends StatelessWidget {
  final TaskEntity? upcomingTask;
  final DateTime now;

  const _UpNextSection({required this.upcomingTask, required this.now});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;

    return AppCard(
      key: const Key('focus_up_next_section'),
      backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'UP NEXT',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
              ),
              InkWell(
                key: const Key('focus_up_next_view_agenda_button'),
                onTap: () => context.go('/agenda'),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      Text(
                        'View Full Agenda',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: primaryColor,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (upcomingTask != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    upcomingTask!.taskType == TaskType.movement
                        ? Icons.directions_walk_rounded
                        : Icons.calendar_today_rounded,
                    color: primaryColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        upcomingTask!.title,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Starts at ${upcomingTask!.startTime ?? "Upcoming"} • ${_formatScheduleWindow(upcomingTask!, now)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'No more commitments scheduled for today.',
                    style: TextStyle(
                      fontSize: 13,
                      color: colorScheme.onSurfaceVariant,
                    ),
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

// =============================================================================
// 6. Today's Focus Summary Section (Strictly Read-Only)
// =============================================================================

class _TodayFocusSummarySection extends StatelessWidget {
  final List<TaskEntity> todayActivity;
  final String? activeTaskId;
  final DateTime now;

  const _TodayFocusSummarySection({
    required this.todayActivity,
    required this.activeTaskId,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = colorScheme.primary;

    return AppCard(
      key: const Key('focus_today_summary_section'),
      backgroundColor: theme.cardTheme.color ?? colorScheme.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                "TODAY'S VERIFIED ACTIVITY",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                '${todayActivity.length} logged',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (todayActivity.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                'No verified focus activity recorded yet today. Completed sessions will automatically appear here.',
                style: TextStyle(
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                  height: 1.3,
                ),
              ),
            ),
          ] else ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: todayActivity.length,
              separatorBuilder: (_, _) => Divider(
                color: colorScheme.outline.withValues(alpha: 0.15),
                height: 16,
              ),
              itemBuilder: (context, index) {
                final task = todayActivity[index];
                final isCompleted = _isTaskCompletedAt(task, now);
                final isRunning =
                    task.id == activeTaskId || _isTaskRunningAt(task, now);

                return _ReadOnlySummaryItem(
                  task: task,
                  isCompleted: isCompleted,
                  isRunning: isRunning,
                  primaryColor: primaryColor,
                  now: now,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Strictly read-only summary list item. Zero checkbox or manual completion toggle.
class _ReadOnlySummaryItem extends StatelessWidget {
  final TaskEntity task;
  final bool isCompleted;
  final bool isRunning;
  final Color primaryColor;
  final DateTime now;

  const _ReadOnlySummaryItem({
    required this.task,
    required this.isCompleted,
    required this.isRunning,
    required this.primaryColor,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final IconData icon;
    final Color iconColor;
    final String statusBadge;
    final Color badgeColor;

    if (isRunning) {
      icon = Icons.play_circle_fill_rounded;
      iconColor = primaryColor;
      statusBadge = 'RUNNING';
      badgeColor = primaryColor;
    } else if (isCompleted) {
      icon = Icons.check_circle_rounded;
      iconColor = AppColors.success;
      statusBadge = 'COMPLETED';
      badgeColor = AppColors.success;
    } else {
      icon = Icons.schedule_rounded;
      iconColor = colorScheme.onSurfaceVariant;
      statusBadge = 'SCHEDULED';
      badgeColor = colorScheme.onSurfaceVariant;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Non-interactive status indicator
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  _formatScheduleWindow(task, now),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              statusBadge,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: badgeColor,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
