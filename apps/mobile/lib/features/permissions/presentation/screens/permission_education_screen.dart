import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/platform/capability_status.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_state_views.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../controllers/permission_controller.dart';

/// Screen educating users on native Android permissions required for autonomous enforcement
/// and facilitating recovery via direct deep-links to system settings.
class PermissionEducationScreen extends ConsumerStatefulWidget {
  const PermissionEducationScreen({super.key});

  @override
  ConsumerState<PermissionEducationScreen> createState() =>
      _PermissionEducationScreenState();
}

class _PermissionEducationScreenState
    extends ConsumerState<PermissionEducationScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(permissionControllerProvider.notifier).refreshStatuses();
    }
  }

  (String, StatusType) _mapCapabilityStatus(CapabilityStatus? status) {
    return switch (status) {
      CapabilityStatus.supported => ('Granted', StatusType.completed),
      CapabilityStatus.permissionRequired => (
        'Action Required',
        StatusType.warning,
      ),
      CapabilityStatus.permissionDenied => ('Denied', StatusType.error),
      CapabilityStatus.malfunctioning => (
        'MALFUNCTIONING — Toggle Off & On',
        StatusType.error,
      ),
      CapabilityStatus.unsupported => ('Unsupported', StatusType.unavailable),
      CapabilityStatus.failed => ('Error', StatusType.error),
      CapabilityStatus.unknown || null => ('Unknown', StatusType.unknown),
    };
  }

  @override
  Widget build(BuildContext context) {
    final permissionsAsync = ref.watch(permissionControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Enforcement Permissions'),
        actions: [
          IconButton(
            key: const Key('refresh_permissions_button'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Statuses',
            onPressed: () => ref
                .read(permissionControllerProvider.notifier)
                .refreshStatuses(),
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveLayout(
          child: permissionsAsync.when(
            loading: () => const AppLoadingState(
              message: 'Checking device capabilities...',
            ),
            error: (err, _) => AppErrorState(
              errorMessage: err.toString(),
              onRetry: () => ref
                  .read(permissionControllerProvider.notifier)
                  .refreshStatuses(),
            ),
            data: (statuses) {
              final accessibilityStatus =
                  statuses[PermissionController.accessibilityServiceKey];
              final usageStatus = statuses[PermissionController.usageStatsKey];
              final overlayStatus =
                  statuses[PermissionController.systemAlertWindowKey];
              final batteryStatus =
                  statuses[PermissionController.ignoreBatteryOptimizationsKey];

              return SingleChildScrollView(
                padding: AppSpacing.paddingMd,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildOverviewCard(context),
                    const SizedBox(height: AppSpacing.md),
                    _buildAccessibilityCard(context, accessibilityStatus),
                    const SizedBox(height: AppSpacing.md),
                    _buildUsageStatsCard(context, usageStatus),
                    const SizedBox(height: AppSpacing.md),
                    _buildOverlayCard(context, overlayStatus),
                    const SizedBox(height: AppSpacing.md),
                    _buildBatteryOptimizationCard(context, batteryStatus),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewCard(BuildContext context) {
    return const AppCard(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Privacy & Device Protection',
            description: 'Why OKOA SEM requires system permissions',
          ),
          SizedBox(height: AppSpacing.sm),
          Text(
            'OKOA SEM enforces scheduled study commitments by temporarily redirecting from distracting apps. '
            'All enforcement logic executes strictly on your physical device. '
            'No screen contents, keystrokes, personal messages, or browsing history are ever accessed, recorded, or sent off-device.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccessibilityCard(
    BuildContext context,
    CapabilityStatus? status,
  ) {
    final (label, statusType) = _mapCapabilityStatus(status);
    final needsAction =
        status == CapabilityStatus.permissionRequired ||
        status == CapabilityStatus.permissionDenied ||
        status == CapabilityStatus.malfunctioning;

    return AppCard(
      key: const Key('accessibility_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Accessibility Service',
            description: 'Strict Enforcement',
            trailing: StatusIndicator(
              key: const Key('accessibility_status_indicator'),
              label: label,
              status: statusType,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Required for Strict Enforcement. Automatically detects when restricted apps are launched during an active study session and immediately redirects you to safety.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          if (status == CapabilityStatus.malfunctioning) ...[
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Android still shows OKOA SEM as enabled, but its background service binder disconnected. Toggle Use OKOA SEM off and on in Android Accessibility Settings to rebind it.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (needsAction) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: AppButton.primary(
                key: const Key('open_accessibility_settings_button'),
                label: 'Open Accessibility Settings',
                icon: const Icon(Icons.settings, size: 18),
                onPressed: () {
                  ref
                      .read(permissionControllerProvider.notifier)
                      .openSettingsFor(
                        PermissionController.accessibilityServiceKey,
                      );
                },
              ),
            ),
            if (status == CapabilityStatus.malfunctioning) ...[
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: AppButton.secondary(
                  key: const Key('fix_background_restrictions_button'),
                  label: 'Fix Background Restrictions',
                  icon: const Icon(Icons.battery_saver_outlined, size: 18),
                  onPressed: () {
                    ref
                        .read(permissionControllerProvider.notifier)
                        .openSettingsFor(
                          PermissionController.backgroundRestrictionsKey,
                        );
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildUsageStatsCard(BuildContext context, CapabilityStatus? status) {
    final (label, statusType) = _mapCapabilityStatus(status);
    final needsAction =
        status == CapabilityStatus.permissionRequired ||
        status == CapabilityStatus.permissionDenied;

    return AppCard(
      key: const Key('usage_stats_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Usage Access Monitoring',
            description: 'Autonomous App Detection',
            trailing: StatusIndicator(
              key: const Key('usage_status_indicator'),
              label: label,
              status: statusType,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Required for autonomous foreground app detection. Allows the background service to recognize when restricted apps are launched without depending on USB or debugging tools.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          if (needsAction) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: AppButton.secondary(
                key: const Key('open_usage_settings_button'),
                label: 'Open Usage Access Settings',
                icon: const Icon(Icons.settings, size: 18),
                onPressed: () {
                  ref
                      .read(permissionControllerProvider.notifier)
                      .openSettingsFor(PermissionController.usageStatsKey);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOverlayCard(BuildContext context, CapabilityStatus? status) {
    final (label, statusType) = _mapCapabilityStatus(status);
    final needsAction =
        status == CapabilityStatus.permissionRequired ||
        status == CapabilityStatus.permissionDenied;

    return AppCard(
      key: const Key('overlay_permission_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Display Over Other Apps',
            description: 'Instant Interception Overlay',
            trailing: StatusIndicator(
              key: const Key('overlay_status_indicator'),
              label: label,
              status: statusType,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Allows OKOA SEM to immediately bring up the restriction screen over any restricted application while running autonomously in the background.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          if (needsAction) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: AppButton.secondary(
                key: const Key('open_overlay_settings_button'),
                label: 'Grant Overlay Permission',
                icon: const Icon(Icons.layers_outlined, size: 18),
                onPressed: () {
                  ref
                      .read(permissionControllerProvider.notifier)
                      .openSettingsFor(
                        PermissionController.systemAlertWindowKey,
                      );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBatteryOptimizationCard(
    BuildContext context,
    CapabilityStatus? status,
  ) {
    final (label, statusType) = _mapCapabilityStatus(status);
    final needsAction =
        status == CapabilityStatus.permissionRequired ||
        status == CapabilityStatus.permissionDenied;

    return AppCard(
      key: const Key('battery_optimization_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Unrestricted Background Running',
            description: 'Battery Optimization Whitelist',
            trailing: StatusIndicator(
              key: const Key('battery_status_indicator'),
              label: label,
              status: statusType,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Prevents the operating system from suspending or killing the focus guard service when the phone is unplugged or the screen is turned off.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          if (needsAction) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: AppButton.secondary(
                key: const Key('open_battery_settings_button'),
                label: 'Whitelist from Battery Optimization',
                icon: const Icon(Icons.battery_charging_full_rounded, size: 18),
                onPressed: () {
                  ref
                      .read(permissionControllerProvider.notifier)
                      .openSettingsFor(
                        PermissionController.ignoreBatteryOptimizationsKey,
                      );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
