import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/map_place.dart';
import '../theme/colors.dart';
import '../utils/map_marker_layout.dart';
import 'place_pin_marker.dart';
import 'station_pin_marker.dart';

class MapFeatureMarker extends StatelessWidget {
  const MapFeatureMarker({
    super.key,
    required this.group,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.stopNumber,
  });
  final MapMarkerGroup group;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final int? stopNumber;

  @override
  Widget build(BuildContext context) {
    final categories = <PlaceCategory>{
      for (final item in group.items)
        if (item.place != null) item.place!.category,
    };
    final label = group.isCluster
        ? context.t('{count} places · Tap to explore', {
            'count': group.items.length,
          })
        : '${context.t(group.items.single.station != null ? 'Charging' : group.items.single.place!.category.label)}: ${group.items.single.title}';
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPress: onLongPress,
          child: group.isCluster
              ? Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: selected
                            ? Colors.white
                            : group.hasCharging
                            ? AppColors.charging
                            : AppColors.border,
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 5,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (group.hasCharging)
                          const Icon(
                            Icons.bolt_rounded,
                            color: AppColors.charging,
                            size: 20,
                          ),
                        for (final category in categories.take(
                          group.hasCharging ? 1 : 2,
                        ))
                          Padding(
                            padding: const EdgeInsets.only(right: 3),
                            child: Icon(
                              category.icon,
                              color: category.color,
                              size: 16,
                            ),
                          ),
                        const SizedBox(width: 3),
                        Text(
                          '${group.items.length}',
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : group.items.single.station != null
              ? StationPinMarker(
                  size: 39,
                  selected: selected,
                  stopNumber: stopNumber,
                  station: group.items.single.station,
                )
              : PlacePinMarker(
                  category: group.items.single.place!.category,
                  selected: selected,
                ),
        ),
      ),
    );
  }
}
