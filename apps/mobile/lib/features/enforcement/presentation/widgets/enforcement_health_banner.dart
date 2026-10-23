import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../domain/entities/enforcement_health.dart';
import '../controllers/enforcement_health_controller.dart';

/// Presentation banner displaying honest enforcement pipeline health,
/// transparent missing capability explanations, fallback notifications,
/// and one-tap deep link to Android Settings.
class EnforcementHealthBanner extends ConsumerWidget {
  /// When `false`, the banner renders nothing when health is [EnforcementHealth.enabled].
  /// When `true`, renders a verified active confirmation card.
  final bool showWhenHealthy;

  const EnforcementHealthBanner({super.key, this.showWhenHealthy = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final healthAsync = ref.watch(enforcementHealthControllerProvider);
    final health = healthAsync.value ?? EnforcementHealth.statusUnconfirmed;

    // Never show "Protection active" unless explicitly enabled and verified by OS
    if (health == EnforcementHealth.enabled && !showWhenHealthy) {
      return const SizedBox.shrink();
    }

    final isHealthy = health == EnforcementHealth.enabled;
    final statusType = switch (health) {
      EnforcementHealth.enabled => StatusType.active,
      EnforcementHealth.disabled => StatusType.warning,
      EnforcementHealth.disconnected => StatusType.warning,
      EnforcementHealth.permissionUnavailable => StatusType.error,
      EnforcementHealth.statusUnconfirmed => StatusType.unknown,
    };

    final title = switch (health) {
      EnforcementHealth.enabled => 'Protection Verified & Active',
      EnforcementHealth.disabled => 'Accessibility Service Disabled',
      EnforcementHealth.disconnected => 'Accessibility Service Disconnected',
      EnforcementHealth.permissionUnavailable => 'Permissions Unavailable',
      EnforcementHealth.statusUnconfirmed => 'Checking Protection Status...',
    };

    final missingCapabilityExplanation = switch (health) {
      EnforcementHealth.enabled =>
        'All enforcement capabilities are verified and operating normally.',
      EnforcementHealth.disabled => 'Accessibility Service is currently turned off in Android Settings. OKOA SEM requires this capability to detect when distracting applications open during study blocks.',
      EnforcementHealth.disconnected => 'Accessibility Service permission is granted, but the service was temporarily unbound or dropped by the operating system.',
      EnforcementHealth.permissionUnavailable =>
        'Required permissions are denied or unsupported on this device.',
      EnforcementHealth.statusUnconfirmed =>
        'Evaluating device capabilities with host operating system...',
    };

    const fallbackNotice =
        'Fallback Active: In-app planning locks remain fully active, but strict operating system app blocking is temporarily paused.';

    return AppCard(
      key: const Key('enforcement_health_banner'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isHealthy ? Icons.shield_outlined : Icons.warning_amber_rounded,
                color: isHealthy ? AppColors.success : AppColors.warning,
                size: 24,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    StatusIndicator(
                      key: const Key('enforcement_health_status_indicator'),
                      label: health.name.toUpperCase(),
                      status: statusType,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            missingCapabilityExplanation,
            key: const Key('enforcement_health_missing_capability_text'),
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (!isHealthy) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.3),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                  SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      fallbackNotice,
                      key: Key('enforcement_health_fallback_text'),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton.primary(
              key: const Key('enforcement_recovery_settings_button'),
              label: 'Open Accessibility Settings',
              icon: const Icon(Icons.settings, size: 18),
              onPressed: () => ref
                  .read(enforcementHealthControllerProvider.notifier)
                  .requestAccessibilitySettings(),
            ),
          ],
        ],
      ),
    );
  }
}
