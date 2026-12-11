import 'dart:ui';
import 'package:latlong2/latlong.dart';
import '../models/map_place.dart';
import '../services/open_charge_map_service.dart';

class MapMarkerItem {
  const MapMarkerItem.station(OcmStation value) : station = value, place = null;
  const MapMarkerItem.place(MapPlace value) : place = value, station = null;
  final OcmStation? station;
  final MapPlace? place;
  String get id =>
      station != null ? 'station-${station!.id}' : 'place-${place!.id}';
  LatLng get point => station?.point ?? place!.point;
  String get title => station?.title ?? place!.title;
}

class MapMarkerGroup {
  MapMarkerGroup(List<MapMarkerItem> members)
    : items = List.unmodifiable(members);
  final List<MapMarkerItem> items;
  bool get isCluster => items.length > 1;
  bool get hasCharging => items.any((item) => item.station != null);
  String get id => isCluster ? 'group-${items.first.id}' : items.single.id;
  // Keep the group on an actual feature; mixed groups prefer a charger.
  LatLng get point => items.first.point;
}

/// Screen-space grouping is recomputed as the map zooms. Original coordinates
/// and identities remain available in every group, including co-located venues.
List<MapMarkerGroup> groupMapMarkers(
  List<MapMarkerItem> input, {
  required Offset Function(LatLng) project,
  double separation = 88,
}) {
  if (input.isEmpty) return const [];
  final items = [...input]
    ..sort((a, b) {
      if ((a.station != null) != (b.station != null)) {
        return a.station != null ? -1 : 1;
      }
      return a.id.compareTo(b.id);
    });
  final groups = <List<MapMarkerItem>>[];
  final anchors = <Offset>[];
  final cells = <(int, int), List<int>>{};
  for (final item in items) {
    final point = project(item.point);
    final x = (point.dx / separation).floor(),
        y = (point.dy / separation).floor();
    var nearest = -1;
    var nearestSquared = separation * separation;
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        for (final index in cells[(x + dx, y + dy)] ?? const <int>[]) {
          final squared = (anchors[index] - point).distanceSquared;
          if (squared < nearestSquared) {
            nearest = index;
            nearestSquared = squared;
          }
        }
      }
    }
    if (nearest >= 0) {
      groups[nearest].add(item);
    } else {
      cells.putIfAbsent((x, y), () => []).add(groups.length);
      anchors.add(point);
      groups.add([item]);
    }
  }
  return groups.map(MapMarkerGroup.new).toList();
}
