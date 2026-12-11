import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:charge_r/models/map_place.dart';
import 'package:charge_r/services/directions_service.dart';
import 'package:charge_r/services/nearby_places_service.dart';
import 'package:charge_r/services/open_charge_map_service.dart';
import 'package:charge_r/services/service_configuration.dart';

void main() {
  test(
    'routing validates road geometry and caches duplicate requests',
    () async {
      var calls = 0;
      final provider = DirectionsService(
        apiKey: 'test',
        client: MockClient((request) async {
          calls++;
          expect(
            request.url.queryParameters['waypoints'],
            '41.0,29.0|40.0,30.0',
          );
          return http.Response(
            jsonEncode({
              'features': [
                {
                  'properties': {
                    'distance': 120000,
                    'time': 5000,
                    'legs': [
                      {'distance': 120000},
                    ],
                  },
                  'geometry': {
                    'type': 'MultiLineString',
                    'coordinates': [
                      [
                        [29, 41],
                        [29.5, 40.5],
                        [30, 40],
                      ],
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      final points = [LatLng(41, 29), LatLng(40, 30)];
      expect((await provider.route(points)).distanceKm, 120);
      expect((await provider.route(points)).points.length, 3);
      expect(calls, 1);
    },
  );
  test(
    'provider failure never becomes straight-line driving distance',
    () async {
      final provider = DirectionsService(
        apiKey: 'test',
        client: MockClient((_) async => http.Response('no', 503)),
      );
      await expectLater(
        provider.route([LatLng(41, 29), LatLng(40, 30)]),
        throwsA(isA<DataServiceException>()),
      );
    },
  );
  test('a free-quota rejection has no paid fallback or retry loop', () async {
    var calls = 0;
    final provider = DirectionsService(
      apiKey: 'test',
      client: MockClient((_) async {
        calls++;
        return http.Response('', 429);
      }),
    );
    await expectLater(
      provider.route([LatLng(41, 29), LatLng(40, 30)]),
      throwsA(isA<DataServiceException>()),
    );
    expect(calls, 1);
  });
  test(
    'nearby categories use one bounded query and coalesce repeated requests',
    () async {
      var calls = 0;
      final provider = NearbyPlacesService(
        apiKey: 'test',
        client: MockClient((request) async {
          calls++;
          expect(request.url.queryParameters['limit'], '40');
          expect(
            request.url.queryParameters['categories'],
            contains('entertainment'),
          );
          expect(
            request.url.queryParameters['filter'],
            'circle:29.0,41.0,1000',
          );
          return http.Response(
            jsonEncode({
              'features': [
                for (final p in [
                  ['a', 'catering.restaurant'],
                  ['b', 'catering.fast_food'],
                  ['c', 'catering.cafe.coffee_shop'],
                  ['d', 'commercial.shopping_mall'],
                  ['e', 'commercial.supermarket'],
                  ['f', 'entertainment.cinema'],
                ])
                  {
                    'properties': {
                      'place_id': p[0],
                      'name': p[0],
                      'lat': 41,
                      'lon': 29,
                      'categories': [p[1]],
                    },
                  },
                {
                  'properties': {
                    'place_id': 'bad/path',
                    'lat': 41,
                    'lon': 29,
                    'categories': ['catering.restaurant'],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      final values = await Future.wait([
        provider.nearby(LatLng(41, 29)),
        provider.nearby(LatLng(41, 29)),
      ]);
      expect(calls, 1);
      expect(values.first.map((p) => p.category).toSet(), {
        PlaceCategory.food,
        PlaceCategory.coffee,
        PlaceCategory.shopping,
        PlaceCategory.market,
        PlaceCategory.entertainment,
      });
      expect((await provider.nearby(LatLng(41, 29))).length, 6);
      expect(calls, 1);
    },
  );
  test(
    'missing place credential produces an honest unavailable state',
    () async {
      final provider = NearbyPlacesService(
        apiKey: '',
        client: MockClient((_) async => throw StateError('must not call')),
      );
      await expectLater(
        provider.nearby(LatLng(41, 29)),
        throwsA(isA<DataServiceException>()),
      );
    },
  );
  test('zero latitude/longitude is a valid station coordinate', () {
    final station = OcmStation.fromJson({
      'ID': 1,
      'AddressInfo': {'Title': 'Equator', 'Latitude': 0, 'Longitude': 0},
    });
    expect(station.point, LatLng(0, 0));
    expect(
      () => OcmStation.fromJson({
        'ID': 1,
        'AddressInfo': {'Latitude': 999, 'Longitude': 0},
      }),
      throwsFormatException,
    );
  });
}
