import 'package:flutter/material.dart';
import '../models/map_place.dart';
import '../theme/colors.dart';

extension PlaceCategoryStyle on PlaceCategory {
  IconData get icon => switch (this) {
    PlaceCategory.food => Icons.restaurant_rounded,
    PlaceCategory.shopping => Icons.shopping_bag_rounded,
    PlaceCategory.market => Icons.local_grocery_store_rounded,
    PlaceCategory.restroom => Icons.wc_rounded,
    PlaceCategory.restArea => Icons.park_rounded,
    PlaceCategory.petFriendly => Icons.pets_rounded,
    PlaceCategory.familyFriendly => Icons.family_restroom_rounded,
    PlaceCategory.entertainment => Icons.local_activity_rounded,
    PlaceCategory.coffee => Icons.local_cafe_rounded,
  };
  Color get color => switch (this) {
    PlaceCategory.food => const Color(0xFFF48765),
    PlaceCategory.shopping => const Color(0xFF88B4F8),
    PlaceCategory.market => const Color(0xFF65B987),
    PlaceCategory.restroom => const Color(0xFF57A9D0),
    PlaceCategory.restArea => const Color(0xFF68B987),
    PlaceCategory.petFriendly => const Color(0xFFE59868),
    PlaceCategory.familyFriendly => const Color(0xFFD8759B),
    PlaceCategory.entertainment => const Color(0xFFC7A3EF),
    PlaceCategory.coffee => const Color(0xFFCCA989),
  };
}

class PlacePinMarker extends StatelessWidget {
  const PlacePinMarker({
    super.key,
    required this.category,
    this.selected = false,
  });
  final PlaceCategory category;
  final bool selected;
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: selected ? 39 : 32,
      height: selected ? 39 : 32,
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? Colors.white : category.color,
          width: 2,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 2)),
        ],
      ),
      child: Icon(category.icon, size: 18, color: category.color),
    ),
  );
}
