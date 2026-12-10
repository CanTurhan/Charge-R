import 'dart:math' as math;

class ChargingEstimate {
  final double batteryEnergyKwh;
  final double gridEnergyKwh;
  final double cost;

  /// Ideal constant-power estimate; does not model DC taper or temperature.
  final double idealDurationHours;

  const ChargingEstimate({
    required this.batteryEnergyKwh,
    required this.gridEnergyKwh,
    required this.cost,
    required this.idealDurationHours,
  });
}

class ChargingCalculator {
  static ChargingEstimate calculate({
    required double batteryCapacityKwh,
    required double currentSoc,
    required double targetSoc,
    required double stationPowerKw,
    required double vehiclePowerLimitKw,
    required double pricePerKwh,
    required double efficiency,
  }) {
    for (final entry in {
      'batteryCapacityKwh': batteryCapacityKwh,
      'stationPowerKw': stationPowerKw,
      'vehiclePowerLimitKw': vehiclePowerLimitKw,
    }.entries) {
      if (!entry.value.isFinite || entry.value <= 0) {
        throw ArgumentError.value(
          entry.value,
          entry.key,
          'Must be positive and finite',
        );
      }
    }
    for (final soc in [currentSoc, targetSoc]) {
      if (!soc.isFinite || soc < 0 || soc > 100) {
        throw ArgumentError.value(soc, 'SOC', 'Must be between 0 and 100');
      }
    }
    if (targetSoc < currentSoc) {
      throw ArgumentError('Target SOC must not be below current SOC');
    }
    if (!efficiency.isFinite || efficiency <= 0 || efficiency > 1) {
      throw ArgumentError.value(efficiency, 'efficiency', 'Must be in (0, 1]');
    }
    if (!pricePerKwh.isFinite || pricePerKwh < 0) {
      throw ArgumentError.value(
        pricePerKwh,
        'pricePerKwh',
        'Must be nonnegative and finite',
      );
    }
    final energy = batteryCapacityKwh * (targetSoc - currentSoc) / 100;
    final grid = energy / efficiency;
    // Both power inputs describe grid-side power; efficiency yields battery power.
    final effectivePower =
        math.min(stationPowerKw, vehiclePowerLimitKw) * efficiency;
    return ChargingEstimate(
      batteryEnergyKwh: energy,
      gridEnergyKwh: grid,
      cost: grid * pricePerKwh,
      idealDurationHours: energy / effectivePower,
    );
  }
}
