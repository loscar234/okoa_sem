import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';

/// Style variants supported by [AppButton].
enum AppButtonVariant { primary, secondary, text, destructive }

/// Standardized action button for OKOA SEM adhering to the "Spatial Dark" system.
///
/// Enforces a minimum 48dp touch target, stadium pill geometry, and
/// handles loading and disabled states gracefully.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool isDisabled;
  final Widget? icon;
  final double? width;

  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.width,
  }) : variant = AppButtonVariant.primary;

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.width,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.width,
  }) : variant = AppButtonVariant.text;

  const AppButton.destructive({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.width,
  }) : variant = AppButtonVariant.destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isClickable = !isLoading && !isDisabled && onPressed != null;

    final childWidget = isLoading
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                variant == AppButtonVariant.primary
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.primary,
              ),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                icon!,
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );

    final button = switch (variant) {
      AppButtonVariant.primary => ElevatedButton(
        onPressed: isClickable ? onPressed : null,
        child: childWidget,
      ),
      AppButtonVariant.secondary => OutlinedButton(
        onPressed: isClickable ? onPressed : null,
        child: childWidget,
      ),
      AppButtonVariant.text => TextButton(
        onPressed: isClickable ? onPressed : null,
        child: childWidget,
      ),
      AppButtonVariant.destructive => ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.error,
          foregroundColor: Colors.white,
        ),
        onPressed: isClickable ? onPressed : null,
        child: childWidget,
      ),
    };

    return Semantics(
      button: true,
      enabled: isClickable,
      label: label,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppShapes.minTouchTarget,
          minWidth: width ?? 0,
        ),
        child: SizedBox(width: width, child: button),
      ),
    );
  }
}
