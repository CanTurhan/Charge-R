import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:charge_r/models/map_place.dart';
import 'package:charge_r/models/road_route.dart';
import 'package:charge_r/services/map_discovery_service.dart';
import 'package:charge_r/services/nearby_places_service.dart';
import 'package:charge_r/services/open_charge_map_service.dart';

class CorridorPlaces implements NearbyPlacesProvider {
  final queries = <LatLng>[];
  LatLng? failAt;
  @override
  Future<List<MapPlace>> nearby(
    LatLng center, {
    double radiusMeters = 1000,
  }) async {
    queries.add(center);
    if (center == failAt) throw StateError('Offline');
    return [
      for (final category in PlaceCategory.values)
        MapPlace(
          id: '${center.latitude}_${center.longitude}_${category.name}',
          title: category.label,
          point: center,
          category: category,
        ),
    ];
  }
}

void main() {
  final stations = [
    for (var i = 0; i < 25; i++)
      OcmStation(id: i, title: 'Station $i', point: LatLng(41, 29 + i * .025)),
  ];
  final route = RoadRoute(
    distanceKm: 60,
    durationSeconds: 3600,
    points: [stations.first.point, stations.last.point],
    legDistancesKm: [60],
  );

  test(
    'route discovery includes distant charging stops and all five place categories',
    () async {
      final provider = CorridorPlaces();
      final result = await MapDiscoveryService(provider).discover(
        center: stations.first.point,
        stations: stations,
        route: route,
        priorityStations: [stations.last],
      );
      expect(provider.queries.first, stations.last.point);
      expect(provider.queries, contains(stations.first.point));
      expect(provider.queries.length, lessThanOrEqualTo(16));
      expect(
        result.places.map((p) => p.category).toSet(),
        PlaceCategory.values.toSet(),
      );
      expect(result.places.any((p) => p.point == stations.last.point), isTrue);
      expect(result.partial, isTrue);
    },
  );

  test(
    'one unavailable area does not discard the remaining route places',
    () async {
      final provider = CorridorPlaces()..failAt = stations.first.point;
      final result = await MapDiscoveryService(provider).discover(
        center: stations.first.point,
        stations: stations.take(3).toList(),
        route: route,
      );
      expect(result.failed, isTrue);
      expect(result.places, isNotEmpty);
      expect(result.places.any((p) => p.point == stations[2].point), isTrue);
    },
  );

  test(
    'road corridor distance uses segments and excludes off-route points',
    () {
      expect(route.distanceToMeters(LatLng(41, 29.3)), lessThan(1));
      expect(route.distanceToMeters(LatLng(41.1, 29.3)), greaterThan(10000));
    },
  );

  test('a superseded search stops issuing further request batches', () async {
    final provider = CorridorPlaces();
    await MapDiscoveryService(provider).discover(
      center: stations.first.point,
      stations: stations,
      route: route,
      isCurrent: () => provider.queries.isEmpty,
    );
    expect(provider.queries.length, 3);
  });
}
