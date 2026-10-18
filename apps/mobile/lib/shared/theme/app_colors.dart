import 'package:flutter/material.dart';

/// Centralized color palette for the OKOA SEM application.
///
/// Follows the "Spatial Dark" visual system designed for deep OLED contrast,
/// low battery consumption, and distraction-free academic focus.
abstract final class AppColors {
  // Primary Surface & Background Palette
  static const Color background = Color(0xFF08080D);
  static const Color surface = Color(0xFF15151F);
  static const Color surfaceElevated = Color(0xFF1E1E2C);
  static const Color border = Color(0xFF262636);

  // Dynamic Accent Tokens
  static const Color accent = Color(0xFFF472B6);
  static const Color accentVariant = Color(0xFFEC4899);

  // Typography & Content Opacity Hierarchy
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFB7B7C5);
  static const Color textMuted = Color(0xFF6B7280);

  // Semantic Feedback States
  static const Color success = Color(0xFF00E676);
  static const Color warning = Color(0xFFFFB300);
  static const Color error = Color(0xFFFF1744);
  static const Color info = Color(0xFF00E5FF);
}
