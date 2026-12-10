import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:charge_r/models/vehicle_model.dart';
import 'package:charge_r/services/user_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const first = VehicleModel(
    brand: 'A',
    model: 'One',
    version: 'EV',
    batteryCapacity: 60,
    baseConsumption: 20,
  );
  const second = VehicleModel(
    brand: 'B',
    model: 'Two',
    version: 'EV',
    batteryCapacity: 80,
    baseConsumption: 20,
  );
  const cars = [first, second];
  setUp(() {
    UserPreferences.setAccountScope(null);
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => UserPreferences.setAccountScope(null));
  test(
    'retains old guest profile without silently copying it into an account',
    () async {
      SharedPreferences.setMockInitialValues({
        'vehicle_brand': 'A',
        'vehicle_model': 'One',
        'vehicle_version': 'EV',
        'vehicle_year': 2025,
        'vehicle_km': 12000,
      });
      expect(
        (await UserPreferences.loadVehicleProfile(cars))?.vehicle.brand,
        'A',
      );
      UserPreferences.setAccountScope('alice');
      expect(await UserPreferences.loadVehicleProfile(cars), isNull);
      await UserPreferences.saveVehicleProfile(
        vehicle: second,
        year: 2025,
        km: 3000,
      );
      UserPreferences.setAccountScope('bob');
      expect(await UserPreferences.loadVehicleProfile(cars), isNull);
      UserPreferences.setAccountScope(null);
      expect(
        (await UserPreferences.loadVehicleProfile(cars))?.vehicle.brand,
        'A',
      );
      UserPreferences.setAccountScope('alice');
      expect(
        (await UserPreferences.loadVehicleProfile(cars))?.vehicle.brand,
        'B',
      );
    },
  );
  test('a profile is stored as one consistent vehicle/year document', () async {
    await Future.wait([
      UserPreferences.saveVehicleProfile(vehicle: first, year: 2024, km: 10000),
      UserPreferences.saveVehicleProfile(vehicle: second, year: 2025, km: 2000),
    ]);
    final result = (await UserPreferences.loadVehicleProfile(cars))!;
    expect(
      result.vehicle.brand == 'A'
          ? result.mileageKm == 10000 && result.vehicleYear == 2024
          : result.mileageKm == 2000 && result.vehicleYear == 2025,
      isTrue,
    );
  });
  test(
    'corrupt cached profile is preserved and never shown as a valid vehicle',
    () async {
      SharedPreferences.setMockInitialValues({'vehicle_profile.v2': 'broken'});
      expect(await UserPreferences.loadVehicleProfile(cars), isNull);
      expect(
        (await SharedPreferences.getInstance()).getString('vehicle_profile.v2'),
        'broken',
      );
    },
  );
  test('account removal preserves other accounts and guest data', () async {
    await UserPreferences.saveVehicleProfile(vehicle: first, year: 2025, km: 1);
    UserPreferences.setAccountScope('alice');
    await UserPreferences.saveVehicleProfile(
      vehicle: second,
      year: 2025,
      km: 2,
    );
    await UserPreferences.removeAccountProfile('alice');
    expect(await UserPreferences.loadVehicleProfile(cars), isNull);
    UserPreferences.setAccountScope(null);
    expect(
      (await UserPreferences.loadVehicleProfile(cars))?.vehicle.brand,
      'A',
    );
  });
}
