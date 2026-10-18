import 'package:flutter/material.dart';

/// Centralized geometry, border radius, and touch target standards for OKOA SEM.
abstract final class AppShapes {
  // Border radius tokens
  static const double cardRadiusValue = 12.0;
  static const double dialogRadiusValue = 16.0;
  static const double buttonRadiusValue = 999.0;
  static const double badgeRadiusValue = 999.0;

  static final BorderRadius cardRadius = BorderRadius.circular(cardRadiusValue);
  static final BorderRadius dialogRadius = BorderRadius.circular(
    dialogRadiusValue,
  );
  static final BorderRadius buttonRadius = BorderRadius.circular(
    buttonRadiusValue,
  );
  static final BorderRadius badgeRadius = BorderRadius.circular(
    badgeRadiusValue,
  );

  // Stadium border definitions
  static const OutlinedBorder stadiumBorder = StadiumBorder();

  // Accessibility touch target standard (Material minimum 48dp)
  static const double minTouchTarget = 48.0;
}
