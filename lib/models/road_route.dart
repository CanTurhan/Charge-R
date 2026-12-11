import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

class RoadRoute {
  RoadRoute({
    required this.distanceKm,
    required this.durationSeconds,
    required List<LatLng> points,
    required List<double> legDistancesKm,
  }) : points = List.unmodifiable(points),
       legDistancesKm = List.unmodifiable(legDistancesKm) {
    if (!distanceKm.isFinite ||
        distanceKm <= 0 ||
        !durationSeconds.isFinite ||
        durationSeconds < 0 ||
        points.length < 2 ||
        legDistancesKm.isEmpty ||
        legDistancesKm.any((km) => !km.isFinite || km < 0)) {
      throw const FormatException('Invalid road route');
    }
    final total = legDistancesKm.fold<double>(0, (a, b) => a + b);
    if ((total - distanceKm).abs() > 0.1) {
      throw const FormatException('Route legs do not match total distance');
    }
  }
  final double distanceKm, durationSeconds;
  final List<LatLng> points;
  final List<double> legDistancesKm;

  /// Distance to the road segments, rather than to sparsely spaced vertices.
  double distanceToMeters(LatLng point) {
    const metresPerDegree = 111195.0;
    final longitudeScale = math.cos(point.latitude * math.pi / 180);
    double x(LatLng p) =>
        ((p.longitude - point.longitude + 540) % 360 - 180) *
        metresPerDegree *
        longitudeScale;
    double y(LatLng p) => (p.latitude - point.latitude) * metresPerDegree;
    var nearest = double.infinity;
    for (var i = 1; i < points.length; i++) {
      final ax = x(points[i - 1]), ay = y(points[i - 1]);
      final dx = x(points[i]) - ax, dy = y(points[i]) - ay;
      final lengthSquared = dx * dx + dy * dy;
      final t = lengthSquared == 0
          ? 0.0
          : (-(ax * dx + ay * dy) / lengthSquared).clamp(0.0, 1.0);
      final px = ax + t * dx, py = ay + t * dy;
      nearest = math.min(nearest, math.sqrt(px * px + py * py));
    }
    return nearest;
  }

  LatLng pointAtFraction(double fraction) {
    final t = fraction.clamp(0.0, 1.0);
    const distance = Distance();
    final lengths = <double>[
      for (var i = 1; i < points.length; i++)
        distance.as(LengthUnit.Kilometer, points[i - 1], points[i]),
    ];
    var target = lengths.fold<double>(0, (a, b) => a + b) * t;
    for (var i = 0; i < lengths.length; i++) {
      if (target <= lengths[i] && lengths[i] > 0) {
        final r = target / lengths[i];
        return LatLng(
          points[i].latitude +
              (points[i + 1].latitude - points[i].latitude) * r,
          points[i].longitude +
              (points[i + 1].longitude - points[i].longitude) * r,
        );
      }
      target -= lengths[i];
    }
    return points.last;
  }
}
