import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_heading.dart';
import 'controllers/deadline_settings_controller.dart';

/// Settings UI component allowing users to configure and persist their daily planning deadline.
class DeadlineSettingsSection extends ConsumerWidget {
  const DeadlineSettingsSection({super.key});

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deadlineAsync = ref.watch(deadlineSettingsControllerProvider);

    return AppCard(
      key: const Key('deadline_settings_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: 'Daily Planning Deadline',
            description:
                'Evening cutoff time to finalize next-day study commitments',
          ),
          const SizedBox(height: AppSpacing.md),
          deadlineAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (error, _) => Text(
              'Failed to load deadline: $error',
              style: const TextStyle(color: AppColors.error),
            ),
            data: (config) {
              if (config == null) return const SizedBox.shrink();

              final timeFormatted = _formatTime(config.time);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.alarm_outlined,
                          size: 28,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              timeFormatted,
                              key: const Key('deadline_time_text'),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Timezone: ${config.timezonePolicy}',
                              key: const Key('deadline_timezone_text'),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton.primary(
                    key: const Key('change_deadline_button'),
                    label: 'Change Deadline',
                    icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: config.time,
                      );
                      if (picked != null) {
                        await ref
                            .read(deadlineSettingsControllerProvider.notifier)
                            .updateDeadline(picked);
                      }
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
