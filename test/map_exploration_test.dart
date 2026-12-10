import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:charge_r/components/charging_places_map.dart';
import 'package:charge_r/models/map_place.dart';
import 'package:charge_r/pages/place_detail_view.dart';
import 'package:charge_r/services/nearby_places_service.dart';
import 'package:charge_r/services/open_charge_map_service.dart';

class LocalTiles extends TileProvider {
  @override
  ImageProvider getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j6sUAAAAASUVORK5CYII=',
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

void main() {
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
      await tester.tap(find.text('Same title · Details & reviews'));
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
      expect(places.queries.length, greaterThan(1));
      expect(
        const Distance()(places.queries.first, places.queries.last),
        greaterThan(500),
      );
      expect(find.text('Places within 1 km of map centre'), findsOneWidget);
      final count = places.queries.length;
      await tester.tap(find.widgetWithText(FilterChip, 'Coffee'));
      await tester.pumpAndSettle();
      expect(places.queries.length, count);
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
