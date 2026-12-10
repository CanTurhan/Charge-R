import '../models/vehicle_model.dart';
import '../models/drive_enums.dart';

class RangeCalculator {
  static double calculate({
    required VehicleModel vehicle,
    required double speed,
    required DriveMode mode,
    required bool climateOn,
    required double chargePercent,
    required double temperature,
    required double climatePowerFactor,
    double degradationFactor = 1.0,
  }) {
    _validate(vehicle, degradationFactor);
    if (!speed.isFinite ||
        speed <= 0 ||
        speed > 250 ||
        !chargePercent.isFinite ||
        chargePercent < 0 ||
        chargePercent > 100 ||
        !temperature.isFinite ||
        temperature < -50 ||
        temperature > 60 ||
        !climatePowerFactor.isFinite ||
        climatePowerFactor < 1 ||
        climatePowerFactor > 2) {
      throw ArgumentError('Invalid driving conditions');
    }
    final usableEnergy =
        vehicle.batteryCapacity * degradationFactor * (chargePercent / 100);

    final speedFactor = _speedFactor(speed);
    final modeFactor = _modeFactor(mode);
    final tempFactor = _temperatureFactor(temperature);
    final climateFactor = climateOn ? climatePowerFactor : 1.0;

    final effectiveConsumption =
        vehicle.baseConsumption *
        speedFactor *
        modeFactor *
        tempFactor *
        climateFactor;

    return (usableEnergy / effectiveConsumption) * 100;
  }

  // Baseline estimate, not a measured or guaranteed battery range.
  static double fullRangeKm({
    required VehicleModel vehicle,
    required double degradationFactor,
  }) {
    _validate(vehicle, degradationFactor);
    final usableKwh = vehicle.batteryCapacity * degradationFactor;
    return (usableKwh / vehicle.baseConsumption) * 100;
  }

  static void _validate(VehicleModel vehicle, double degradationFactor) {
    if (!vehicle.batteryCapacity.isFinite ||
        vehicle.batteryCapacity <= 0 ||
        !vehicle.baseConsumption.isFinite ||
        vehicle.baseConsumption <= 0 ||
        !degradationFactor.isFinite ||
        degradationFactor <= 0 ||
        degradationFactor > 1) {
      throw ArgumentError('Invalid vehicle energy data');
    }
  }

  static double _speedFactor(double speed) {
    if (speed <= 90) return 1.0;
    if (speed <= 110) return 1.1;
    return 1.25;
  }

  static double _modeFactor(DriveMode mode) {
    switch (mode) {
      case DriveMode.eco:
        return 0.9;
      case DriveMode.normal:
        return 1.0;
      case DriveMode.sport:
        return 1.15;
    }
  }

  static double _temperatureFactor(double temp) {
    if (temp <= 0) return 1.25;
    if (temp <= 10) return 1.15;
    if (temp <= 30) return 1.0;
    if (temp <= 40) return 1.1;
    return 1.2;
  }
}
