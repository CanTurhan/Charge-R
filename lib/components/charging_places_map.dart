import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../models/map_place.dart';
import '../models/road_route.dart';
import '../pages/place_detail_view.dart';
import '../services/nearby_places_service.dart';
import '../services/open_charge_map_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'data_attribution.dart';
import 'station_pin_marker.dart';

class ChargingPlacesMap extends StatefulWidget {
  const ChargingPlacesMap({
    super.key,
    this.route,
    this.initialStations = const [],
    this.initialCenter = const LatLng(41.0082, 28.9784),
    this.locateInitially = false,
    this.stationsProvider,
    this.placesProvider,
    this.tileProvider,
  });
  final RoadRoute? route;
  final List<OcmStation> initialStations;
  final LatLng initialCenter;
  final bool locateInitially;
  final ChargingStationProvider? stationsProvider;
  final NearbyPlacesProvider? placesProvider;
  final TileProvider? tileProvider;
  @override
  State<ChargingPlacesMap> createState() => _ChargingPlacesMapState();
}

class _ChargingPlacesMapState extends State<ChargingPlacesMap> {
  final _controller = MapController();
  static final _sharedPlaces = NearbyPlacesService.shared;
  late final ChargingStationProvider _stationProvider;
  late final NearbyPlacesProvider _placesProvider;
  late LatLng _center;
  LatLng? _lastQuery, _position;
  List<OcmStation> _stations = [];
  List<MapPlace> _places = [];
  final _categories = PlaceCategory.values.toSet();
  Timer? _debounce;
  int _revision = 0;
  bool _loading = false, _browsing = false;
  String? _message;
  OcmStation? _selectedStation;
  String? get _selectedTitle => _selectedStation?.title;
  @override
  void initState() {
    super.initState();
    _center = widget.initialCenter;
    _stations = widget.initialStations;
    _stationProvider = widget.stationsProvider ?? OpenChargeMapProvider();
    _placesProvider = widget.placesProvider ?? _sharedPlaces;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.locateInitially) {
        _locate();
      } else {
        _load(_center, initial: true);
      }
    });
  }

  @override
  void dispose() {
    _revision++;
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Location disabled');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Location denied');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      _center = LatLng(position.latitude, position.longitude);
      _position = _center;
      _controller.move(_center, 13);
      await _load(_center, initial: true);
    } catch (_) {
      if (!mounted) return;
      await _load(_center, initial: true);
      if (mounted) {
        setState(
          () => _message =
              'Location is unavailable. You can explore by moving the map.',
        );
      }
    }
  }

  Future<void> _load(LatLng center, {bool initial = false}) async {
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _message = null;
      _browsing = !initial;
    });
    try {
      final stations = initial && widget.initialStations.isNotEmpty
          ? widget.initialStations
          : await _stationProvider.nearby(center);
      if (!mounted || revision != _revision) return;
      _lastQuery = center;
      setState(() {
        _stations = stations;
        _places = [];
      });
      var placeCenter = center;
      OcmStation? selected;
      if (initial && stations.isNotEmpty) {
        final sorted = [...stations]
          ..sort(
            (a, b) => const Distance()(
              center,
              a.point,
            ).compareTo(const Distance()(center, b.point)),
          );
        placeCenter = sorted.first.point;
        selected = sorted.first;
      }
      setState(() => _selectedStation = selected);
      if (initial && selected != null && widget.route == null) {
        _controller.move(placeCenter, 14);
      }
      final places = await _placesProvider.nearby(placeCenter);
      if (!mounted || revision != _revision) return;
      setState(() {
        _places = places;
      });
    } catch (_) {
      if (mounted && revision == _revision) {
        setState(
          () => _message =
              'Some map information could not be loaded. Try again later.',
        );
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  void _moved(MapCamera camera, bool gesture) {
    if (!gesture) return;
    _center = camera.center;
    _debounce?.cancel();
    if (_lastQuery != null && const Distance()(_lastQuery!, _center) < 500) {
      return;
    }
    _revision++;
    _debounce = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) _load(_center);
    });
  }

  Future<void> _stationSelected(OcmStation station) async {
    _debounce?.cancel();
    final revision = ++_revision;
    _controller.move(station.point, 14);
    setState(() {
      _selectedStation = station;
      _browsing = false;
      _loading = true;
      _message = null;
      _places = [];
    });
    try {
      final places = await _placesProvider.nearby(station.point);
      if (mounted && revision == _revision) setState(() => _places = places);
    } catch (_) {
      if (mounted && revision == _revision) {
        setState(() => _message = 'Nearby places could not be loaded.');
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  IconData _icon(PlaceCategory category) => switch (category) {
    PlaceCategory.restaurant => Icons.restaurant,
    PlaceCategory.fastFood => Icons.fastfood,
    PlaceCategory.coffee => Icons.local_cafe,
    PlaceCategory.shoppingMall => Icons.shopping_bag,
  };
  void _openPlace(MapPlace place) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          PlaceDetailView(id: place.id, title: place.title, point: place.point),
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Wrap(
          spacing: 6,
          children: [
            for (final category in PlaceCategory.values)
              FilterChip(
                label: Text(category.label),
                selected: _categories.contains(category),
                onSelected: (selected) => setState(() {
                  if (selected) {
                    _categories.add(category);
                  } else {
                    _categories.remove(category);
                  }
                }),
              ),
          ],
        ),
      ),
      if (_loading) const LinearProgressIndicator(),
      if (_message != null)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            _message!,
            style: AppTextStyles.caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          _browsing
              ? 'Places within 1 km of map centre'
              : _selectedTitle == null
              ? 'Select a station to explore nearby places'
              : 'Places within 1 km of $_selectedTitle',
          style: AppTextStyles.caption,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: _center,
                initialZoom: 12,
                initialCameraFit: widget.route == null
                    ? null
                    : CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(widget.route!.points),
                        padding: const EdgeInsets.all(28),
                      ),
                onPositionChanged: _moved,
              ),
              children: [
                TileLayer(
                  tileProvider: widget.tileProvider,
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.can.charger',
                ),
                if (widget.route != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: widget.route!.points,
                        strokeWidth: 4,
                        color: AppColors.accent,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    if (_position != null)
                      Marker(
                        point: _position!,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.my_location,
                          color: AppColors.accent,
                          size: 32,
                        ),
                      ),
                    for (final station in _stations)
                      Marker(
                        point: station.point,
                        width: 48,
                        height: 56,
                        child: GestureDetector(
                          onTap: () => _stationSelected(station),
                          onLongPress: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PlaceDetailView(
                                id: 'ocm_${station.id}',
                                title: station.title,
                                point: station.point,
                                station: station,
                              ),
                            ),
                          ),
                          child: const StationPinMarker(size: 38),
                        ),
                      ),
                    for (final place in _places.where(
                      (p) => _categories.contains(p.category),
                    ))
                      Marker(
                        point: place.point,
                        width: 40,
                        height: 40,
                        child: IconButton(
                          tooltip: place.title,
                          icon: Icon(
                            _icon(place.category),
                            color: AppColors.accent,
                          ),
                          onPressed: () => _openPlace(place),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      if (_selectedTitle != null && !_browsing)
        TextButton(
          onPressed: () {
            final station = _selectedStation;
            if (station != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlaceDetailView(
                    id: 'ocm_${station.id}',
                    title: station.title,
                    point: station.point,
                    station: station,
                  ),
                ),
              );
            }
          },
          child: Text(
            '$_selectedTitle · Details & reviews',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            onPressed: _loading ? null : _locate,
            icon: const Icon(Icons.my_location),
            label: const Text('My location'),
          ),
          TextButton.icon(
            onPressed: _loading ? null : () => _load(_controller.camera.center),
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh area'),
          ),
        ],
      ),
      const DataAttribution(),
    ],
  );
}
