/// Shared single source of truth for step-to-distance calculations in OKOA SEM.
///
/// Standardizes stride length at 0.762 meters/step across the task form,
/// progress tracker, focus dashboard, and restriction wall UI.
class MovementDistanceCalculator {
  const MovementDistanceCalculator._();

  /// Standardized average stride length in meters per verified step.
  static const double averageStrideMeters = 0.762;

  /// Calculates estimated distance walked in meters for [steps].
  static double calculateDistanceMeters(int steps) {
    if (steps <= 0) return 0.0;
    return steps * averageStrideMeters;
  }

  /// Calculates estimated distance walked in kilometers for [steps].
  static double calculateDistanceKm(int steps) {
    return calculateDistanceMeters(steps) / 1000.0;
  }

  /// Formats estimated distance in kilometers (e.g., `'0.95 km'`).
  static String formatDistanceKm(int steps, {int fractionDigits = 2}) {
    return '${calculateDistanceKm(steps).toStringAsFixed(fractionDigits)} km';
  }
}
