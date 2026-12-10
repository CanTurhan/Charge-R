import 'package:flutter/material.dart';
import '../components/charging_places_map.dart';
import '../theme/text_styles.dart';

class StationsView extends StatelessWidget {
  const StationsView({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Stations', style: AppTextStyles.headline),
        ),
        const Expanded(child: ChargingPlacesMap(locateInitially: true)),
      ],
    ),
  );
}
