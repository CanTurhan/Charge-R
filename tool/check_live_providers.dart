// Explicit live check, separate from the offline test suite. Uses three small
// provider requests against public sample locations, never account/user data.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:charge_r/services/directions_service.dart';
import 'package:charge_r/services/geocoding_service.dart';
import 'package:charge_r/services/nearby_places_service.dart';
import 'package:charge_r/services/service_configuration.dart';

void main() {
  test(
    'live Geoapify responses work through the app providers',
    () async {
      if (!const bool.fromEnvironment('CHARGER_LIVE_PROVIDER_CHECK')) {
        fail(
          'Enable CHARGER_LIVE_PROVIDER_CHECK explicitly for this live check.',
        );
      }
      expect(ServiceConfiguration.geoapifyKey.isNotEmpty, isTrue);
      final client = http.Client();
      addTearDown(client.close);
      final addresses = await GeocodingService(
        client: client,
      ).searchSuggestions('Taksim Istanbul', limit: 1);
      expect(addresses, isNotEmpty);
      final route = await DirectionsService(
        client: client,
      ).route([const LatLng(41.0369, 28.9850), const LatLng(41.0256, 28.9741)]);
      expect(route.distanceKm, greaterThan(0));
      expect(route.points.length, greaterThan(2));
      expect(route.legDistancesKm.length, 1);
      final places = await NearbyPlacesService(
        client: client,
      ).nearby(const LatLng(41.0369, 28.9850));
      expect(places, isNotEmpty);
      expect(places.length, lessThanOrEqualTo(20));
      expect(places.every((p) => p.id.startsWith('geo_')), isTrue);
      final result = {
        'checkedAt': DateTime.now().toUtc().toIso8601String(),
        'result': 'passed',
        'geocodingResults': addresses.length,
        'roadDistanceKm': route.distanceKm,
        'routePoints': route.points.length,
        'nearbyPlaces': places.length,
        'backendEnabled': ServiceConfiguration.backendEnabled,
      };
      await Directory('build').create(recursive: true);
      await File('build/charge-r-services-validation.json').writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(result)}\n',
      );
      // Do not print request URLs, credentials or provider response bodies.
      stdout.writeln(jsonEncode(result));
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
