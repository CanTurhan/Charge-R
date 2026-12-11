import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:charge_r/components/charging_places_map.dart';
import 'package:charge_r/components/map_feature_marker.dart';
import 'package:charge_r/models/map_place.dart';
import 'package:charge_r/models/road_route.dart';
import 'package:charge_r/pages/place_detail_view.dart';
import 'package:charge_r/services/nearby_places_service.dart';
import 'package:charge_r/services/open_charge_map_service.dart';
import 'package:charge_r/utils/map_marker_layout.dart';

class LocalTiles extends TileProvider {
  @override
  ImageProvider getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP48OnrfwAJhAPXWGxKkQAAAABJRU5ErkJggg==',
    ),
  );
}

class LocalStations implements ChargingStationProvider {
  final stations = [
    OcmStation(id: 1, title: 'Same title', point: LatLng(41.01, 29.01)),
    OcmStation(id: 2, title: 'Same title', point: LatLng(41.02, 29.02)),
  ];
  @override
  Future<List<OcmStation>> nearby(
    LatLng center, {
    double radiusKm = 20,
  }) async => stations;
}

class LocalPlaces implements NearbyPlacesProvider {
  final queries = <LatLng>[];
  @override
  Future<List<MapPlace>> nearby(
    LatLng center, {
    double radiusMeters = 1000,
  }) async {
    queries.add(center);
    return [
      MapPlace(
        id: 'geo_cafe',
        title: 'Cafe',
        point: center,
        category: PlaceCategory.coffee,
      ),
    ];
  }
}

class RoutePlaces implements NearbyPlacesProvider {
  @override
  Future<List<MapPlace>> nearby(
    LatLng center, {
    double radiusMeters = 1000,
  }) async => [
    for (final category in PlaceCategory.values)
      MapPlace(
        id: '${center.latitude}_${category.name}',
        title: category.label,
        point: LatLng(
          center.latitude + (category.index + 1) * .0005,
          center.longitude + .001,
        ),
        category: category,
      ),
  ];
}

void main() {
  testWidgets(
    'route keeps chargers and all place types together after selecting and panning',
    (tester) async {
      final stations = LocalStations().stations;
      final route = RoadRoute(
        distanceKm: 5,
        durationSeconds: 300,
        points: stations.map((s) => s.point).toList(),
        legDistancesKm: [5],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChargingPlacesMap(
              route: route,
              initialStations: stations,
              chargingStops: [stations.last],
              initialCenter: stations.first.point,
              stationsProvider: LocalStations(),
              placesProvider: RoutePlaces(),
              tileProvider: LocalTiles(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      List<MapMarkerItem> places() => tester
          .widget<MarkerLayer>(find.byKey(const Key('map-features-layer')))
          .markers
          .expand((m) => (m.child as MapFeatureMarker).group.items)
          .where((item) => item.place != null)
          .toList();
      expect(places().length, 18);
      final layer = tester.widget<MarkerLayer>(
        find.byKey(const Key('map-features-layer')),
      );
      final stationMarker = layer.markers.firstWhere(
        (m) => (m.child as MapFeatureMarker).group.items.any(
          (item) => item.id == 'station-1',
        ),
      );
      await tester.tap(find.byKey(stationMarker.key!));
      await tester.pumpAndSettle();
      if ((stationMarker.child as MapFeatureMarker).group.isCluster) {
        await tester.tap(find.byKey(const ValueKey('cluster-item-station-1')));
      }
      await tester.pumpAndSettle();
      expect(places().length, 18);
      expect(find.byKey(const Key('selected-map-place')), findsOneWidget);
      expect(
        tester
            .widget<PolylineLayer>(find.byType(PolylineLayer))
            .polylines
            .single
            .points,
        route.points,
      );
      await tester.drag(find.byType(FlutterMap), const Offset(-260, 0));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(places().length, greaterThanOrEqualTo(18));
      expect(tester.takeException(), isNull);
    },
  );
  Widget page(LocalPlaces places) => MaterialApp(
    home: Scaffold(
      body: ChargingPlacesMap(
        initialCenter: LatLng(41.02, 29.02),
        stationsProvider: LocalStations(),
        placesProvider: places,
        tileProvider: LocalTiles(),
      ),
    ),
  );
  testWidgets(
    'first search uses the nearest charger and detail identity does not depend on its name',
    (tester) async {
      final places = LocalPlaces();
      await tester.pumpWidget(page(places));
      await tester.pumpAndSettle();
      expect(places.queries.first, LatLng(41.02, 29.02));
      await tester.tap(find.byKey(const Key('selected-map-place')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PlaceDetailView>(find.byType(PlaceDetailView)).id,
        'ocm_2',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'moving the map discovers places at the new area and category toggles do not spend queries',
    (tester) async {
      final places = LocalPlaces();
      await tester.pumpWidget(page(places));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(FlutterMap), const Offset(-260, 0));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(places.queries.length, greaterThan(2));
      expect(
        const Distance()(places.queries.first, places.queries.last),
        greaterThan(500),
      );
      expect(
        find.text('Charging stations and places in this area'),
        findsOneWidget,
      );
      final count = places.queries.length;
      final coffee = find.widgetWithText(FilterChip, 'Coffee');
      await tester.ensureVisible(coffee);
      await tester.tap(coffee);
      await tester.pumpAndSettle();
      expect(places.queries.length, count);
      final visibleItems = tester
          .widget<MarkerLayer>(find.byKey(const Key('map-features-layer')))
          .markers
          .expand((marker) => (marker.child as MapFeatureMarker).group.items)
          .toList();
      expect(
        visibleItems.any(
          (item) => item.place?.category == PlaceCategory.coffee,
        ),
        isFalse,
      );
      expect(visibleItems.where((item) => item.station != null), hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('map controls fit a narrow screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(page(LocalPlaces()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
