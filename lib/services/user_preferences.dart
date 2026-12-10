import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_vehicle_profile.dart';
import '../models/vehicle_model.dart';

class UserPreferences {
  static String? _uid;
  static final changes = ValueNotifier<int>(0);
  static const _legacyKeys = [
    'vehicle_brand',
    'vehicle_model',
    'vehicle_version',
    'vehicle_year',
    'vehicle_km',
  ];
  static String _key(String key, String? uid) =>
      uid == null ? key : 'account.$uid.$key';
  static void setAccountScope(String? uid) {
    if (_uid == uid) return;
    _uid = uid;
    changes.value++;
  }

  static Future<void> saveVehicleProfile({
    required VehicleModel vehicle,
    required int year,
    required int km,
    bool notify = true,
  }) async {
    if (year < 1980 || year > DateTime.now().year || km < 0 || km > 2000000) {
      throw ArgumentError('Invalid vehicle year or mileage');
    }
    final uid = _uid;
    final prefs = await SharedPreferences.getInstance();
    // One write prevents a partially saved brand/year combination. Older guest
    // keys remain available for migration and are never copied into an account.
    final saved = await prefs.setString(
      _key('vehicle_profile.v2', uid),
      jsonEncode({
        'brand': vehicle.brand,
        'model': vehicle.model,
        'version': vehicle.version,
        'year': year,
        'mileageKm': km,
      }),
    );
    if (!saved) throw StateError('Vehicle profile could not be saved');
    if (notify && _uid == uid) changes.value++;
  }

  static Future<UserVehicleProfile?> loadVehicleProfile(
    List<VehicleModel> allVehicles,
  ) async {
    final uid = _uid;
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString(_key('vehicle_profile.v2', uid));
      final Map data = raw != null
          ? jsonDecode(raw) as Map
          : {
              'brand': prefs.getString(_key(_legacyKeys[0], uid)),
              'model': prefs.getString(_key(_legacyKeys[1], uid)),
              'version': prefs.getString(_key(_legacyKeys[2], uid)),
              'year': prefs.getInt(_key(_legacyKeys[3], uid)),
              'mileageKm': prefs.getInt(_key(_legacyKeys[4], uid)),
            };
      final year = data['year'], km = data['mileageKm'];
      if (_uid != uid ||
          year is! int ||
          km is! int ||
          year < 1980 ||
          year > DateTime.now().year ||
          km < 0 ||
          km > 2000000) {
        return null;
      }
      for (final vehicle in allVehicles) {
        if (vehicle.brand == data['brand'] &&
            vehicle.model == data['model'] &&
            vehicle.version == data['version']) {
          return UserVehicleProfile(
            vehicle: vehicle,
            vehicleYear: year,
            mileageKm: km,
          );
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static Future<void> removeAccountProfile(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in [..._legacyKeys, 'vehicle_profile.v2']) {
      await prefs.remove(_key(key, uid));
    }
    if (_uid == uid) changes.value++;
  }
}
