import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/theme_controller.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/spatial_theme_gradient_slider.dart';

/// Settings UI component allowing users to customize and persist their spatial accent color
/// using a continuous spectrum gradient slider.
class AppearanceSettingsSection extends ConsumerWidget {
  const AppearanceSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentAccent =
        ref.watch(themeControllerProvider).value ?? AppColors.accent;

    return AppCard(
      key: const Key('appearance_settings_card'),
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'Spatial Theme Color',
                  style:
                      theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ) ??
                      const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Semantics(
                label: 'Selected accent color indicator',
                child: Container(
                  key: const Key('selected_accent_color_indicator'),
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: currentAccent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: currentAccent.withValues(alpha: 0.45),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Drag the slider to customize your glowing accent color.',
            style:
                theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ) ??
                const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          SpatialThemeGradientSlider(
            key: const Key('spatial_theme_gradient_slider'),
            selectedColor: currentAccent,
            onColorChanged: (color) {
              ref
                  .read(themeControllerProvider.notifier)
                  .previewAccentColor(color);
            },
            onColorChangeEnd: (color) {
              ref
                  .read(themeControllerProvider.notifier)
                  .updateAccentColor(color);
            },
          ),
        ],
      ),
    );
  }
}
