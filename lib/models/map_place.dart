import 'package:latlong2/latlong.dart';

enum PlaceCategory {
  coffee,
  food,
  shopping,
  market,
  restroom,
  restArea,
  petFriendly,
  familyFriendly,
  entertainment,
}

extension PlaceCategoryLabel on PlaceCategory {
  String get label => switch (this) {
    PlaceCategory.food => 'Food',
    PlaceCategory.shopping => 'Shopping',
    PlaceCategory.market => 'Market',
    PlaceCategory.restroom => 'Restroom',
    PlaceCategory.restArea => 'Rest area',
    PlaceCategory.petFriendly => 'Pet friendly',
    PlaceCategory.familyFriendly => 'Family friendly',
    PlaceCategory.entertainment => 'Entertainment',
    PlaceCategory.coffee => 'Coffee',
  };
  bool get matchesDiscoveryFilter => switch (this) {
    _ => true,
  };
  PlaceCategory get discoveryFilter => switch (this) {
    _ => this,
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
