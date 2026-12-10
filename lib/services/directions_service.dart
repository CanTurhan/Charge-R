import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/road_route.dart';
import 'service_configuration.dart';

abstract interface class RoadRouteProvider {
  Future<RoadRoute> route(List<LatLng> waypoints);
}

class DirectionsService implements RoadRouteProvider {
  DirectionsService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? ServiceConfiguration.geoapifyKey;
  final http.Client _client;
  final String _apiKey;
  final _cache = <String, RoadRoute>{};

  @override
  Future<RoadRoute> route(List<LatLng> waypoints) async {
    if (_apiKey.isEmpty) {
      throw const DataServiceException(
        'Road directions are currently unavailable.',
      );
    }
    if (waypoints.length < 2 ||
        waypoints.length > 10 ||
        waypoints.any(
          (p) =>
              !p.latitude.isFinite ||
              !p.longitude.isFinite ||
              p.latitude.abs() > 90 ||
              p.longitude.abs() > 180,
        )) {
      throw ArgumentError('Provide between 2 and 10 valid waypoints.');
    }
    final key = waypoints.map((p) => '${p.latitude},${p.longitude}').join('|');
    if (_cache.containsKey(key)) return _cache[key]!;
    final uri = Uri.https('api.geoapify.com', '/v1/routing', {
      'waypoints': key,
      'mode': 'drive',
      'apiKey': _apiKey,
    });
    try {
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 429) {
        throw const DataServiceException(
          'The free map quota is busy. Please try later.',
        );
      }
      if (response.statusCode != 200) throw const FormatException();
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final feature = (data['features'] as List).first as Map;
      final properties = feature['properties'] as Map;
      final geometry = feature['geometry'] as Map;
      final lines = geometry['type'] == 'MultiLineString'
          ? geometry['coordinates'] as List
          : [geometry['coordinates']];
      final points = <LatLng>[];
      for (final line in lines) {
        for (final coordinate in line as List) {
          final pair = coordinate as List;
          points.add(
            LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble()),
          );
        }
      }
      final legs = properties['legs'] as List;
      if (legs.length != waypoints.length - 1) throw const FormatException();
      final result = RoadRoute(
        distanceKm: (properties['distance'] as num).toDouble() / 1000,
        durationSeconds: (properties['time'] as num).toDouble(),
        points: points,
        legDistancesKm: legs
            .map((l) => (l['distance'] as num).toDouble() / 1000)
            .toList(),
      );
      if (_cache.length >= 40) _cache.remove(_cache.keys.first);
      _cache[key] = result;
      return result;
    } on DataServiceException {
      rethrow;
    } catch (_) {
      throw const DataServiceException(
        'A road route could not be loaded. Please try again.',
      );
    }
  }
}
