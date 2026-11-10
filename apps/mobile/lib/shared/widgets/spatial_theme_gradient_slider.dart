import 'package:flutter/material.dart';

import '../theme/app_shapes.dart';
import '../theme/theme_controller.dart';

/// Continuous horizontal spectrum slider for selecting OKOA SEM's spatial accent color.
///
/// Renders a smooth Red → Yellow → Green → Cyan → Blue → Magenta → Red spectrum
/// and reports interpolated colors continuously during pointer taps and horizontal drags.
class SpatialThemeGradientSlider extends StatefulWidget {
  /// Currently active accent color from theme state.
  final Color selectedColor;

  /// Invoked continuously as the user taps or drags to select a color.
  final ValueChanged<Color> onColorChanged;

  /// Invoked once when a tap or drag interaction finishes, suitable for persistence.
  final ValueChanged<Color>? onColorChangeEnd;

  /// Visual height of the rounded spectrum track.
  final double trackHeight;

  /// Diameter of the white circular draggable thumb.
  final double thumbSize;

  /// Ordered spectrum stops across the horizontal gradient.
  static const List<Color> spectrumColors = <Color>[
    Color(0xFFFF0000), // Red
    Color(0xFFFFFF00), // Yellow
    Color(0xFF00FF00), // Green
    Color(0xFF00FFFF), // Cyan
    Color(0xFF0000FF), // Blue
    Color(0xFFFF00FF), // Magenta
    Color(0xFFFF0000), // Red
  ];

  /// Evenly distributed stop positions matching [spectrumColors].
  static const List<double> spectrumStops = <double>[
    0.0,
    1.0 / 6.0,
    2.0 / 6.0,
    3.0 / 6.0,
    4.0 / 6.0,
    5.0 / 6.0,
    1.0,
  ];

  const SpatialThemeGradientSlider({
    super.key,
    required this.selectedColor,
    required this.onColorChanged,
    this.onColorChangeEnd,
    this.trackHeight = 28.0,
    this.thumbSize = 26.0,
  });

  /// Maps a normalized slider position in `[0.0, 1.0]` to its exact interpolated [Color].
  ///
  /// Uses the same piecewise stops as [spectrumColors] and [spectrumStops] so the
  /// returned color matches the visual pixel directly beneath the slider thumb.
  static Color colorAtPosition(double position) {
    final clamped = position.clamp(0.0, 1.0);
    if (clamped <= 0.0) {
      return spectrumColors.first;
    }
    if (clamped >= 1.0) {
      return spectrumColors.last;
    }

    final segmentCount = spectrumColors.length - 1;
    final scaled = clamped * segmentCount;
    final segmentIndex = scaled.floor().clamp(0, segmentCount - 1);
    final localT = scaled - segmentIndex;

    return Color.lerp(
          spectrumColors[segmentIndex],
          spectrumColors[segmentIndex + 1],
          localT,
        ) ??
        spectrumColors[segmentIndex];
  }

  /// Derives the normalized spectrum position `[0.0, 1.0)` closest to [color]'s hue.
  ///
  /// Returns `0.0` for achromatic colors (saturation == 0) to prevent undefined hues.
  static double positionForColor(Color color) {
    final hsv = HSVColor.fromColor(color);
    if (hsv.saturation <= 0.0) {
      return 0.0;
    }
    return (hsv.hue / 360.0).clamp(0.0, 1.0);
  }

  @override
  State<SpatialThemeGradientSlider> createState() =>
      _SpatialThemeGradientSliderState();
}

