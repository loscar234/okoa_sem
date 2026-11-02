import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_heading.dart';
import 'controllers/deadline_settings_controller.dart';

/// Settings UI component displaying the fixed 7:00 AM daily planning deadline.
class DeadlineSettingsSection extends ConsumerWidget {
  const DeadlineSettingsSection({super.key});

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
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
                'Strict 7:00 AM cutoff to finalize daily schedule commitments',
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
              style: TextStyle(color: colorScheme.error),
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
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.lock_clock,
                          size: 28,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$timeFormatted AM (Fixed)',
                              key: const Key('deadline_time_text'),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Timezone: ${config.timezonePolicy} • Non-editable',
                              key: const Key('deadline_timezone_text'),
                              style: TextStyle(
                                fontSize: 13,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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
