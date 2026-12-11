import 'package:flutter/material.dart';
import '../services/open_charge_map_service.dart';
import '../theme/colors.dart';

class StationPinMarker extends StatelessWidget {
  const StationPinMarker({
    super.key,
    this.size = 42,
    this.selected = false,
    this.stopNumber,
    this.station,
  });
  final double size;
  final bool selected;
  final int? stopNumber;
  final OcmStation? station;
  Color get markerColor => station == null
      ? AppColors.charging
      : !station!.hasChargingTypeData
      ? const Color(0xFF7D8792)
      : station!.isDc
      ? const Color(0xFF9B6BFF)
      : const Color(0xFFFF6F61);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * .82,
    height: size * 1.18,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          top: size * .60,
          child: Container(
            width: size * .20,
            height: size * .47,
            decoration: BoxDecoration(
              color: markerColor,
              borderRadius: BorderRadius.circular(size),
              boxShadow: const [
                BoxShadow(color: Colors.black38, blurRadius: 3),
              ],
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: size * .82,
          height: size * .82,
          decoration: BoxDecoration(
            color: markerColor.withValues(alpha: .17),
            shape: BoxShape.circle,
            border: Border.all(
              color: markerColor.withValues(alpha: .72),
              width: 2,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: markerColor.withValues(alpha: .34),
                      blurRadius: 12,
                    ),
                  ]
                : const [],
          ),
          child: Padding(
            padding: EdgeInsets.all(size * .105),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? Colors.white : markerColor,
                  width: 2.4,
                ),
              ),
              child: Center(
                child: stopNumber != null
                    ? Text(
                        '$stopNumber',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: size * .32,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : station != null
                    ? Text(
                        station!.chargingType,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: markerColor,
                          fontSize: size * .21,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : Icon(
                        Icons.bolt_rounded,
                        color: AppColors.charging,
                        size: size * .43,
                      ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
