import 'dart:math';
import 'package:latlong2/latlong.dart';
import '../models/journey_conditions.dart';
import '../models/road_route.dart';
import '../models/user_vehicle_profile.dart';
import 'directions_service.dart';
import 'open_charge_map_service.dart';

class PlannedStop {
  const PlannedStop({
    required this.station,
    required this.arrivalPercent,
    required this.departPercent,
    required this.legDistanceKm,
  });
  final OcmStation station;
  final double arrivalPercent;
  final int departPercent;
  final double legDistanceKm;
}

class RoutePlanResult {
  const RoutePlanResult({
    required this.ok,
    required this.route,
    required this.fullRangeKm,
    required this.initialRangeKm,
    required this.requestedStops,
    required this.requiredStopsMin,
    required this.arrivalPercentTarget,
    required this.estimatedArrivalPercent,
    required this.stops,
    required this.corridorStations,
    this.message,
  });
  final bool ok;
  final String? message;
  final RoadRoute route;
  final double fullRangeKm, initialRangeKm, estimatedArrivalPercent;
  final int requestedStops, requiredStopsMin, arrivalPercentTarget;
  final List<PlannedStop> stops;
  final List<OcmStation> corridorStations;
  double get totalDistanceKm => route.distanceKm;
  double get estimatedRemainingRangeKm =>
      max(0, fullRangeKm * estimatedArrivalPercent / 100);
}

class RoutePlannerService {
  RoutePlannerService({
    RoadRouteProvider? directions,
    ChargingStationProvider? stations,
  }) : _directions = directions ?? DirectionsService(),
       _stations = stations ?? OpenChargeMapProvider();
  final RoadRouteProvider _directions;
  final ChargingStationProvider _stations;

  Future<RoutePlanResult> plan({
    required LatLng start,
    required LatLng destination,
    required int stopsRequested,
    required UserVehicleProfile profile,
    required JourneyConditions conditions,
  }) async {
    if (stopsRequested < 0 || stopsRequested > 8) {
      throw ArgumentError('Choose 0–8 charging stops.');
    }
    final full = conditions.fullRangeKm(profile);
    final road = await _directions.route([start, destination]);
    final reserve = conditions.minimumArrivalPercent;
    final firstCapacity =
        full * max(0, conditions.currentChargePercent - reserve) / 100;
    final nextCapacity = full * (100 - reserve) / 100;
    final minimum = max(
      0,
      ((road.distanceKm - firstCapacity) / nextCapacity).ceil(),
    );
    final directArrival =
        conditions.currentChargePercent - road.distanceKm / full * 100;
    RoutePlanResult result(
      bool ok,
      String? message, {
      RoadRoute? route,
      List<PlannedStop> stops = const [],
      List<OcmStation> stations = const [],
      double? arrival,
    }) => RoutePlanResult(
      ok: ok,
      route: route ?? road,
      fullRangeKm: full,
      initialRangeKm: full * conditions.currentChargePercent / 100,
      requestedStops: stopsRequested,
      requiredStopsMin: minimum,
      arrivalPercentTarget: reserve.round(),
      estimatedArrivalPercent: arrival ?? directArrival,
      stops: List.unmodifiable(stops),
      corridorStations: List.unmodifiable(stations),
      message: message,
    );
    if (stopsRequested < minimum) {
      return result(
        false,
        'Energy estimate requires at least $minimum charging stop(s).',
      );
    }
    final discovered = <int, OcmStation>{};
    // At most five corridor samples, with bounded additional stop lookups.
    // Samples follow the road geometry, not a line between the addresses.
    final sampleCount = min(5, max(1, (road.distanceKm / 100).ceil()));
    for (var i = 0; i < sampleCount; i++) {
      final point = road.pointAtFraction((i + 0.5) / sampleCount);
      for (final s in await _stations.nearby(point, radiusKm: 15)) {
        discovered[s.id] = s;
      }
    }
    if (stopsRequested == 0) {
      return result(true, null, stations: discovered.values.toList());
    }
    final chosen = <OcmStation>[];
    final firstWeight = max(0.01, conditions.currentChargePercent - reserve);
    final laterWeight = 100 - reserve;
    final totalWeight = firstWeight + laterWeight * stopsRequested;
    const distance = Distance();
    for (var i = 0; i < stopsRequested; i++) {
      final sample = road.pointAtFraction(
        (firstWeight + laterWeight * i) / totalWeight,
      );
      // Only one extra search if the bounded corridor sample has no candidate.
      var candidates = discovered.values
          .where((s) => !chosen.any((c) => c.id == s.id))
          .toList();
      if (candidates.isEmpty) {
        for (final s in await _stations.nearby(sample, radiusKm: 15)) {
          discovered[s.id] = s;
        }
        candidates = discovered.values
            .where((s) => !chosen.any((c) => c.id == s.id))
            .toList();
      }
      if (candidates.isEmpty) {
        return result(
          false,
          'No charging station was found for this plan.',
          stations: discovered.values.toList(),
        );
      }
      candidates.sort(
        (a, b) =>
            distance(sample, a.point).compareTo(distance(sample, b.point)),
      );
      chosen.add(candidates.first);
    }
    // Road legs through the actual stations include access roads and detours.
    final routed = await _directions.route([
      start,
      ...chosen.map((s) => s.point),
      destination,
    ]);
    final stops = <PlannedStop>[];
    var charge = conditions.currentChargePercent;
    for (var leg = 0; leg < routed.legDistancesKm.length; leg++) {
      final km = routed.legDistancesKm[leg];
      final arrival = charge - km / full * 100;
      if (arrival < reserve - 0.001) {
        return result(
          false,
          'A charging leg exceeds the estimated battery range. Try more stops or a different station.',
          route: routed,
          stops: stops,
          stations: discovered.values.toList(),
          arrival: arrival,
        );
      }
      if (leg < chosen.length) {
        final needed = (routed.legDistancesKm[leg + 1] / full * 100 + reserve)
            .ceil();
        if (needed > 100) {
          return result(
            false,
            'The next road leg cannot be reached with one charge.',
            route: routed,
            stops: stops,
            stations: discovered.values.toList(),
            arrival: arrival,
          );
        }
        final departure = max(arrival.ceil(), needed);
        stops.add(
          PlannedStop(
            station: chosen[leg],
            arrivalPercent: arrival,
            departPercent: departure,
            legDistanceKm: km,
          ),
        );
        charge = departure.toDouble();
      } else {
        return result(
          true,
          null,
          route: routed,
          stops: stops,
          stations: discovered.values.toList(),
          arrival: arrival,
        );
      }
    }
    throw StateError('Route has no final leg');
  }
}
