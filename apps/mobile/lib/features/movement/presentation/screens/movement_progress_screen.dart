import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_shapes.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../domain/entities/movement_session_status.dart';
import '../../domain/entities/movement_task_configuration.dart';
import '../../domain/services/movement_distance_calculator.dart';
import '../controllers/movement_tracking_controller.dart';
import '../controllers/movement_tracking_state.dart';
import '../widgets/movement_recovery_widget.dart';

/// Extension mapping [MovementSessionStatus] to canonical user-facing status messages and semantics.
extension MovementSessionStatusDisplay on MovementSessionStatus {
  String get canonicalMessage => switch (this) {
    MovementSessionStatus.notStarted => 'Ready to start',
    MovementSessionStatus.ready => 'Ready to start',
    MovementSessionStatus.tracking => 'Tracking movement',
    MovementSessionStatus.paused => 'Tracking paused',
    MovementSessionStatus.completed => 'Goal completed',
    MovementSessionStatus.missed => 'Session ended',
    MovementSessionStatus.interrupted => 'Interrupted',
    MovementSessionStatus.sensorUnavailable => 'Sensor unavailable',
    MovementSessionStatus.needsReconciliation => 'Progress uncertain',
  };

  StatusType get statusType => switch (this) {
    MovementSessionStatus.notStarted ||
    MovementSessionStatus.ready => StatusType.pending,
    MovementSessionStatus.tracking ||
    MovementSessionStatus.completed => StatusType.active,
    MovementSessionStatus.paused ||
    MovementSessionStatus.interrupted ||
    MovementSessionStatus.needsReconciliation => StatusType.warning,
    MovementSessionStatus.missed ||
    MovementSessionStatus.sensorUnavailable => StatusType.error,
  };

  bool get isUncertain =>
      this == MovementSessionStatus.sensorUnavailable ||
      this == MovementSessionStatus.interrupted ||
      this == MovementSessionStatus.needsReconciliation;
}

/// Movement tracking dashboard screen rendering active session progress,
/// visual progress indicators, canonical status indicators, and recovery options.
class MovementProgressScreen extends ConsumerWidget {
  final String? occurrenceId;
  final String? taskTitle;
  final String? scheduleWindow;

