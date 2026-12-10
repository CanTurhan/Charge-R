import 'drive_enums.dart';
import 'user_vehicle_profile.dart';
import '../services/range_calculator.dart';

class JourneyConditions {
  const JourneyConditions({
    this.currentChargePercent = 80,
    this.speedKph = 90,
    this.temperatureCelsius = 20,
    this.driveMode = DriveMode.normal,
    this.climateOn = false,
    this.climatePowerFactor = 1.1,
    this.minimumArrivalPercent = 10,
  });
  final double currentChargePercent, speedKph, temperatureCelsius;
  final DriveMode driveMode;
  final bool climateOn;
  final double climatePowerFactor, minimumArrivalPercent;

  double fullRangeKm(UserVehicleProfile profile) {
    if (!currentChargePercent.isFinite ||
        currentChargePercent <= 0 ||
        currentChargePercent > 100 ||
        !minimumArrivalPercent.isFinite ||
        minimumArrivalPercent < 0 ||
        minimumArrivalPercent >= 100) {
      throw ArgumentError('Invalid battery percentages');
    }
    return RangeCalculator.calculate(
      vehicle: profile.vehicle,
      speed: speedKph,
      mode: driveMode,
      climateOn: climateOn,
      chargePercent: 100,
      temperature: temperatureCelsius,
      climatePowerFactor: climatePowerFactor,
      degradationFactor: profile.degradationFactor,
    );
  }
}
