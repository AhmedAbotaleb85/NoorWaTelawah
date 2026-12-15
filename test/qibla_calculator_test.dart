import 'package:azkaralyoum/utils/qibla_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QiblaCalculator', () {
    test('calculates bearing from Cairo accurately (~136 deg SE)', () {
      final bearing = QiblaCalculator.calculateBearing(30.0444, 31.2357);
      expect(bearing, closeTo(136.1, 0.5));
      expect(
        QiblaCalculator.cardinalDirectionArabic(bearing),
        'الجنوب الشرقي',
      );
    });

    test('calculates bearing from New York accurately (~58.5 deg NE)', () {
      final bearing = QiblaCalculator.calculateBearing(40.7128, -74.0060);
      expect(bearing, closeTo(58.5, 0.5));
      expect(
        QiblaCalculator.cardinalDirectionArabic(bearing),
        'الشمال الشرقي',
      );
    });

    test('calculates bearing from Tokyo accurately (~293 deg WNW)', () {
      final bearing = QiblaCalculator.calculateBearing(35.6762, 139.6503);
      expect(bearing, closeTo(293.0, 0.5));
    });

    test('calculates distance from Cairo to Kaaba (~1286 km)', () {
      final distance = QiblaCalculator.calculateDistanceKm(30.0444, 31.2357);
      expect(distance, closeTo(1286, 15));
    });

    test('shortestAngleDelta handles 360-degree wrap-around', () {
      expect(QiblaCalculator.shortestAngleDelta(355, 5), closeTo(10, 0.001));
      expect(QiblaCalculator.shortestAngleDelta(5, 355), closeTo(-10, 0.001));
      expect(QiblaCalculator.shortestAngleDelta(180, 180), closeTo(0, 0.001));
    });

    test('isAligned respects tolerance across 0/360 boundary', () {
      expect(
        QiblaCalculator.isAligned(heading: 359, qiblaBearing: 2),
        isTrue,
      );
      expect(
        QiblaCalculator.isAligned(heading: 10, qiblaBearing: 2),
        isFalse,
      );
    });
  });
}

