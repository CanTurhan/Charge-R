import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'service_configuration.dart';

abstract interface class ChargingStationProvider {
  Future<List<OcmStation>> nearby(LatLng center, {double radiusKm = 20});
}

class OpenChargeMapProvider implements ChargingStationProvider {
  @override
  Future<List<OcmStation>> nearby(LatLng center, {double radiusKm = 20}) =>
      OpenChargeMapService.fetchNearby(
        lat: center.latitude,
        lng: center.longitude,
        distanceKm: radiusKm,
      );
}

class OcmStation {
  final int id;
  final String title;
  final LatLng point;
  final List<String> connectors;
  final double? maximumPowerKw;
  final String? operatorName;
  final String? address;

  OcmStation({
    required this.id,
    required this.title,
    required this.point,
    this.connectors = const [],
    this.maximumPowerKw,
    this.operatorName,
    this.address,
  });
  bool get isDc =>
      (maximumPowerKw ?? 0) >= 50 ||
      connectors.any(
        (c) =>
            c.toLowerCase().contains('ccs') ||
            c.toLowerCase().contains('chademo'),
      );
  bool get hasChargingTypeData => maximumPowerKw != null || connectors.isNotEmpty;
  bool get isAc => hasChargingTypeData && !isDc;
  String get chargingType => isDc ? 'DC' : isAc ? 'AC' : 'EV';

  factory OcmStation.fromJson(Map<String, dynamic> json) {
    final addr = json['AddressInfo'];
    final id = json['ID'] as int?;
    final lat = addr?['Latitude'] as num?, lon = addr?['Longitude'] as num?;
    if (id == null ||
        id <= 0 ||
        lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180) {
      throw const FormatException('Invalid charging station');
    }
    final connections = json['Connections'] as List? ?? [];
    final powers =
        connections
            .map((c) => c['PowerKW'])
            .whereType<num>()
            .where((kw) => kw.isFinite && kw > 0)
            .map((kw) => kw.toDouble())
            .toList()
          ..sort();

    return OcmStation(
      id: id,
      title: addr?['Title'] ?? 'Charging Station',
      point: LatLng(lat.toDouble(), lon.toDouble()),
      connectors: connections
          .map((c) => c['ConnectionType']?['Title'])
          .whereType<String>()
          .toSet()
          .toList(),
      maximumPowerKw: powers.isEmpty ? null : powers.last,
      operatorName: json['OperatorInfo']?['Title'] as String?,
      address: [
        addr?['AddressLine1'],
        addr?['Town'],
        addr?['Postcode'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(', '),
    );
  }
}

class OpenChargeMapService {
  static final _cache = <String, (DateTime, List<OcmStation>)>{};
  static const String _baseUrl = 'https://api.openchargemap.io/v3/poi';
  static const String _apiKey = '2cc876c2-52a7-42a3-ac65-7230575d189b';

  static Future<List<OcmStation>> fetchNearby({
    required double lat,
    required double lng,
    double distanceKm = 20,
    int maxResults = 50,
  }) async {
    final cacheKey =
        '${lat.toStringAsFixed(3)},${lng.toStringAsFixed(3)}:$distanceKm:$maxResults';
    final cached = _cache[cacheKey];
    if (cached != null &&
        DateTime.now().difference(cached.$1) < const Duration(minutes: 10)) {
      return cached.$2;
    }
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'output': 'json',
        'latitude': lat.toString(),
        'longitude': lng.toString(),
        'distance': distanceKm.toString(),
        'distanceunit': 'KM',
        'maxresults': maxResults.toString(),
        'compact': 'false',
        'verbose': 'false',
        'statusid': '50',
      },
    );

    final res = await http
        .get(
          uri,
          headers: {'X-API-Key': _apiKey, 'User-Agent': 'Charge-R Flutter App'},
        )
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      throw const DataServiceException(
        'Charging stations could not be loaded. Please try again.',
      );
    }

    final List data = jsonDecode(res.body);

    final stations = <OcmStation>[];
    for (final value in data) {
      try {
        stations.add(
          OcmStation.fromJson(Map<String, dynamic>.from(value as Map)),
        );
      } on FormatException {
        continue;
      }
    }
    if (_cache.length >= 100) _cache.remove(_cache.keys.first);
    _cache[cacheKey] = (DateTime.now(), List.unmodifiable(stations));
    return stations;
  }

  static Future<OcmStation?> findClosestStation({
    required double lat,
    required double lng,
  }) async {
    final list = await fetchNearby(
      lat: lat,
      lng: lng,
      distanceKm: 30,
      maxResults: 1,
    );

    if (list.isEmpty) return null;
    return list.first;
  }
}
