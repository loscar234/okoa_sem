import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import '../../core/providers/repository_providers.dart';
import 'app_colors.dart';

/// Riverpod state controller managing the dynamic accent color of the application
/// and persisting changes to the SQLite database.
class ThemeController extends AsyncNotifier<Color> {
  /// SQLite preference key for storing the user's selected accent color.
  static const String accentColorKey = 'accent_color';

  @override
  Future<Color> build() async {
    final preferencesRepository = ref.watch(preferencesRepositoryProvider);
    try {
      final savedHex = await preferencesRepository.getString(accentColorKey);
      return parseHexColor(savedHex) ?? AppColors.accent;
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to read accent color from preferences; falling back to default',
        e,
        st,
      );
      return AppColors.accent;
    }
  }

  /// Updates the accent color in-memory immediately without writing to SQLite.
  ///
  /// Used during continuous slider drags so theme updates apply at frame rate
  /// without issuing repeated SQLite writes on every pointer movement. Call
  /// [updateAccentColor] when interaction completes to persist the final color.
  void previewAccentColor(Color color) {
    if (state.value?.toARGB32() == color.toARGB32()) {
      return;
    }
    state = AsyncData(color);
  }

  /// Updates the accent color in-memory immediately and persists the hex string in SQLite.
  Future<void> updateAccentColor(Color color) async {
    state = AsyncData(color);
    final preferencesRepository = ref.read(preferencesRepositoryProvider);
    final hexString = colorToHex(color);
    try {
      await preferencesRepository.setString(accentColorKey, hexString);
      AppLogger.instance.info('Accent color updated and persisted: $hexString');
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to persist accent color to SQLite',
        e,
        st,
      );
    }
  }

  /// Parses a hex color string (e.g. '#FF1493', '#F472B6', '0xFFF472B6', 'FF1493') into a [Color].
  /// Returns `null` if the string cannot be safely parsed into a color.
  static Color? parseHexColor(String? hexString) {
    if (hexString == null) return null;
    var cleaned = hexString.trim();
    if (cleaned.startsWith('#')) {
      cleaned = cleaned.substring(1);
    } else if (cleaned.toLowerCase().startsWith('0x')) {
      cleaned = cleaned.substring(2);
    }

    if (cleaned.length != 6 && cleaned.length != 8) {
      return null;
    }

    final intValue = int.tryParse(cleaned, radix: 16);
    if (intValue == null) return null;

    if (cleaned.length == 6) {
      return Color(0xFF000000 | intValue);
    }
    return Color(intValue);
  }

  /// Formats a [Color] into a standard `#RRGGBB` or `#AARRGGBB` hex string.
  static String colorToHex(Color color) {
    final argb = color.toARGB32();
    if ((argb & 0xFF000000) == 0xFF000000) {
      final rgb = (argb & 0x00FFFFFF)
          .toRadixString(16)
          .padLeft(6, '0')
          .toUpperCase();
      return '#$rgb';
    }
    return '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }
}

/// Provider exposing [ThemeController] and the current accent [Color].
final themeControllerProvider = AsyncNotifierProvider<ThemeController, Color>(
  ThemeController.new,
);
