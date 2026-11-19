import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';

/// Custom painter rendering two opposing semicircular arcs that rotate continuously.
///
/// Follows the OKOA SEM Spatial Dark pink-and-black visual identity with dynamic
/// primary (Pink) and secondary complementary arcs.
class DualHalfCirclePainter extends CustomPainter {
  final double progress;
  final Color primaryColor;
  final Color secondaryColor;
  final double strokeWidth;

  const DualHalfCirclePainter({
    required this.progress,
    required this.primaryColor,
    required this.secondaryColor,
    this.strokeWidth = 3.2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    if (radius <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);

    // Two opposing semicircular arcs (~150 degrees each) with clean angular separation
    const sweepAngle = 150.0 * (math.pi / 180.0);
    final baseAngle = progress * 2.0 * math.pi;

    // 1. Primary Leading Arc (Pink Accent)
    final primaryPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, baseAngle, sweepAngle, false, primaryPaint);

    // 2. Secondary Complementary Arc (Opposing 180 degrees)
    final secondaryPaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final oppositeAngle = baseAngle + math.pi;
    canvas.drawArc(rect, oppositeAngle, sweepAngle, false, secondaryPaint);
  }

  @override
  bool shouldRepaint(DualHalfCirclePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Standalone branded loading indicator displaying the official OKOA SEM logo
/// positioned immediately above a smooth, dual-semicircular rotating arc animation.
class OkoaBrandLoadingIndicator extends StatefulWidget {
  final double logoSize;
  final double indicatorSize;
  final double spacing;
  final String? message;
  final Color? primaryColor;
  final Color? secondaryColor;

  const OkoaBrandLoadingIndicator({
    super.key,
    this.logoSize = 72.0,
    this.indicatorSize = 44.0,
    this.spacing = AppSpacing.md,
    this.message,
    this.primaryColor,
    this.secondaryColor,
  });

  @override
  State<OkoaBrandLoadingIndicator> createState() =>
      _OkoaBrandLoadingIndicatorState();
}

class _OkoaBrandLoadingIndicatorState extends State<OkoaBrandLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curvedAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
    _curvedAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutSine,
    );
  }

  @override
  void dispose() {
    _curvedAnimation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = widget.primaryColor ?? theme.colorScheme.primary;
    final secondary = widget.secondaryColor ?? AppColors.accentVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 1. Official OKOA SEM transparent foreground logo positioned above the arcs
        Image.asset(
          'assets/branding/okoa_sem_foreground.png',
          key: const Key('okoa_brand_logo_image'),
          width: widget.logoSize,
          height: widget.logoSize,
          cacheWidth: 240,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              Icons.shield_outlined,
              size: widget.logoSize,
              color: primary,
            );
          },
        ),
        SizedBox(height: widget.spacing),

        // 2. Dual Semicircular Rotational Indicator
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _curvedAnimation,
            builder: (context, _) {
              // Blend linear rotation with subtle curved cadence for smooth continuous motion
              final blendedProgress =
                  (_controller.value * 0.7) + (_curvedAnimation.value * 0.3);
              return CustomPaint(
                key: const Key('okoa_half_circle_custom_paint'),
                size: Size(widget.indicatorSize, widget.indicatorSize),
                painter: DualHalfCirclePainter(
                  progress: blendedProgress,
                  primaryColor: primary,
                  secondaryColor: secondary,
                ),
              );
            },
          ),
        ),

        // 3. Optional contextual status message
        if (widget.message != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            widget.message!,
            key: const Key('okoa_brand_loading_message'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ],
    );
  }
}

/// A modal barrier overlay presenting the [OkoaBrandLoadingIndicator] centered
/// over an existing page (such as [LoginScreen]), preventing repeated interactions
/// without tearing down the underlying view.
class OkoaBrandLoadingOverlay extends StatelessWidget {
  final String? message;
  final double logoSize;
  final double indicatorSize;

  const OkoaBrandLoadingOverlay({
    super.key,
    this.message = 'Signing in to OKOA SEM...',
    this.logoSize = 72.0,
    this.indicatorSize = 44.0,
  });

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: Container(
        key: const Key('okoa_brand_loading_overlay'),
        color: AppColors.background.withValues(alpha: 0.88),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.xxl,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: AppShapes.cardRadius,
              border: Border.all(color: AppColors.border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: OkoaBrandLoadingIndicator(
              logoSize: logoSize,
              indicatorSize: indicatorSize,
              message: message,
            ),
          ),
        ),
      ),
    );
  }
}
