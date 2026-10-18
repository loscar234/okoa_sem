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

/// Screen educating users on native Android permissions required for enforcement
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
        status == CapabilityStatus.permissionDenied;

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
            description: 'Fallback Monitoring',
            trailing: StatusIndicator(
              key: const Key('usage_status_indicator'),
              label: label,
              status: statusType,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Required for Fallback Monitoring. Provides verified app usage statistics to track study habit consistency and detect unauthorized task interruptions.',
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
}
