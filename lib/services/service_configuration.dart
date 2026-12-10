import 'package:flutter/foundation.dart';

/// Free provider credentials are supplied at build time. No paid provider or
/// automatic paid fallback is configured.
abstract final class ServiceConfiguration {
  static const geoapifyKey = String.fromEnvironment('CHARGER_GEOAPIFY_API_KEY');
  // Enable live services only after verifying this project's Spark/no-billing
  // state. Local emulator work never requires a paid Firebase plan.
  static const backendEnabled = bool.fromEnvironment('CHARGER_BACKEND_ENABLED');
  static const firebaseEmulatorHost = String.fromEnvironment(
    'CHARGER_FIREBASE_EMULATOR_HOST',
  );
  static bool get useEmulators => kDebugMode && firebaseEmulatorHost.isNotEmpty;
}

class DataServiceException implements Exception {
  const DataServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}