class _SpatialThemeGradientSliderState
    extends State<SpatialThemeGradientSlider> {
  late double _position;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _position = SpatialThemeGradientSlider.positionForColor(
      widget.selectedColor,
    );
  }

  @override
  void didUpdateWidget(covariant SpatialThemeGradientSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedColor.toARGB32() != widget.selectedColor.toARGB32()) {
      // Preserve endpoint position (such as 1.0 for terminal Red) when the
      // incoming color already matches the current interpolated spectrum stop.
      final currentInterpolated = SpatialThemeGradientSlider.colorAtPosition(
        _position,
      );
      if (currentInterpolated.toARGB32() != widget.selectedColor.toARGB32()) {
        _position = SpatialThemeGradientSlider.positionForColor(
          widget.selectedColor,
        );
      }
    }
  }

  double _normalizeDx(double localDx, double totalWidth) {
    final horizontalInset = widget.thumbSize / 2.0;
    final travelWidth = totalWidth - (horizontalInset * 2.0);
    if (travelWidth <= 0.0) {
      if (totalWidth <= 0.0) {
        return 0.0;
      }
      return (localDx / totalWidth).clamp(0.0, 1.0);
    }
    return ((localDx - horizontalInset) / travelWidth).clamp(0.0, 1.0);
  }

  void _handlePositionUpdate(
    double localDx,
    double totalWidth, {
    required bool commit,
  }) {
    final nextPosition = _normalizeDx(localDx, totalWidth);
    final nextColor = SpatialThemeGradientSlider.colorAtPosition(nextPosition);

    if (_position != nextPosition) {
      setState(() {
        _position = nextPosition;
      });
    }

    widget.onColorChanged(nextColor);
    if (commit) {
      widget.onColorChangeEnd?.call(nextColor);
    }
  }

  void _stepPosition(double delta) {
    final nextPosition = (_position + delta).clamp(0.0, 1.0);
    final nextColor = SpatialThemeGradientSlider.colorAtPosition(nextPosition);
    setState(() {
      _position = nextPosition;
    });
    widget.onColorChanged(nextColor);
    widget.onColorChangeEnd?.call(nextColor);
  }

  @override
  Widget build(BuildContext context) {
    final interactiveHeight = widget.trackHeight > AppShapes.minTouchTarget
        ? widget.trackHeight
        : AppShapes.minTouchTarget;

    return Semantics(
      label: 'Spatial theme color gradient slider',
      value: ThemeController.colorToHex(widget.selectedColor),
      increasedValue: ThemeController.colorToHex(
        SpatialThemeGradientSlider.colorAtPosition(
          (_position + 0.05).clamp(0.0, 1.0),
        ),
      ),
      decreasedValue: ThemeController.colorToHex(
        SpatialThemeGradientSlider.colorAtPosition(
          (_position - 0.05).clamp(0.0, 1.0),
        ),
      ),
      slider: true,
      onIncrease: () => _stepPosition(0.05),
      onDecrease: () => _stepPosition(-0.05),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalWidth = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : 0.0;
          final hasTravelRange =
              totalWidth > widget.thumbSize && totalWidth > 0;
          final travelWidth = hasTravelRange
              ? totalWidth - widget.thumbSize
              : 0.0;

          // Align gradient stops exactly to the thumb center's travel bounds so
          // each position's interpolated color sits directly beneath the thumb.
          final Alignment gradientBegin;
          final Alignment gradientEnd;
          if (hasTravelRange) {
            final insetRatio = widget.thumbSize / totalWidth;
            gradientBegin = Alignment(-1.0 + insetRatio, 0.0);
            gradientEnd = Alignment(1.0 - insetRatio, 0.0);
          } else {
            gradientBegin = Alignment.centerLeft;
            gradientEnd = Alignment.centerRight;
          }

          final thumbLeft = hasTravelRange
              ? (_position * travelWidth).clamp(0.0, travelWidth)
              : ((totalWidth - widget.thumbSize) / 2.0).clamp(0.0, totalWidth);
          final thumbTop = (interactiveHeight - widget.thumbSize) / 2.0;

          return GestureDetector(
            key: const Key('spatial_theme_slider_gesture_area'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _handlePositionUpdate(
              details.localPosition.dx,
              totalWidth,
              commit: false,
            ),
            onTapUp: (details) => _handlePositionUpdate(
              details.localPosition.dx,
              totalWidth,
              commit: true,
            ),
            onHorizontalDragStart: (details) {
              _isDragging = true;
              _handlePositionUpdate(
                details.localPosition.dx,
                totalWidth,
                commit: false,
              );
            },
            onHorizontalDragUpdate: (details) {
              _handlePositionUpdate(
                details.localPosition.dx,
                totalWidth,
                commit: false,
              );
            },
            onHorizontalDragEnd: (_) {
              if (!_isDragging) return;
              _isDragging = false;
              widget.onColorChangeEnd?.call(
                SpatialThemeGradientSlider.colorAtPosition(_position),
              );
            },
            onHorizontalDragCancel: () {
              if (!_isDragging) return;
              _isDragging = false;
              widget.onColorChangeEnd?.call(
                SpatialThemeGradientSlider.colorAtPosition(_position),
              );
            },
            child: SizedBox(
              width: totalWidth > 0 ? totalWidth : double.infinity,
              height: interactiveHeight,
              child: Stack(
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Container(
                      key: const Key('spatial_theme_gradient_track'),
                      width: totalWidth > 0 ? totalWidth : double.infinity,
                      height: widget.trackHeight,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          widget.trackHeight / 2.0,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                          width: 1.0,
                        ),
                        gradient: LinearGradient(
                          begin: gradientBegin,
                          end: gradientEnd,
                          colors: SpatialThemeGradientSlider.spectrumColors,
                          stops: SpatialThemeGradientSlider.spectrumStops,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: thumbLeft,
                    top: thumbTop,
                    child: Container(
                      key: const Key('spatial_theme_gradient_thumb'),
                      width: widget.thumbSize,
                      height: widget.thumbSize,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.28),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 6.0,
                            offset: const Offset(0.0, 2.0),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