  const MovementProgressScreen({
    super.key,
    this.occurrenceId,
    this.taskTitle,
    this.scheduleWindow,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movementAsync = ref.watch(movementTrackingControllerProvider);
    final controller = ref.read(movementTrackingControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Movement Session'),
        actions: [
          IconButton(
            key: const Key('refresh_movement_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Reconcile Session',
            onPressed: () => controller.reconcileOnResume(),
          ),
        ],
      ),
      body: ResponsiveLayout(
        padding: AppSpacing.paddingLg,
        child: movementAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Text(
              'Error loading movement session: $error',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
          data: (state) {
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTaskCard(state),
                  const SizedBox(height: AppSpacing.lg),
                  _buildProgressIndicator(state),
                  const SizedBox(height: AppSpacing.lg),
                  _buildStatusBanner(state),
                  const SizedBox(height: AppSpacing.lg),
                  if (state.status.isUncertain) ...[
                    MovementRecoveryWidget(
                      status: state.status,
                      errorMessage: state.errorMessage,
                      onReconcile: () => controller.reconcileSession(),
                      onRequestPermission: () => controller.startSession(
                        occurrenceId:
                            state.occurrenceId ?? occurrenceId ?? 'default-occ',
                        config:
                            state.config ?? const MovementTaskConfiguration(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _buildActionControls(state, controller),
                  const SizedBox(height: AppSpacing.xl),
                  _buildBatteryFootnote(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTaskCard(MovementTrackingState state) {
    final title =
        taskTitle ??
        (state.occurrenceId != null ? 'Movement Task' : 'Daily Step Target');
    final window = scheduleWindow ?? 'Active Movement Window';

    return AppCard(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              StatusIndicator(
                label: state.status.canonicalMessage,
                status: state.status.statusType,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            window,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Icon(
                Icons.directions_walk_outlined,
                size: 16,
                color: AppColors.accent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Target: ${state.targetSteps} steps',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressIndicator(MovementTrackingState state) {
    final isUncertain = state.status.isUncertain;

    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 220,
            height: 220,
            child: CircularProgressIndicator(
              value: state.progressFraction,
              strokeWidth: 14,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(
                isUncertain
                    ? AppColors.warning
                    : state.status == MovementSessionStatus.completed
                    ? AppColors.success
                    : AppColors.accent,
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isUncertain) ...[
                const Icon(
                  Icons.sync_problem,
                  size: 32,
                  color: AppColors.warning,
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.15),
                    borderRadius: AppShapes.badgeRadius,
                  ),
                  child: const Text(
                    'PROGRESS UNCERTAIN',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: AppColors.warning,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${state.accumulatedSteps} steps saved',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                  ),
                ),
              ] else ...[
                Text(
                  '${state.accumulatedSteps}',
                  key: const Key('accumulated_steps_text'),
                  style: const TextStyle(
                    fontSize: 44,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    letterSpacing: -1,
                  ),
                ),
                Text(
                  'of ${state.targetSteps} steps',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Est. ${MovementDistanceCalculator.formatDistanceKm(state.accumulatedSteps)}',
                  key: const Key('movement_estimated_distance_text'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (state.status == MovementSessionStatus.completed
                                ? AppColors.success
                                : AppColors.accent)
                            .withValues(alpha: 0.12),
                    borderRadius: AppShapes.badgeRadius,
                  ),
                  child: Text(
                    '${(state.progressFraction * 100).toInt()}% COMPLETED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: state.status == MovementSessionStatus.completed
                          ? AppColors.success
                          : AppColors.accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(MovementTrackingState state) {
    final String bannerTitle = switch (state.activityStatus) {
      MovementActivityStatus.moving =>
        state.taskProgressStatus == MovementTaskProgressStatus.completed
            ? state.status.canonicalMessage
            : 'Moving • Qualifying cadence verified',
      MovementActivityStatus.verifying =>
        'Verifying movement (${state.recentStepsInWindow}/12 steps)',
      MovementActivityStatus.stationary
          when state.status == MovementSessionStatus.tracking &&
              state.occurrenceId != null =>
        'Movement paused • Walk to unlock apps',
      MovementActivityStatus.sensorUnavailable => 'Sensor unavailable',
      _ => state.status.canonicalMessage,
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppShapes.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            switch (state.status) {
              MovementSessionStatus.completed => Icons.check_circle_outline,
              MovementSessionStatus.tracking => Icons.directions_walk,
              MovementSessionStatus.paused => Icons.pause_circle_outline,
              MovementSessionStatus.needsReconciliation =>
                Icons.sync_problem_outlined,
              MovementSessionStatus.sensorUnavailable =>
                Icons.sensors_off_outlined,
              MovementSessionStatus.missed => Icons.cancel_outlined,
              _ => Icons.info_outline,
            },
            size: 20,
            color: switch (state.status.statusType) {
              StatusType.active => AppColors.success,
              StatusType.warning => AppColors.warning,
              StatusType.error => AppColors.error,
              _ => AppColors.textSecondary,
            },
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bannerTitle,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (!state.status.isTerminal &&
                    !state.status.isUncertain &&
                    state.remainingSteps > 0)
                  Text(
                    '${state.remainingSteps} steps remaining to goal',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionControls(
    MovementTrackingState state,
    MovementTrackingController controller,
  ) {
    final occId = state.occurrenceId ?? occurrenceId ?? 'active-occurrence';

    if (state.status == MovementSessionStatus.notStarted ||
        state.status == MovementSessionStatus.ready) {
      return AppButton.primary(
        key: const Key('start_movement_button'),
        label: 'Start Tracking',
        icon: const Icon(Icons.play_arrow, size: 20),
        onPressed: () => controller.startSession(
          occurrenceId: occId,
          config: state.config ?? const MovementTaskConfiguration(),
        ),
      );
    }

    if (state.status == MovementSessionStatus.tracking) {
      return Row(
        children: [
          Expanded(
            child: AppButton.secondary(
              key: const Key('pause_movement_button'),
              label: 'Pause',
              icon: const Icon(Icons.pause, size: 18),
              onPressed: () => controller.pauseSession(),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: AppButton.secondary(
              key: const Key('stop_movement_button'),
              label: 'Stop',
              icon: const Icon(Icons.stop, size: 18, color: AppColors.error),
              onPressed: () => controller.stopSession(),
            ),
          ),
        ],
      );
    }

    if (state.status == MovementSessionStatus.paused) {
      return Row(
        children: [
          Expanded(
            child: AppButton.primary(
              key: const Key('resume_movement_button'),
              label: 'Resume',
              icon: const Icon(Icons.play_arrow, size: 18),
              onPressed: () => controller.resumeSession(),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: AppButton.secondary(
              key: const Key('stop_movement_button'),
              label: 'Stop',
              icon: const Icon(Icons.stop, size: 18, color: AppColors.error),
              onPressed: () => controller.stopSession(),
            ),
          ),
        ],
      );
    }

    if (state.status == MovementSessionStatus.completed) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.12),
          borderRadius: AppShapes.cardRadius,
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.verified, size: 20, color: AppColors.success),
            SizedBox(width: AppSpacing.sm),
            Text(
              'Movement Goal Verified & Recorded',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: AppColors.success,
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildBatteryFootnote() {
    return const Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.battery_charging_full,
            size: 14,
            color: AppColors.textMuted,
          ),
          SizedBox(width: AppSpacing.xs),
          Text(
            'Bounded SQLite Checkpoints • Low Battery Impact',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
