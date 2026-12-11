import 'package:latlong2/latlong.dart';
import '../models/map_place.dart';
import '../models/road_route.dart';
import 'nearby_places_service.dart';
import 'open_charge_map_service.dart';

class MapDiscoveryResult {
  const MapDiscoveryResult(
    this.places, {
    this.partial = false,
    this.failed = false,
  });
  final List<MapPlace> places;
  final bool partial, failed;
}

/// Stops are searched first, then stations spread along the actual road.
class MapDiscoveryService {
  MapDiscoveryService(this.provider);
  final NearbyPlacesProvider provider;

  Future<MapDiscoveryResult> discover({
    required LatLng center,
    required List<OcmStation> stations,
    RoadRoute? route,
    List<OcmStation> priorityStations = const [],
    bool Function()? isCurrent,
  }) async {
    const distance = Distance();
    final limit = route == null ? 5 : 16;
    final anchors = <LatLng>[];
    void add(LatLng point) {
      if (anchors.length >= limit) return;
      if (anchors.every((p) => distance(p, point) > 500)) anchors.add(point);
    }

    for (final station in priorityStations) {
      add(station.point);
    }
    if (route != null && stations.isNotEmpty) {
      for (var i = 0; i < 8; i++) {
        final sample = route.pointAtFraction(i / 7);
        final sorted = [...stations]
          ..sort(
            (a, b) =>
                distance(sample, a.point).compareTo(distance(sample, b.point)),
          );
        add(sorted.first.point);
      }
    }
    final sorted = [...stations]
      ..sort(
        (a, b) =>
            distance(center, a.point).compareTo(distance(center, b.point)),
      );
    for (final station in sorted) {
      if (anchors.length >= limit) break;
      if (route == null && distance(center, station.point) > 6000) continue;
      add(station.point);
    }
    if (anchors.isEmpty) add(center);
    final partial = stations.any(
      (s) => anchors.every((p) => distance(s.point, p) > 500),
    );
    var failed = false;
    final places = <String, MapPlace>{};
    // Small batches avoid a burst of requests on long journeys.
    for (var i = 0; i < anchors.length; i += 3) {
      if (isCurrent != null && !isCurrent()) break;
      await Future.wait(
        anchors.skip(i).take(3).map((point) async {
          try {
            for (final place in await provider.nearby(point)) {
              if (stations.isEmpty ||
                  stations.any((s) => distance(s.point, place.point) <= 1000)) {
                places[place.id] = place;
              }
            }
          } catch (_) {
            failed = true;
          }
        }),
      );
    }
    return MapDiscoveryResult(
      List.unmodifiable(places.values),
      partial: partial,
      failed: failed,
    );
  }
}
