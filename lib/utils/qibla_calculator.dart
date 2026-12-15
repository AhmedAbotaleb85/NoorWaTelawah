import 'dart:math' as math;

/// Utility functions for calculating Qibla bearing, distance to the Kaaba,
/// and smooth compass angle differences.
class QiblaCalculator {
  QiblaCalculator._();

  static const double kaabaLatitude = 21.422487;
  static const double kaabaLongitude = 39.826206;
  static const double _earthRadiusKm = 6371.0;

  /// Returns the clockwise bearing in degrees [0, 360) from true North
  /// towards the Kaaba in Makkah.
  static double calculateBearing(double latitude, double longitude) {
    final phi1 = _degToRad(latitude);
    final phi2 = _degToRad(kaabaLatitude);
    final deltaLambda = _degToRad(kaabaLongitude - longitude);

    final y = math.sin(deltaLambda) * math.cos(phi2);
    final x =
        math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

    final bearing = _radToDeg(math.atan2(y, x));
    return normalizeAngle(bearing);
  }

  /// Returns the great-circle distance in kilometers from the given
  /// coordinates to the Kaaba using the Haversine formula.
  static double calculateDistanceKm(double latitude, double longitude) {
    final dLat = _degToRad(kaabaLatitude - latitude);
    final dLon = _degToRad(kaabaLongitude - longitude);
    final phi1 = _degToRad(latitude);
    final phi2 = _degToRad(kaabaLatitude);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(phi1) *
            math.cos(phi2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  /// Normalizes any angle in degrees into [0, 360).
  static double normalizeAngle(double degrees) {
    final normalized = degrees % 360.0;
    return normalized < 0 ? normalized + 360.0 : normalized;
  }

  /// Returns the signed shortest angular difference from [from] to [to]
  /// in the range [-180, 180].
  static double shortestAngleDelta(double from, double to) {
    final diff = normalizeAngle(to - from);
    return diff > 180.0 ? diff - 360.0 : diff;
  }

  /// Returns true when the device heading is within [toleranceDegrees] of
  /// the Qibla bearing.
  static bool isAligned({
    required double heading,
    required double qiblaBearing,
    double toleranceDegrees = 3.5,
  }) {
    return shortestAngleDelta(heading, qiblaBearing).abs() <= toleranceDegrees;
  }

  /// Returns the Arabic 8-wind cardinal direction name for [degrees].
  static String cardinalDirectionArabic(double degrees) {
    const directions = [
      'الشمال',
      'الشمال الشرقي',
      'الشرق',
      'الجنوب الشرقي',
      'الجنوب',
      'الجنوب الغربي',
      'الغرب',
      'الشمال الغربي',
    ];
    final index = ((normalizeAngle(degrees) + 22.5) ~/ 45) % 8;
    return directions[index];
  }

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);
  static double _radToDeg(double radians) => radians * (180.0 / math.pi);
}

