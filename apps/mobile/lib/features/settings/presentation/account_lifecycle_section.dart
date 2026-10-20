import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_heading.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Settings section allowing the student to manage their account lifecycle,
/// review data privacy controls, and trigger permanent account deletion.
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

    return AppCard(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: 'Account & Data Privacy',
            description: 'Permanently delete your account, session tokens, and synced data from the cloud.',
          ),
          const SizedBox(height: AppSpacing.md),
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
