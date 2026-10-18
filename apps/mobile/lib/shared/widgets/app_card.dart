import 'package:flutter/material.dart';

import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';

/// Standard surface card for OKOA SEM displaying content on elevated dark surfaces.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final VoidCallback? onTap;
  final BorderSide? borderSide;

  const AppCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.paddingMd,
    this.backgroundColor,
    this.onTap,
    this.borderSide,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardColor =
        backgroundColor ?? theme.cardTheme.color ?? theme.colorScheme.surface;
    final shape = RoundedRectangleBorder(
      borderRadius: AppShapes.cardRadius,
      side:
          borderSide ?? BorderSide(color: theme.colorScheme.outline, width: 1),
    );

    if (onTap != null) {
      return Card(
        color: cardColor,
        shape: shape,
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppShapes.cardRadius,
          child: Padding(padding: padding, child: child),
        ),
      );
    }

    return Card(
      color: cardColor,
      shape: shape,
      margin: EdgeInsets.zero,
      child: Padding(padding: padding, child: child),
    );
  }
}
