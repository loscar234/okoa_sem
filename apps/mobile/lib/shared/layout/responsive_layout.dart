import 'package:flutter/material.dart';

/// Layout container that centers its child, constrains its maximum width
/// for larger viewports (tablets, desktop), and guards against system bars
/// and device cutouts with [SafeArea].
class ResponsiveLayout extends StatelessWidget {
  /// Default maximum width for the OKOA SEM content column (600 logical pixels).
  static const double defaultMaxWidth = 600.0;

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;
  final bool useSafeArea;

  const ResponsiveLayout({
    super.key,
    required this.child,
    this.maxWidth = defaultMaxWidth,
    this.padding,
    this.useSafeArea = true,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: padding != null
            ? Padding(padding: padding!, child: child)
            : child,
      ),
    );

    if (useSafeArea) {
      content = SafeArea(child: content);
    }

    return content;
  }
}
