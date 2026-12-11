import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:charge_r/models/vehicle_model.dart';
import 'package:charge_r/models/user_vehicle_profile.dart';
import 'package:charge_r/models/journey_conditions.dart';
import 'package:charge_r/models/map_place.dart';
import 'package:charge_r/models/road_route.dart';
import 'package:charge_r/models/drive_enums.dart';
import 'package:charge_r/services/directions_service.dart';
import 'package:charge_r/services/open_charge_map_service.dart';
import 'package:charge_r/services/route_planner.dart';
import 'package:charge_r/services/nearby_places_service.dart';

class FakeRoads implements RoadRouteProvider {
  FakeRoads(this.routes);
  final List<RoadRoute> routes;
  final calls = <List<LatLng>>[];
  @override
  Future<RoadRoute> route(List<LatLng> waypoints) async {
    calls.add(waypoints);
    return routes.removeAt(0);
  }
}

class FakeStations implements ChargingStationProvider {
  FakeStations(this.stations);
  final List<OcmStation> stations;
  final centers = <LatLng>[];
  @override
  Future<List<OcmStation>> nearby(LatLng center, {double radiusKm = 20}) async {
    centers.add(center);
    return stations;
  }
}

class PreferencePlaces implements NearbyPlacesProvider {
  @override
  Future<List<MapPlace>> nearby(
    LatLng center, {
    double radiusMeters = 1000,
  }) async => center.latitude > 1
      ? [
          MapPlace(
            id: 'cafe',
            title: 'Cafe',
            point: center,
            category: PlaceCategory.coffee,
          ),
        ]
      : const [];
}

void main() {
  const car = VehicleModel(
    brand: 'Test',
    model: '60',
    version: 'EV',
    batteryCapacity: 60,
    baseConsumption: 20,
  );
  final profile = UserVehicleProfile(
    vehicle: car,
    vehicleYear: DateTime.now().year,
    mileageKm: 0,
  );
  final start = LatLng(0, 0), end = LatLng(1, 1), stationPoint = LatLng(1, 0);
  RoadRoute road(List<double> legs) => RoadRoute(
    distanceKm: legs.fold(0, (a, b) => a + b),
    durationSeconds: 3600,
    points: [start, stationPoint, end],
    legDistancesKm: legs,
  );
  Future<RoutePlanResult> plan(
    FakeRoads roads,
    FakeStations stations, {
    int stops = 1,
    double charge = 80,
  }) => RoutePlannerService(directions: roads, stations: stations).plan(
    start: start,
    destination: end,
    stopsRequested: stops,
    profile: profile,
    conditions: JourneyConditions(currentChargePercent: charge),
  );
  test('conditions and saved battery health determine full range', () {
    expect(const JourneyConditions().fullRangeKm(profile), closeTo(300, 0.001));
    expect(
      const JourneyConditions(temperatureCelsius: 0).fullRangeKm(profile),
      closeTo(240, 0.001),
    );
    expect(
      const JourneyConditions(
        driveMode: DriveMode.sport,
        climateOn: true,
      ).fullRangeKm(profile),
      lessThan(300),
    );
    for (final charge in [double.nan, -1.0, 101.0]) {
      expect(
        () => JourneyConditions(
          currentChargePercent: charge,
        ).fullRangeKm(profile),
        throwsArgumentError,
      );
    }
  });
  test('uses actual station road legs and reports remaining energy', () async {
    final roads = FakeRoads([
      road([450]),
      road([200, 255]),
    ]);
    final stations = FakeStations([
      OcmStation(id: 1, title: 'Station', point: stationPoint),
    ]);
    final result = await plan(roads, stations);
    expect(result.ok, isTrue);
    expect(result.totalDistanceKm, 455);
    expect(result.initialRangeKm, 240);
    expect(result.stops.single.departPercent, 95);
    expect(result.estimatedArrivalPercent, closeTo(10, 0.001));
    expect(result.estimatedRemainingRangeKm, closeTo(30, 0.001));
    expect(roads.calls.last, [start, stationPoint, end]);
    expect(
      stations.centers.any((p) => p.longitude == 0 || p.latitude == 1),
      isTrue,
    );
  });
  test('low starting battery increases the minimum required stops', () async {
    final result = await plan(
      FakeRoads([
        road([450]),
      ]),
      FakeStations([]),
      charge: 20,
    );
    expect(result.ok, isFalse);
    expect(result.requiredStopsMin, 2);
  });
  test(
    'rejects an unreachable first detour even if direct-route arithmetic fits',
    () async {
      final result = await plan(
        FakeRoads([
          road([250]),
          road([230, 80]),
        ]),
        FakeStations([
          OcmStation(id: 1, title: 'Station', point: stationPoint),
        ]),
      );
      expect(result.ok, isFalse);
      expect(result.message, contains('leg exceeds'));
    },
  );
  test('does not clamp an impossible charging target to 100 percent', () async {
    final result = await plan(
      FakeRoads([
        road([250]),
        road([10, 310]),
      ]),
      FakeStations([OcmStation(id: 1, title: 'Station', point: stationPoint)]),
    );
    expect(result.ok, isFalse);
    expect(result.message, contains('cannot be reached'));
  });
  test('short journey supports zero stops with actual starting SOC', () async {
    final result = await plan(
      FakeRoads([
        road([100]),
      ]),
      FakeStations([]),
      stops: 0,
    );
    expect(result.ok, isTrue);
    expect(result.stops, isEmpty);
    expect(result.estimatedArrivalPercent, closeTo(46.6667, 0.001));
  });
  test(
    'missing stations fail rather than invent a successful charging plan',
    () async {
      final result = await plan(
        FakeRoads([
          road([250]),
        ]),
        FakeStations([]),
      );
      expect(result.ok, isFalse);
      expect(result.message, contains('No charging station'));
    },
  );
  test('sampling follows road geometry rather than a straight line', () {
    final halfway = road([200]).pointAtFraction(0.5);
    expect(halfway.latitude, closeTo(1, 0.001));
    expect(halfway.longitude, closeTo(0, 0.001));
  });
  test(
    'selected cafe preference ranks stations with a real nearby cafe',
    () async {
      final preferredStation = OcmStation(
        id: 2,
        title: 'Cafe charger',
        point: LatLng(1.001, 0),
      );
      final result =
          await RoutePlannerService(
            directions: FakeRoads([
              road([450]),
              road([200, 255]),
            ]),
            stations: FakeStations([
              OcmStation(id: 1, title: 'Nearest charger', point: stationPoint),
              preferredStation,
            ]),
            places: PreferencePlaces(),
          ).plan(
            start: start,
            destination: end,
            stopsRequested: 1,
            profile: profile,
            conditions: const JourneyConditions(),
            preferredPlaces: {PlaceCategory.coffee},
          );
      expect(result.ok, isTrue);
      expect(result.stops.single.station.id, preferredStation.id);
      expect(result.stops.single.nearbyPlaces.single.title, 'Cafe');
    },
  );
}
