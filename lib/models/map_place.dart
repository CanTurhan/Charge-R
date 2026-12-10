import 'package:latlong2/latlong.dart';

enum PlaceCategory { restaurant, fastFood, coffee, shoppingMall }

extension PlaceCategoryLabel on PlaceCategory {
  String get label => switch (this) {
    PlaceCategory.restaurant => 'Restaurant',
    PlaceCategory.fastFood => 'Fast food',
    PlaceCategory.coffee => 'Coffee',
    PlaceCategory.shoppingMall => 'Shopping mall',
  };
}

class MapPlace {
  const MapPlace({
    required this.id,
    required this.title,
    required this.point,
    required this.category,
    this.address = '',
  });
  final String id, title, address;
  final LatLng point;
  final PlaceCategory category;
}
