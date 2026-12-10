import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/vehicle_data.dart';
import '../models/user_vehicle_profile.dart';
import '../models/vehicle_model.dart';
import 'account_service.dart';
import 'user_preferences.dart';

abstract final class VehicleProfileRepository {
  static Future<UserVehicleProfile?> load() async {
    await VehicleData.load();
    final uid = AccountService.user?.uid;
    final local = await UserPreferences.loadVehicleProfile(
      VehicleData.vehicles,
    );
    if (uid == null) return local;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 8));
      if (AccountService.user?.uid != uid) return null;
      final value = doc.data()?['vehicle'];
      if (value is! Map) return local;
      final vehicle = VehicleData.vehicles
          .where(
            (v) =>
                v.brand == value['brand'] &&
                v.model == value['model'] &&
                v.version == value['version'],
          )
          .firstOrNull;
      final year = value['year'], mileage = value['mileageKm'];
      if (vehicle == null || year is! int || mileage is! int) return local;
      await UserPreferences.saveVehicleProfile(
        vehicle: vehicle,
        year: year,
        km: mileage,
        notify: false,
      );
      return UserVehicleProfile(
        vehicle: vehicle,
        vehicleYear: year,
        mileageKm: mileage,
      );
    } catch (_) {
      return AccountService.user?.uid == uid ? local : null;
    }
  }

  static Future<void> save({
    required VehicleModel vehicle,
    required int year,
    required int km,
  }) async {
    final uid = AccountService.user?.uid;
    if (uid != null) {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'vehicle': {
          'brand': vehicle.brand,
          'model': vehicle.model,
          'version': vehicle.version,
          'year': year,
          'mileageKm': km,
        },
      }, SetOptions(merge: true));
      if (AccountService.user?.uid != uid) return;
    }
    await UserPreferences.saveVehicleProfile(
      vehicle: vehicle,
      year: year,
      km: km,
    );
  }
}
