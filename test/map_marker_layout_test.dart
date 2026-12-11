import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:charge_r/models/map_place.dart';
import 'package:charge_r/services/open_charge_map_service.dart';
import 'package:charge_r/utils/map_marker_layout.dart';

void main() {
  test(
    'a long chain of venues stays in local groups instead of one sprawling cluster',
    () {
      final chain = [
        for (var i = 0; i < 20; i++)
          MapMarkerItem.place(
            MapPlace(
              id: 'point-$i',
              title: 'Cafe $i',
              point: LatLng(41, 29 + i * .001),
              category: PlaceCategory.coffee,
            ),
          ),
      ];
      final groups = groupMapMarkers(
        chain,
        project: (p) => Offset((p.longitude - 29) * 40000, 0),
      );
      expect(groups.length, greaterThan(4));
      for (final group in groups) {
        for (final item in group.items) {
          expect(
            ((item.point.longitude - group.point.longitude) * 40000).abs(),
            lessThan(88),
          );
        }
      }
    },
  );
  final points = <MapMarkerItem>[
    MapMarkerItem.station(
      OcmStation(id: 1, title: 'Charger', point: LatLng(41, 29)),
    ),
    for (final category in PlaceCategory.values)
      MapMarkerItem.place(
        MapPlace(
          id: category.name,
          title: category.label,
          point: LatLng(41.001 + category.index * .001, 29.001),
          category: category,
        ),
      ),
  ];
  Offset project(LatLng p) =>
      Offset((p.longitude - 29) * 10000, (p.latitude - 41) * 10000);

  test(
    'overlapping chargers and all place categories stay selectable in one group',
    () {
      final groups = groupMapMarkers(points, project: project);
      expect(groups, isNotEmpty);
      expect(groups.any((group) => group.hasCharging), isTrue);
      expect(
        groups.expand((group) => group.items).map((item) => item.id).toSet(),
        points.map((item) => item.id).toSet(),
      );
    },
  );

  test(
    'zooming separates nearby points without changing their identities or coordinates',
    () {
      final groups = groupMapMarkers(points, project: (p) => project(p) * 10);
      expect(groups.length, greaterThan(1));
      final items = groups.expand((group) => group.items).toList();
      expect(
        items.map((item) => item.id).toSet(),
        points.map((item) => item.id).toSet(),
      );
      for (final original in points) {
        expect(
          items.singleWhere((item) => item.id == original.id).point,
          original.point,
        );
      }
    },
  );

  test(
    'clustering is deterministic and preserves exactly co-located venues',
    () {
      final sameLocation = [
        for (final category in PlaceCategory.values)
          MapMarkerItem.place(
            MapPlace(
              id: category.name,
              title: category.label,
              point: LatLng(41, 29),
              category: category,
            ),
          ),
      ];
      final firstGroups = groupMapMarkers(sameLocation, project: project);
      final first = firstGroups.expand((group) => group.items).toList();
      final reordered = groupMapMarkers(
        sameLocation.reversed.toList(),
        project: project,
      ).expand((group) => group.items).toList();
      expect(first, hasLength(PlaceCategory.values.length));
      expect(
        first.map((item) => item.id).toSet(),
        reordered.map((item) => item.id).toSet(),
      );
      expect(first.map((item) => item.point).toSet(), {LatLng(41, 29)});
    },
  );
}
