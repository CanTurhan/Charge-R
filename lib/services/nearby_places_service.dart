import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/map_place.dart';
import 'service_configuration.dart';

abstract interface class NearbyPlacesProvider {
  Future<List<MapPlace>> nearby(LatLng center, {double radiusMeters = 1000});
}

class NearbyPlacesService implements NearbyPlacesProvider {
  static final shared = NearbyPlacesService();
  NearbyPlacesService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? ServiceConfiguration.geoapifyKey;
  final http.Client _client;
  final String _apiKey;
  final _cache = <String, (DateTime, List<MapPlace>)>{};
  final _pending = <String, Future<List<MapPlace>>>{};

  @override
  Future<List<MapPlace>> nearby(LatLng center, {double radiusMeters = 1000}) {
    if (!radiusMeters.isFinite || radiusMeters < 100 || radiusMeters > 3000) {
      throw ArgumentError('Place search radius must be 100–3000 metres.');
    }
    final key =
        '${center.latitude.toStringAsFixed(3)},${center.longitude.toStringAsFixed(3)}:$radiusMeters';
    final cached = _cache[key];
    if (cached != null &&
        DateTime.now().difference(cached.$1) < const Duration(hours: 6)) {
      return Future.value(cached.$2);
    }
    return _pending.putIfAbsent(
      key,
      () => _fetch(center, radiusMeters)
          .then((places) {
            if (_cache.length >= 100) _cache.remove(_cache.keys.first);
            _cache[key] = (DateTime.now(), places);
            return places;
          })
          .whenComplete(() {
            _pending.remove(key);
          }),
    );
  }

  Future<List<MapPlace>> _fetch(LatLng center, double radius) async {
    if (_apiKey.isEmpty) {
      throw const DataServiceException(
        'Nearby places are currently unavailable.',
      );
    }
    final uri = Uri.https('api.geoapify.com', '/v2/places', {
      'categories':
          'catering.restaurant,catering.fast_food,catering.cafe,commercial.shopping_mall',
      'filter':
          'circle:${center.longitude},${center.latitude},${radius.round()}',
      'bias': 'proximity:${center.longitude},${center.latitude}',
      'limit': '20',
      'apiKey': _apiKey,
    });
    try {
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 429) {
        throw const DataServiceException(
          'The free map quota is busy. Please try later.',
        );
      }
      if (response.statusCode != 200) throw const FormatException();
      final data = jsonDecode(response.body) as Map;
      final result = <MapPlace>[];
      for (final feature in data['features'] as List) {
        final p = feature['properties'] as Map;
        final categories = List<String>.from(p['categories'] as List? ?? []);
        final category =
            categories.any((c) => c.startsWith('commercial.shopping_mall'))
            ? PlaceCategory.shoppingMall
            : categories.any((c) => c.startsWith('catering.fast_food'))
            ? PlaceCategory.fastFood
            : categories.any((c) => c.startsWith('catering.cafe'))
            ? PlaceCategory.coffee
            : categories.any((c) => c.startsWith('catering.restaurant'))
            ? PlaceCategory.restaurant
            : null;
        final id = p['place_id'] as String?;
        final lat = p['lat'] as num?, lon = p['lon'] as num?;
        if (category == null ||
            id == null ||
            !RegExp(r'^[a-zA-Z0-9_-]{1,1200}$').hasMatch(id) ||
            lat == null ||
            lon == null) {
          continue;
        }
        if (!lat.isFinite ||
            !lon.isFinite ||
            lat.abs() > 90 ||
            lon.abs() > 180) {
          continue;
        }
        result.add(
          MapPlace(
            id: 'geo_$id',
            title: p['name'] as String? ?? category.label,
            point: LatLng(lat.toDouble(), lon.toDouble()),
            category: category,
            address: p['formatted'] as String? ?? '',
          ),
        );
      }
      return List.unmodifiable(result);
    } on DataServiceException {
      rethrow;
    } catch (_) {
      throw const DataServiceException(
        'Nearby places could not be loaded. Please try again.',
      );
    }
  }
}
