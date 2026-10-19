import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../controllers/enforcement_controller.dart';

/// Fullscreen interception screen displayed when an application is blocked
/// during an active study session.
class RestrictionScreen extends ConsumerWidget {
  final String blockedPackage;
  final String? activeTaskTitle;

  const RestrictionScreen({
    super.key,
    required this.blockedPackage,
    this.activeTaskTitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskContext =
        activeTaskTitle ??
        ref
            .watch(enforcementControllerProvider.notifier)
            .currentActiveTask
            ?.title ??
        'Scheduled Focus Session';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          context.go('/home');
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.block_outlined,
                            size: 40,
                            color: AppColors.warning,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text(
                          'Application Restricted',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          blockedPackage,
                          key: const Key('restricted_package_name_text'),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.school_outlined,
                                size: 18,
                                color: AppColors.accent,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  'Restricted during active session: $taskContext',
                                  key: const Key(
                                    'restricted_task_context_text',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const Text(
                          'This app has been restricted to protect your study focus according to your active schedule.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        AppButton.primary(
                          key: const Key('restriction_return_home_button'),
                          label: 'Return to Focus Dashboard',
                          icon: const Icon(Icons.arrow_back, size: 18),
                          onPressed: () => context.go('/home'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton.secondary(
                          key: const Key('restriction_view_agenda_button'),
                          label: 'View Schedule',
                          icon: const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                          ),
                          onPressed: () => context.push('/agenda'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ),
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
