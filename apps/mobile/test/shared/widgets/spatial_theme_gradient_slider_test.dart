import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/widgets/spatial_theme_gradient_slider.dart';

void main() {
  group('SpatialThemeGradientSlider Spectrum Math', () {
    test('colorAtPosition returns exact primary stops and clamps out-of-range inputs', () {
      expect(
        SpatialThemeGradientSlider.colorAtPosition(-0.5),
        equals(const Color(0xFFFF0000)),
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(0.0),
        equals(const Color(0xFFFF0000)), // Red
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(1.0 / 6.0),
        equals(const Color(0xFFFFFF00)), // Yellow
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(2.0 / 6.0),
        equals(const Color(0xFF00FF00)), // Green
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(3.0 / 6.0),
        equals(const Color(0xFF00FFFF)), // Cyan
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(4.0 / 6.0),
        equals(const Color(0xFF0000FF)), // Blue
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(5.0 / 6.0),
        equals(const Color(0xFFFF00FF)), // Magenta
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(1.0),
        equals(const Color(0xFFFF0000)), // Red
      );
      expect(
        SpatialThemeGradientSlider.colorAtPosition(1.5),
        equals(const Color(0xFFFF0000)),
      );
    });

    test(
      'colorAtPosition smoothly interpolates intermediate colors between stops',
      () {
        // Halfway between Red (0.0) and Yellow (1/6)
        final orangeMid = SpatialThemeGradientSlider.colorAtPosition(0.5 / 6.0);
        expect(orangeMid.r, closeTo(1.0, 0.01));
        expect(orangeMid.g, closeTo(0.5, 0.02));
        expect(orangeMid.b, closeTo(0.0, 0.01));

        // Halfway between Green (2/6) and Cyan (3/6)
        final springGreenMid = SpatialThemeGradientSlider.colorAtPosition(
          2.5 / 6.0,
        );
        expect(springGreenMid.r, closeTo(0.0, 0.01));
        expect(springGreenMid.g, closeTo(1.0, 0.01));
        expect(springGreenMid.b, closeTo(0.5, 0.02));
      },
    );

    test('positionForColor maps primary spectrum colors accurately and handles grayscale safely', () {
      expect(
        SpatialThemeGradientSlider.positionForColor(const Color(0xFFFF0000)),
        closeTo(0.0, 0.001),
      );
      expect(
        SpatialThemeGradientSlider.positionForColor(const Color(0xFF00FF00)),
        closeTo(2.0 / 6.0, 0.001),
      );
      expect(
        SpatialThemeGradientSlider.positionForColor(const Color(0xFF00FFFF)),
        closeTo(0.5, 0.001),
      );
      expect(
        SpatialThemeGradientSlider.positionForColor(const Color(0xFFFF00FF)),
        closeTo(5.0 / 6.0, 0.001),
      );
      // Achromatic safety
      expect(
        SpatialThemeGradientSlider.positionForColor(Colors.white),
        equals(0.0),
      );
      expect(
        SpatialThemeGradientSlider.positionForColor(Colors.black),
        equals(0.0),
      );
    });
  });

  group('SpatialThemeGradientSlider Widget & Gesture Tests', () {
    Widget buildSlider({
      Color selectedColor = const Color(0xFFFF0000),
      ValueChanged<Color>? onColorChanged,
      ValueChanged<Color>? onColorChangeEnd,
      double width = 300,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: SpatialThemeGradientSlider(
                selectedColor: selectedColor,
                onColorChanged: onColorChanged ?? (_) {},
                onColorChangeEnd: onColorChangeEnd,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets(
      'renders continuous 7-stop spectrum gradient and white circular thumb',
      (tester) async {
        await tester.pumpWidget(buildSlider());

        final trackFinder = find.byKey(
          const Key('spatial_theme_gradient_track'),
        );
        final thumbFinder = find.byKey(
          const Key('spatial_theme_gradient_thumb'),
        );

        expect(trackFinder, findsOneWidget);
        expect(thumbFinder, findsOneWidget);

        final trackContainer = tester.widget<Container>(trackFinder);
        final trackDecoration = trackContainer.decoration as BoxDecoration;
        final gradient = trackDecoration.gradient as LinearGradient;

        expect(
          gradient.colors,
          equals(SpatialThemeGradientSlider.spectrumColors),
        );
        expect(
          gradient.stops,
          equals(SpatialThemeGradientSlider.spectrumStops),
        );

        final thumbContainer = tester.widget<Container>(thumbFinder);
        final thumbDecoration = thumbContainer.decoration as BoxDecoration;
        expect(thumbDecoration.color, equals(Colors.white));
        expect(thumbDecoration.shape, equals(BoxShape.circle));
      },
    );

    testWidgets(
      'tapping gradient selects expected color and stays within bounds',
      (tester) async {
        Color? latestChanged;
        Color? latestCommitted;

        await tester.pumpWidget(
          buildSlider(
            onColorChanged: (c) => latestChanged = c,
            onColorChangeEnd: (c) => latestCommitted = c,
          ),
        );

        final sliderFinder = find.byKey(
          const Key('spatial_theme_slider_gesture_area'),
        );
        final rect = tester.getRect(sliderFinder);

        // Tap exact center -> position 0.5 (Cyan)
        await tester.tapAt(rect.center);
        await tester.pump();
        expect(latestChanged, equals(const Color(0xFF00FFFF)));
        expect(latestCommitted, equals(const Color(0xFF00FFFF)));

        // Tap left edge -> position 0.0 (Red)
        await tester.tapAt(Offset(rect.left, rect.center.dy));
        await tester.pump();
        expect(latestChanged, equals(const Color(0xFFFF0000)));
        expect(latestCommitted, equals(const Color(0xFFFF0000)));
        var thumbRect = tester.getRect(
          find.byKey(const Key('spatial_theme_gradient_thumb')),
        );
        expect(thumbRect.left, greaterThanOrEqualTo(rect.left - 0.01));

        // Tap right edge -> position 1.0 (Red) and thumb remains inside bounds
        await tester.tapAt(Offset(rect.right - 0.5, rect.center.dy));
        await tester.pump();
        expect(latestChanged, equals(const Color(0xFFFF0000)));
        expect(latestCommitted, equals(const Color(0xFFFF0000)));
        thumbRect = tester.getRect(
          find.byKey(const Key('spatial_theme_gradient_thumb')),
        );
        expect(thumbRect.right, lessThanOrEqualTo(rect.right + 0.01));
      },
    );

    testWidgets(
      'dragging continuously updates intermediate colors and keeps terminal right position',
      (tester) async {
        final changedColors = <Color>[];
        final committedColors = <Color>[];

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              var current = const Color(0xFFFF0000);
              return StatefulBuilder(
                builder: (context, innerSetState) {
                  return MaterialApp(
                    home: Scaffold(
                      body: Center(
                        child: SizedBox(
                          width: 300,
                          child: SpatialThemeGradientSlider(
                            selectedColor: current,
                            onColorChanged: (c) {
                              changedColors.add(c);
                              innerSetState(() => current = c);
                            },
                            onColorChangeEnd: (c) => committedColors.add(c),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );

        final gestureArea = find.byKey(
          const Key('spatial_theme_slider_gesture_area'),
        );
        final rect = tester.getRect(gestureArea);

        // Start at left inset (Red) and drag steadily past green & cyan toward magenta
        final gesture = await tester.startGesture(
          Offset(rect.left + 13, rect.center.dy),
        );
        await tester.pump();
        await gesture.moveBy(const Offset(100, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(100, 0));
        await tester.pump();

        // Continuous updates recorded before pointer release, and no commit yet
        expect(changedColors.length, greaterThanOrEqualTo(2));
        expect(changedColors.toSet().length, greaterThanOrEqualTo(2));
        expect(committedColors, isEmpty);

        // Drag all the way to the right boundary (1.0) and release
        await gesture.moveTo(Offset(rect.right + 40, rect.center.dy));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        // Committed once at release, and thumb stayed pinned to right edge rather than jumping to 0.0
        expect(committedColors.length, equals(1));
        expect(committedColors.single, equals(const Color(0xFFFF0000)));
        final thumbRect = tester.getRect(
          find.byKey(const Key('spatial_theme_gradient_thumb')),
        );
        expect(thumbRect.right, closeTo(rect.right, 0.5));
      },
    );

    testWidgets(
      'handles narrow and zero widths without overflow or division by zero',
      (tester) async {
        for (final testWidth in <double>[0.0, 20.0, 120.0, 260.0]) {
          await tester.pumpWidget(
            buildSlider(
              width: testWidth,
              selectedColor: const Color(0xFF00FF00),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          final sliderRect = tester.getRect(
            find.byKey(const Key('spatial_theme_slider_gesture_area')),
          );
          await tester.tapAt(sliderRect.center);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
