import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/theme_controller.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../enforcement/presentation/widgets/enforcement_health_banner.dart';
import 'account_lifecycle_section.dart';
import 'appearance_settings_section.dart';
import 'deadline_settings_section.dart';

/// Centralized settings and preferences screen for appearance, daily planning,
/// device permissions, account management, and developer diagnostics.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeAsync = ref.watch(themeControllerProvider);
    final accentColor = themeAsync.value ?? AppColors.accent;

    return Scaffold(
      key: const Key('settings_screen'),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ResponsiveLayout(
          maxWidth: 600,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(
              top: AppSpacing.lg,
              bottom: AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SettingsHeader(accentColor: accentColor),
                const SizedBox(height: AppSpacing.xl),
                const AppearanceSettingsSection(),
                const SizedBox(height: AppSpacing.xl),
                const DeadlineSettingsSection(),
                const SizedBox(height: AppSpacing.xl),
                const _ProtectionPermissionsSection(),
                const SizedBox(height: AppSpacing.xl),
                const AccountLifecycleSection(),
                const SizedBox(height: AppSpacing.xl),
                const _DeveloperDiagnosticsSection(),
                const SizedBox(height: AppSpacing.xl),
                const _AboutSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  final Color accentColor;

  const _SettingsHeader({required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SETTINGS',
          style: TextStyle(
            color: accentColor,
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Preferences & Account',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Customize your focus environment, deadlines, and security.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
      ],
    );
  }
}

class _ProtectionPermissionsSection extends StatelessWidget {
  const _ProtectionPermissionsSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EnforcementHealthBanner(showWhenHealthy: true),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          key: const Key('settings_permissions_card'),
          padding: AppSpacing.paddingMd,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeading(
                title: 'Device Permissions',
                description: 'Configure Accessibility Service and Usage Access capabilities for app blocking',
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton.secondary(
                key: const Key('settings_permissions_button'),
                label: 'Configure Permissions',
                icon: const Icon(Icons.security_outlined, size: 18),
                onPressed: () => context.push('/permissions'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DeveloperDiagnosticsSection extends StatelessWidget {
  const _DeveloperDiagnosticsSection();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const Key('developer_diagnostics_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: 'Developer Diagnostics',
            description: 'Integration controls, hardware capability simulator, and error tests',
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton.secondary(
            key: const Key('open_diagnostics_button'),
            label: 'Open Diagnostics Screen',
            icon: const Icon(Icons.bug_report_outlined, size: 18),
            onPressed: () => context.push('/diagnostics'),
          ),
        ],
      ),
    );
  }
}

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      key: Key('about_settings_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'About OKOA SEM',
            description: 'Academic focus & distraction protection system',
          ),
          SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Version',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                '1.0.0 (1)',
                key: Key('about_version_text'),
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
