import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_heading.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Settings section allowing the student to manage their account lifecycle,
/// review data privacy controls, sign out, and trigger permanent account deletion.
class AccountLifecycleSection extends ConsumerWidget {
  const AccountLifecycleSection({super.key});

  Future<void> _confirmAndDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Delete Account',
          style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'This will permanently delete all your cloud data. This cannot be undone.',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(
            key: const Key('cancel_delete_account_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('confirm_delete_account_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final result = await ref
          .read(authControllerProvider.notifier)
          .deleteAccount();

      if (context.mounted && result.isFailure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.failureOrNull?.message ?? 'Account deletion failed.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final isDeleting = authState.isLoading;
    final user = authState.value;

    return AppCard(
      key: const Key('account_lifecycle_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: 'Account & Data Privacy',
            description: 'Manage your profile, sign out of your session, or permanently delete your cloud account.',
          ),
          const SizedBox(height: AppSpacing.md),
          if (user != null) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Icon(
                      Icons.person_outline,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (user.displayName.isNotEmpty)
                          Text(
                            user.displayName,
                            key: const Key('account_display_name_text'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        Text(
                          user.email,
                          key: const Key('account_email_text'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton.secondary(
              key: const Key('account_logout_button'),
              label: 'Sign Out',
              icon: const Icon(Icons.logout, size: 18),
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).logout(),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton.destructive(
            key: const Key('delete_account_button'),
            isLoading: isDeleting,
            label: 'Delete Account',
            icon: const Icon(
              Icons.delete_forever,
              size: 20,
              color: Colors.white,
            ),
            onPressed: isDeleting
                ? null
                : () => _confirmAndDeleteAccount(context, ref),
          ),
        ],
      ),
    );
  }
}
