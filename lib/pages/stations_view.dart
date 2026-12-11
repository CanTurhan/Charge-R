import 'package:flutter/material.dart';
import '../components/charging_places_map.dart';

class StationsView extends StatelessWidget {
  const StationsView({super.key});
  @override
  Widget build(BuildContext context) => const SafeArea(
    bottom: false,
    child: ChargingPlacesMap(locateInitially: true),
  );
}
