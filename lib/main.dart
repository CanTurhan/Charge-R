import 'package:flutter/material.dart';
import 'app/app.dart';
import 'data/vehicle_data.dart';
import 'services/account_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await VehicleData.load();
  await AccountService.initialize();
  runApp(const ChargeRApp());
}
