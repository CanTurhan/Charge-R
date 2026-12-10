import 'package:flutter_test/flutter_test.dart';
import 'package:charge_r/services/charging_calculator.dart';

void main() {
  ChargingEstimate estimate({
    double current = 20,
    double target = 80,
    double efficiency = 0.9,
    double price = 10,
    double battery = 60,
    double station = 100,
    double vehicle = 50,
  }) => ChargingCalculator.calculate(
    batteryCapacityKwh: battery,
    currentSoc: current,
    targetSoc: target,
    stationPowerKw: station,
    vehiclePowerLimitKw: vehicle,
    pricePerKwh: price,
    efficiency: efficiency,
  );

  test('accounts for losses, price and vehicle power limit', () {
    final result = estimate();
    expect(result.batteryEnergyKwh, closeTo(36, 1e-9));
    expect(result.gridEnergyKwh, closeTo(40, 1e-9));
    expect(result.cost, closeTo(400, 1e-9));
    expect(result.idealDurationHours, closeTo(0.8, 1e-9));
  });
  test('station power can be the limiting factor', () {
    expect(estimate(station: 25).idealDurationHours, closeTo(1.6, 1e-9));
  });
  test('unchanged SOC requires no charging', () {
    final result = estimate(current: 80);
    expect(result.batteryEnergyKwh, 0);
    expect(result.cost, 0);
    expect(result.idealDurationHours, 0);
  });
  test('rejects invalid SOC and descending charge', () {
    for (final soc in [-1.0, 101.0, double.nan, double.infinity]) {
      expect(() => estimate(current: soc), throwsArgumentError);
      expect(() => estimate(target: soc), throwsArgumentError);
    }
    expect(() => estimate(current: 90), throwsArgumentError);
  });
  test('rejects invalid battery and powers', () {
    for (final value in [0.0, -1.0, double.nan, double.infinity]) {
      expect(() => estimate(battery: value), throwsArgumentError);
      expect(() => estimate(station: value), throwsArgumentError);
      expect(() => estimate(vehicle: value), throwsArgumentError);
    }
  });
  test('rejects invalid efficiency and price; permits free charging', () {
    for (final value in [0.0, -1.0, 1.01, double.nan, double.infinity]) {
      expect(() => estimate(efficiency: value), throwsArgumentError);
    }
    for (final value in [-1.0, double.nan, double.infinity]) {
      expect(() => estimate(price: value), throwsArgumentError);
    }
    expect(estimate(price: 0).cost, 0);
  });
}
