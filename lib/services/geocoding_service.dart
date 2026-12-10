import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'service_configuration.dart';

class PlaceSuggestion {
  const PlaceSuggestion({required this.displayName, required this.point});
  final String displayName;
  final LatLng point;
}

class GeocodingService {
  GeocodingService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _key = apiKey ?? ServiceConfiguration.geoapifyKey;
  final http.Client _client;
  final String _key;
  final _searchCache = <String, List<PlaceSuggestion>>{};
  final _reverseCache = <String, String?>{};

  Future<List<PlaceSuggestion>> searchSuggestions(
    String query, {
    int limit = 6,
  }) async {
    final text = query.trim();
    if (text.length < 3) return [];
    if (_key.isEmpty) {
      throw const DataServiceException(
        'Address search is currently unavailable.',
      );
    }
    if (_searchCache.containsKey(text)) return _searchCache[text]!;
    try {
      final response = await _client
          .get(
            Uri.https('api.geoapify.com', '/v1/geocode/search', {
              'text': text,
              'format': 'json',
              'limit': limit.clamp(1, 6).toString(),
              'apiKey': _key,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 429) {
        throw const DataServiceException(
          'The free map quota is busy. Please try later.',
        );
      }
      if (response.statusCode != 200) throw const FormatException();
      final data = jsonDecode(response.body) as Map;
      final result = <PlaceSuggestion>[];
      for (final p in data['results'] as List) {
        final lat = p['lat'] as num, lon = p['lon'] as num;
        if (lat.isFinite &&
            lon.isFinite &&
            lat.abs() <= 90 &&
            lon.abs() <= 180) {
          result.add(
            PlaceSuggestion(
              displayName: p['formatted'] as String,
              point: LatLng(lat.toDouble(), lon.toDouble()),
            ),
          );
        }
      }
      if (_searchCache.length >= 60) {
        _searchCache.remove(_searchCache.keys.first);
      }
      _searchCache[text] = result;
      return result;
    } on DataServiceException {
      rethrow;
    } catch (_) {
      throw const DataServiceException(
        'Address search failed. Please try again.',
      );
    }
  }

  Future<LatLng?> addressToLatLng(String address) async {
    final result = await searchSuggestions(address);
    return result.isEmpty ? null : result.first.point;
  }

  Future<String?> reverseGeocode(LatLng point) async {
    if (_key.isEmpty) return null;
    final key =
        '${point.latitude.toStringAsFixed(3)},${point.longitude.toStringAsFixed(3)}';
    if (_reverseCache.containsKey(key)) return _reverseCache[key];
    try {
      final response = await _client
          .get(
            Uri.https('api.geoapify.com', '/v1/geocode/reverse', {
              'lat': '${point.latitude}',
              'lon': '${point.longitude}',
              'format': 'json',
              'apiKey': _key,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body) as Map;
      final list = data['results'] as List;
      final name = list.isEmpty ? null : list.first['formatted'] as String?;
      if (_reverseCache.length >= 60) {
        _reverseCache.remove(_reverseCache.keys.first);
      }
      _reverseCache[key] = name;
      return name;
    } catch (_) {
      return null;
    }
  }
}
