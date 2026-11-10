import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/movement/domain/services/movement_distance_calculator.dart';

void main() {
  group('MovementDistanceCalculator Tests', () {
    test('uses standardized 0.762 m stride constant', () {
      expect(MovementDistanceCalculator.averageStrideMeters, equals(0.762));
      expect(
        MovementDistanceCalculator.calculateDistanceMeters(1000),
        closeTo(762.0, 0.001),
      );
      expect(
        MovementDistanceCalculator.calculateDistanceKm(1000),
        closeTo(0.762, 0.0001),
      );
      expect(
        MovementDistanceCalculator.calculateDistanceKm(5000),
        closeTo(3.81, 0.0001),
      );
    });

    test('clamps zero and negative step counts safely to zero', () {
      expect(
        MovementDistanceCalculator.calculateDistanceMeters(0),
        equals(0.0),
      );
      expect(
        MovementDistanceCalculator.calculateDistanceMeters(-50),
        equals(0.0),
      );
      expect(MovementDistanceCalculator.calculateDistanceKm(-50), equals(0.0));
      expect(
        MovementDistanceCalculator.formatDistanceKm(-10),
        equals('0.00 km'),
      );
    });

    test('formats kilometers cleanly with configurable precision', () {
      expect(
        MovementDistanceCalculator.formatDistanceKm(1245),
        equals('0.95 km'),
      );
      expect(
        MovementDistanceCalculator.formatDistanceKm(4000, fractionDigits: 1),
        equals('3.0 km'),
      );
      expect(
        MovementDistanceCalculator.formatDistanceKm(5000),
        equals('3.81 km'),
      );
    });
  });
}
