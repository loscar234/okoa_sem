import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/theme/app_colors.dart';
import 'package:mobile/shared/theme/app_shapes.dart';
import 'package:mobile/shared/theme/app_theme.dart';

void main() {
  group('AppTheme Dynamic Theming & Design Token Integrity Tests', () {
    test('AppTheme.darkTheme(color) produces a valid ColorScheme where primary matches the passed color, and scaffoldBackgroundColor strictly remains AppColors.background (0xFF08080D)', () {
      const testColors = [
        Color(0xFFF472B6), // Neon Pink (Default)
        Color(0xFF00E5FF), // Electric Cyan
        Color(0xFF22C55E), // Matrix Green
        Color(0xFFEAB308), // Solar Yellow
        Color(0xFFA855F7), // Purple
        Color(0xFFEF4444), // Crimson Red
      ];

      for (final customAccent in testColors) {
        final theme = AppTheme.darkTheme(customAccent);

        // 1. Primary color derivation matches passed accent color exactly
        expect(
          theme.colorScheme.primary,
          equals(customAccent),
          reason: 'colorScheme.primary must match the passed accent color',
        );

        // 2. Scaffold background color is strictly locked to AppColors.background (#08080D)
        expect(
          theme.scaffoldBackgroundColor,
          equals(AppColors.background),
          reason: 'scaffoldBackgroundColor must remain locked to AppColors.background (#08080D)',
        );
        expect(
          theme.scaffoldBackgroundColor.toARGB32(),
          equals(0xFF08080D),
          reason: 'scaffoldBackgroundColor must be exactly 0xFF08080D',
        );

        // 3. Surface colors are strictly locked to Spatial Dark tokens
        expect(
          theme.colorScheme.surface,
          equals(AppColors.surface),
          reason:
              'Surface color must remain locked to AppColors.surface (#15151F)',
        );
        expect(theme.colorScheme.surface.toARGB32(), equals(0xFF15151F));

        expect(
          theme.cardTheme.color,
          equals(AppColors.surfaceElevated),
          reason: 'Card color must remain locked to AppColors.surfaceElevated (#1E1E2C)',
        );

        // 4. Typography & content contrast locked to white & secondary
        expect(theme.colorScheme.onSurface, equals(AppColors.textPrimary));
        expect(theme.colorScheme.onSurface.toARGB32(), equals(0xFFFFFFFF));
        expect(
          theme.colorScheme.onSurfaceVariant,
          equals(AppColors.textSecondary),
        );
        expect(theme.colorScheme.onPrimary, equals(Colors.white));

        // 5. Semantic states locked
        expect(theme.colorScheme.error, equals(AppColors.error));
        expect(theme.colorScheme.error.toARGB32(), equals(0xFFFF1744));
        expect(theme.colorScheme.onError, equals(Colors.white));
        expect(theme.colorScheme.outline, equals(AppColors.border));

        // 6. Interactive components dynamically adopt custom accent
        final buttonBg = theme.elevatedButtonTheme.style?.backgroundColor
            ?.resolve({});
        expect(
          buttonBg,
          equals(customAccent),
          reason:
              'ElevatedButton background must adopt the dynamic accent color',
        );

        expect(
          theme.floatingActionButtonTheme.backgroundColor,
          equals(customAccent),
          reason: 'FloatingActionButton background must adopt the dynamic accent color',
        );

        final focusedBorder = theme.inputDecorationTheme.focusedBorder;
        expect(focusedBorder, isA<OutlineInputBorder>());
        expect(
          (focusedBorder as OutlineInputBorder).borderSide.color,
          equals(customAccent),
          reason: 'Input focused border must adopt the dynamic accent color',
        );
      }
    });

    test('AppTheme.darkTheme() without parameters defaults to AppColors.accent (Neon Pink)', () {
      final defaultTheme = AppTheme.darkTheme();

      expect(defaultTheme.colorScheme.primary, equals(AppColors.accent));
      expect(defaultTheme.colorScheme.primary.toARGB32(), equals(0xFFF472B6));
      expect(
        defaultTheme.scaffoldBackgroundColor,
        equals(AppColors.background),
      );
      expect(
        defaultTheme.scaffoldBackgroundColor.toARGB32(),
        equals(0xFF08080D),
      );
    });

    test(
      'AppTheme enforces standardized geometry and minimum touch targets',
      () {
        final theme = AppTheme.darkTheme();

        // Card radius
        expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
        final cardShape = theme.cardTheme.shape as RoundedRectangleBorder;
        expect(cardShape.borderRadius, equals(AppShapes.cardRadius));

        // Dialog radius
        expect(theme.dialogTheme.shape, isA<RoundedRectangleBorder>());
        final dialogShape = theme.dialogTheme.shape as RoundedRectangleBorder;
        expect(dialogShape.borderRadius, equals(AppShapes.dialogRadius));

        // Button geometry minimum touch target height
        final buttonMinSize = theme.elevatedButtonTheme.style?.minimumSize
            ?.resolve({});
        expect(buttonMinSize?.height, equals(AppShapes.minTouchTarget));
      },
    );
  });
}
