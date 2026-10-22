import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';

/// Semantic status categories for [StatusIndicator].
enum StatusType {
  active,
  completed,
  pending,
  warning,
  error,
  unavailable,
  unknown,
}

/// Compact status pill indicating service capability or task state with a glowing dot.
class StatusIndicator extends StatelessWidget {
  final String label;
  final StatusType status;

  const StatusIndicator({super.key, required this.label, required this.status});

  Color _getStatusColor() {
    return switch (status) {
      StatusType.active || StatusType.completed => AppColors.success,
      StatusType.pending || StatusType.warning => AppColors.warning,
      StatusType.error => AppColors.error,
      StatusType.unavailable || StatusType.unknown => AppColors.textMuted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final color = _getStatusColor();
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppShapes.badgeRadius,
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
