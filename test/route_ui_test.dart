import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:charge_r/models/journey_conditions.dart';
import 'package:charge_r/models/map_place.dart';
import 'package:charge_r/models/user_vehicle_profile.dart';
import 'package:charge_r/models/vehicle_model.dart';
import 'package:charge_r/pages/route_planner_view.dart';
import 'package:charge_r/services/geocoding_service.dart';
import 'package:charge_r/services/route_planner.dart';
import 'package:charge_r/services/service_configuration.dart';

class RecordingGeocoder extends GeocodingService {
  final requests = <String>[];
  @override
  Future<String?> reverseGeocode(LatLng point) async => 'Kadıköy, İstanbul';
  @override
  Future<List<PlaceSuggestion>> searchSuggestions(
    String query, {
    int limit = 6,
  }) async => [
    PlaceSuggestion(displayName: 'Old start', point: LatLng(41, 29)),
  ];
  @override
  Future<LatLng?> addressToLatLng(String address) async {
    requests.add(address);
    return address == 'New start' ? LatLng(42, 30) : LatLng(43, 31);
  }
}

class RecordingPlanner extends RoutePlannerService {
  LatLng? receivedStart;
  UserVehicleProfile? receivedProfile;
  JourneyConditions? receivedConditions;
  @override
  Future<RoutePlanResult> plan({
    required LatLng start,
    required LatLng destination,
    required int stopsRequested,
    required UserVehicleProfile profile,
    required JourneyConditions conditions,
    Set<PlaceCategory> preferredPlaces = const {},
  }) async {
    receivedStart = start;
    receivedProfile = profile;
    receivedConditions = conditions;
    throw const DataServiceException('Test provider unavailable');
  }
}

void main() {
  testWidgets(
    'current location is resolved immediately and shows the start address',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RoutePlannerView(
              loadProfile: () async => null,
              geocoder: RecordingGeocoder(),
              locate: () async => LatLng(40.99, 29.03),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('use-current-start')));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const Key('route-start')),
      );
      expect(field.controller!.text, 'Kadıköy, İstanbul');
      expect(find.byKey(const Key('current-start-location')), findsOneWidget);
      expect(find.text('40.99000, 29.03000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a late location response cannot replace a manually entered start',
    (tester) async {
      final location = Completer<LatLng>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RoutePlannerView(
              loadProfile: () async => null,
              geocoder: RecordingGeocoder(),
              locate: () => location.future,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('use-current-start')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('route-start')), 'Ankara');
      location.complete(LatLng(40.99, 29.03));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('route-start')))
            .controller!
            .text,
        'Ankara',
      );
      expect(find.byKey(const Key('current-start-location')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('location denial leaves manual start entry available', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoutePlannerView(
            loadProfile: () async => null,
            locate: () async => throw StateError('Permission denied'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('use-current-start')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('route-start')), 'Ankara');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('route-start')))
          .controller!
          .text,
      'Ankara',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'missing saved vehicle disables planning and offers the Profile tab',
    (tester) async {
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RoutePlannerView(
              loadProfile: () async => null,
              onOpenProfile: () => opened = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Profile'));
      expect(opened, isTrue);
      await tester.scrollUntilVisible(
        find.byKey(const Key('plan-route')),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester
            .widget<ElevatedButton>(find.byKey(const Key('plan-route')))
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets('editing a chosen address discards its old coordinate', (
    tester,
  ) async {
    final geocoder = RecordingGeocoder(), planner = RecordingPlanner();
    const profile = UserVehicleProfile(
      vehicle: VehicleModel(
        brand: 'Test',
        model: 'EV',
        version: '60',
        batteryCapacity: 60,
        baseConsumption: 20,
      ),
      vehicleYear: 2025,
      mileageKm: 5000,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoutePlannerView(
            geocoder: geocoder,
            planner: planner,
            loadProfile: () async => profile,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('route-start')), 'Old');
    await tester.tap(find.byTooltip('Search start address'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Old start'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('route-start')), 'New start');
    await tester.enterText(
      find.byKey(const Key('route-destination')),
      'Destination',
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('plan-route')),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('plan-route')));
    await tester.pumpAndSettle();
    expect(geocoder.requests, contains('New start'));
    expect(planner.receivedStart, LatLng(42, 30));
    expect(planner.receivedProfile, same(profile));
    expect(planner.receivedConditions?.currentChargePercent, 80);
    expect(tester.takeException(), isNull);
  });
}
