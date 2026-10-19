import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../domain/entities/movement_session_status.dart';

/// Sensor recovery widget presenting honest diagnostic guidance and resolution actions
/// when hardware step sensors are absent, permissions are missing, or reboot reconciliation is required.
class MovementRecoveryWidget extends StatelessWidget {
  final MovementSessionStatus status;
  final String? errorMessage;
  final VoidCallback? onReconcile;
  final VoidCallback? onRequestPermission;

  const MovementRecoveryWidget({
    super.key,
    required this.status,
    this.errorMessage,
    this.onReconcile,
    this.onRequestPermission,
  });

  @override
  Widget build(BuildContext context) {
    final (title, capability, explanation, isReconcile) = switch (status) {
      MovementSessionStatus.sensorUnavailable => (
        'Sensor Capability Required',
        'Activity Recognition / Step Counter',
        'OKOA SEM requires hardware step counter access and Activity Recognition permission to objectively verify walking progress and reward completion.',
        false,
      ),
      MovementSessionStatus.needsReconciliation => (
        'Progress Reconciliation Required',
        'Counter Reset / Device Reboot',
        'A hardware counter reset or device reboot was detected. OKOA SEM has locked in your verified steps from SQLite and requires reconciliation before resuming.',
        true,
      ),
      MovementSessionStatus.interrupted => (
        'Session Interrupted',
        'Unexpected Pause / Restart',
        'The movement session was interrupted. You can resume active tracking using previously saved checkpoint progress.',
        true,
      ),
      _ => (
        'Sensor Notice',
        'Device Status Check',
        'Sensor status requires attention.',
        false,
      ),
    };

    return AppCard(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: (isReconcile ? AppColors.warning : AppColors.error)
                      .withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isReconcile
                      ? Icons.sync_problem_outlined
                      : Icons.sensors_off_outlined,
                  size: 20,
                  color: isReconcile ? AppColors.warning : AppColors.error,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    StatusIndicator(
                      label: capability,
                      status: isReconcile
                          ? StatusType.warning
                          : StatusType.error,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            explanation,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (errorMessage != null && errorMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                'Detail: $errorMessage',
                style: const TextStyle(
                  fontSize: 11,
                  fontFamily: 'monospace',
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (isReconcile && onReconcile != null) ...[
            AppButton.primary(
              key: const Key('reconcile_movement_button'),
              label: 'Reconcile & Resume',
              icon: const Icon(Icons.refresh, size: 18),
              onPressed: onReconcile,
            ),
          ] else if (onRequestPermission != null) ...[
            AppButton.primary(
              key: const Key('request_sensor_permission_button'),
              label: 'Grant Permission / Settings',
              icon: const Icon(Icons.settings, size: 18),
              onPressed: onRequestPermission,
            ),
          ],
        ],
      ),
    );
  }
}
