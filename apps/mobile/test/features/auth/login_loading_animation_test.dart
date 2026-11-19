import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/theme/app_colors.dart';
import 'package:mobile/shared/widgets/okoa_brand_loading_indicator.dart';

void main() {
  group('OkoaBrandLoadingIndicator & DualHalfCirclePainter Tests', () {
    testWidgets(
      'renders official logo positioned directly above dual half-circle custom paint indicator',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: OkoaBrandLoadingIndicator(
                  message: 'Authenticating session...',
                ),
              ),
            ),
          ),
        );

        final imageFinder = find.byKey(const Key('okoa_brand_logo_image'));
        final paintFinder = find.byKey(
          const Key('okoa_half_circle_custom_paint'),
        );
        expect(imageFinder, findsOneWidget);
        expect(paintFinder, findsOneWidget);

        final imageWidget = tester.widget<Image>(imageFinder);
        final imageProvider = imageWidget.image;
        final AssetImage assetImage;
        if (imageProvider is ResizeImage) {
          expect(imageProvider.imageProvider, isA<AssetImage>());
          assetImage = imageProvider.imageProvider as AssetImage;
        } else {
          expect(imageProvider, isA<AssetImage>());
          assetImage = imageProvider as AssetImage;
        }
        expect(
          assetImage.assetName,
          equals('assets/branding/okoa_sem_foreground.png'),
        );

        // Verify official logo is positioned above the dual semicircular arcs
        final logoRect = tester.getRect(imageFinder);
        final arcRect = tester.getRect(paintFinder);
        expect(logoRect.bottom, lessThanOrEqualTo(arcRect.top));

        // Verify contextual status message
        expect(find.text('Authenticating session...'), findsOneWidget);
      },
    );

    testWidgets(
      'dual half-circle animation controller advances smoothly and disposes cleanly',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: OkoaBrandLoadingIndicator(message: 'Authenticating...'),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(CustomPaint), findsWidgets);

        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(CustomPaint), findsWidgets);

        // Unmount widget to verify clean disposal of CurvedAnimation and AnimationController
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: SizedBox())),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(OkoaBrandLoadingIndicator), findsNothing);
      },
    );

    test('DualHalfCirclePainter draws two semicircular arcs on Canvas without error', () {
      const painter = DualHalfCirclePainter(
        progress: 0.25,
        primaryColor: AppColors.accent,
        secondaryColor: AppColors.accentVariant,
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, const Size(44, 44));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
      picture.dispose();

      const samePainter = DualHalfCirclePainter(
        progress: 0.25,
        primaryColor: AppColors.accent,
        secondaryColor: AppColors.accentVariant,
      );
      expect(painter.shouldRepaint(samePainter), isFalse);

      const diffPainter = DualHalfCirclePainter(
        progress: 0.5,
        primaryColor: AppColors.accent,
        secondaryColor: AppColors.accentVariant,
      );
      expect(painter.shouldRepaint(diffPainter), isTrue);
    });

    testWidgets(
      'adapts gracefully to small screen constraints without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 480);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: OkoaBrandLoadingOverlay(
                  message: 'Signing in to OKOA SEM...',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('okoa_brand_loading_overlay')),
          findsOneWidget,
        );
        expect(find.text('Signing in to OKOA SEM...'), findsOneWidget);
      },
    );

    testWidgets('adapts gracefully to large tablet screen constraints', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: OkoaBrandLoadingOverlay(
                message: 'Signing in to OKOA SEM...',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('okoa_brand_loading_overlay')),
        findsOneWidget,
      );
    });
  });
}
