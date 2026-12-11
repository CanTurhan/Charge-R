import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../l10n/app_localizations.dart';
import '../models/map_place.dart';
import '../models/road_route.dart';
import '../pages/place_detail_view.dart';
import '../services/app_settings.dart';
import '../services/geocoding_service.dart';
import '../services/map_discovery_service.dart';
import '../services/nearby_places_service.dart';
import '../services/service_configuration.dart';
import '../services/open_charge_map_service.dart';
import '../theme/colors.dart';
import '../utils/map_marker_layout.dart';
import 'map_feature_marker.dart';
import 'data_attribution.dart';
import 'place_pin_marker.dart';
import 'station_pin_marker.dart';

class ChargingPlacesMap extends StatefulWidget {
  const ChargingPlacesMap({
    super.key,
    this.route,
    this.initialStations = const [],
    this.chargingStops = const [],
    this.currentPosition,
    this.initialCenter = const LatLng(41.0082, 28.9784),
    this.locateInitially = false,
    this.stationsProvider,
    this.placesProvider,
    this.tileProvider,
  });
  final RoadRoute? route;
  final List<OcmStation> initialStations, chargingStops;
  final LatLng initialCenter;
  final LatLng? currentPosition;
  final bool locateInitially;
  final ChargingStationProvider? stationsProvider;
  final NearbyPlacesProvider? placesProvider;
  final TileProvider? tileProvider;
  @override
  State<ChargingPlacesMap> createState() => _ChargingPlacesMapState();
}

class _ChargingPlacesMapState extends State<ChargingPlacesMap> {
  final _controller = MapController();
  final _searchController = TextEditingController();
  final _geocoder = GeocodingService();
  late final ChargingStationProvider _stationProvider;
  late final NearbyPlacesProvider _placesProvider;
  late final MapDiscoveryService _discovery;
  late LatLng _center;
  LatLng? _lastQuery, _position;
  List<OcmStation> _stations = [];
  final _places = <String, MapPlace>{};
  static const _filterCategories = [
    PlaceCategory.coffee,
    PlaceCategory.food,
    PlaceCategory.shopping,
    PlaceCategory.market,
    PlaceCategory.restroom,
    PlaceCategory.restArea,
    PlaceCategory.petFriendly,
    PlaceCategory.familyFriendly,
  ];
  final _categories = _filterCategories.toSet();
  bool _allCategories = true;
  bool _showAc = true, _showDc = true;
  bool _searching = false;
  bool _showStations = true, _loading = false, _locating = false;
  bool _browsing = false, _partial = false;
  Timer? _debounce;
  int _revision = 0;
  String? _message;
  OcmStation? _selectedStation;
  MapPlace? _selectedPlace;

  @override
  void initState() {
    super.initState();
    _center = widget.initialCenter;
    _position = widget.currentPosition;
    _stations = _onRoute(widget.initialStations);
    _stationProvider = widget.stationsProvider ?? OpenChargeMapProvider();
    _placesProvider = widget.placesProvider ?? NearbyPlacesService.shared;
    _discovery = MapDiscoveryService(_placesProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.locateInitially) {
        _locate();
      } else {
        _load(_center, initial: true);
      }
    });
  }

  List<OcmStation> _onRoute(List<OcmStation> stations) => widget.route == null
      ? stations
      : stations
            .where(
              (s) =>
                  widget.chargingStops.any((stop) => stop.id == s.id) ||
                  widget.route!.distanceToMeters(s.point) <= 5000,
            )
            .toList();

  @override
  void dispose() {
    _revision++;
    _debounce?.cancel();
    _searchController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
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
      setState(() => _position = LatLng(position.latitude, position.longitude));
      _center = _position!;
      _controller.move(_center, 14);
      await _load(_center);
    } catch (_) {
      if (!mounted) return;
      if (_lastQuery == null) await _load(_center, initial: true);
      if (mounted) {
        setState(
          () => _message =
              'Location is unavailable. You can explore by moving the map.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _load(LatLng center, {bool initial = false}) async {
    _debounce?.cancel();
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _message = null;
      _browsing = !initial;
    });
    var stations = initial && widget.initialStations.isNotEmpty
        ? widget.initialStations
        : <OcmStation>[];
    var stationFailed = false;
    if (stations.isEmpty) {
      try {
        stations = await _stationProvider.nearby(center);
      } catch (_) {
        stationFailed = true;
      }
    }
    if (!mounted || revision != _revision) return;
    stations = _onRoute(stations);
    _lastQuery = center;
    setState(() {
      _stations = widget.route == null
          ? stations
          : {
              for (final s in [..._stations, ...stations]) s.id: s,
            }.values.toList();
      if (widget.route == null) _places.clear();
      _selectedStation = null;
      _selectedPlace = null;
      if (initial && widget.route == null && stations.isNotEmpty) {
        final sorted = [...stations]
          ..sort(
            (a, b) => const Distance()(
              center,
              a.point,
            ).compareTo(const Distance()(center, b.point)),
          );
        _selectedStation = sorted.first;
      }
      if (stationFailed) {
        _message = 'Some map information could not be loaded. Try again later.';
      }
    });
    final found = await _discovery.discover(
      center: center,
      stations: stations,
      route: initial ? widget.route : null,
      priorityStations: initial ? widget.chargingStops : const [],
      isCurrent: () => mounted && revision == _revision,
    );
    if (!mounted || revision != _revision) return;
    setState(() {
      _places.addEntries(
        found.places
            .where(
              (place) =>
                  widget.route == null ||
                  _stations.any(
                    (station) =>
                        const Distance()(station.point, place.point) <= 1000,
                  ),
            )
            .map((p) => MapEntry(p.id, p)),
      );
      _partial = found.partial;
      if (found.failed) _message = 'Nearby places could not be loaded.';
      _loading = false;
    });
    if (initial && widget.route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && revision == _revision) _fitRoute();
      });
    }
  }

  Future<void> _searchPlace() async {
    final query = _searchController.text.trim();
    if (query.isEmpty || _searching) return;
    setState(() => _searching = true);
    try {
      final point = await _geocoder.addressToLatLng(query);
      if (!mounted) return;
      if (point == null) {
        setState(
          () => _message = 'No addresses found. Try a more specific search.',
        );
        return;
      }
      _center = point;
      _controller.move(point, 14);
      await _load(point);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Address search could not be completed. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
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
    _debounce = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) _load(_center);
    });
  }

  Future<void> _stationSelected(OcmStation station) async {
    _debounce?.cancel();
    final revision = ++_revision;
    _controller.move(
      station.point,
      _controller.camera.zoom < 15 ? 15 : _controller.camera.zoom,
    );
    setState(() {
      _selectedStation = station;
      _selectedPlace = null;
      _browsing = false;
      _loading = true;
      _message = null;
    });
    try {
      final places = await _placesProvider.nearby(station.point);
      if (!mounted || revision != _revision) return;
      setState(() => _places.addEntries(places.map((p) => MapEntry(p.id, p))));
    } catch (_) {
      if (mounted && revision == _revision) {
        setState(() => _message = 'Nearby places could not be loaded.');
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  void _openDetail() {
    final station = _selectedStation, place = _selectedPlace;
    if (station == null && place == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlaceDetailView(
          id: station != null ? 'ocm_${station.id}' : place!.id,
          title: station?.title ?? place!.title,
          point: station?.point ?? place!.point,
          station: station,
        ),
      ),
    );
  }

  void _selectItem(MapMarkerItem item) {
    final station = item.station;
    if (station != null) {
      _stationSelected(station);
    } else {
      _controller.move(
        item.point,
        _controller.camera.zoom < 15 ? 15 : _controller.camera.zoom,
      );
      setState(() {
        _selectedPlace = item.place;
        _selectedStation = null;
      });
    }
  }

  Future<void> _openGroup(MapMarkerGroup group) async {
    final items = [...group.items]
      ..sort((a, b) {
        if ((a.station != null) != (b.station != null)) {
          return a.station != null ? -1 : 1;
        }
        return a.title.compareTo(b.title);
      });
    final selected = await showModalBottomSheet<MapMarkerItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t('Places in this area'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      context.t('{count} stations · {places} places', {
                        'count': items
                            .where((item) => item.station != null)
                            .length,
                        'places': items
                            .where((item) => item.place != null)
                            .length,
                      }),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, index) {
                    final item = items[index];
                    return ListTile(
                      key: ValueKey('cluster-item-${item.id}'),
                      leading: SizedBox(
                        width: 40,
                        height: 44,
                        child: item.station != null
                            ? StationPinMarker(size: 32, station: item.station)
                            : PlacePinMarker(category: item.place!.category),
                      ),
                      title: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        context.t(
                          item.station != null
                              ? 'Charging'
                              : item.place!.category.label,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(sheetContext, item),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _controller.move(
                      group.point,
                      (_controller.camera.zoom + 2).clamp(3, 18),
                    );
                  },
                  icon: const Icon(Icons.zoom_in_rounded),
                  label: Text(context.t('Zoom in')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null) _selectItem(selected);
  }

  Widget _featureLayer() {
    final items = <MapMarkerItem>[
      if (_showStations)
        for (final station in _stations)
          if (station.isDc
              ? _showDc
              : station.isAc
              ? _showAc
              : (_showAc || _showDc))
            MapMarkerItem.station(station),
      for (final place in _places.values.where(
        (p) =>
            _allCategories || _categories.contains(p.category.discoveryFilter),
      ))
        MapMarkerItem.place(place),
    ];
    return Builder(
      builder: (mapContext) {
        final camera = MapCamera.of(mapContext);
        final groups = groupMapMarkers(
          items,
          project: (point) => camera.projectAtZoom(point),
        );
        return MarkerLayer(
          key: const Key('map-features-layer'),
          markers: [
            for (final group in groups)
              Marker(
                key: ValueKey(group.id),
                point: group.point,
                width: group.isCluster ? 86 : 52,
                height: 52,
                child: MapFeatureMarker(
                  group: group,
                  selected: group.items.any(
                    (item) => item.station != null
                        ? item.station!.id == _selectedStation?.id
                        : item.place!.id == _selectedPlace?.id,
                  ),
                  stopNumber:
                      group.isCluster || group.items.single.station == null
                      ? null
                      : _stopNumber(group.items.single.station!),
                  onTap: () {
                    if (group.isCluster) {
                      _openGroup(group);
                    } else {
                      _selectItem(group.items.single);
                    }
                  },
                  onLongPress: group.isCluster
                      ? () => _openGroup(group)
                      : () {
                          setState(() {
                            _selectedStation = group.items.single.station;
                            _selectedPlace = group.items.single.place;
                          });
                          _openDetail();
                        },
                ),
              ),
          ],
        );
      },
    );
  }

  int? _stopNumber(OcmStation station) {
    final index = widget.chargingStops.indexWhere((s) => s.id == station.id);
    return index < 0 ? null : index + 1;
  }

  void _fitRoute() {
    final route = widget.route;
    if (route == null) return;
    _controller.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([
          ...route.points,
          ..._stations.map((s) => s.point),
          ..._places.values.map((p) => p.point),
        ]),
        padding: const EdgeInsets.fromLTRB(44, 125, 64, 125),
      ),
    );
  }

  Widget _control(String label, IconData icon, VoidCallback? action) =>
      IconButton(
        tooltip: context.t(label),
        onPressed: action,
        color: AppColors.textPrimary,
        iconSize: 22,
        constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
        icon: Icon(icon),
      );

  Widget _surface(Widget child) => Material(
    color: AppColors.surface.withValues(alpha: .97),
    elevation: 2,
    shadowColor: Colors.black26,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  void _zoom(double change) => _controller.move(
    _controller.camera.center,
    (_controller.camera.zoom + change).clamp(3, 18),
  );

  Widget _mapControls() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (widget.route != null) ...[
        _surface(_control('Show full route', Icons.route_rounded, _fitRoute)),
        const SizedBox(height: 8),
      ],
      _surface(
        _control(
          'My location',
          Icons.my_location_rounded,
          _locating ? null : _locate,
        ),
      ),
      const SizedBox(height: 8),
      _surface(
        PopupMenuButton<String>(
          tooltip: context.t('More map controls'),
          icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
          onSelected: (action) {
            if (action == 'refresh') _load(_controller.camera.center);
            if (action == 'in') _zoom(1);
            if (action == 'out') _zoom(-1);
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'refresh',
              enabled: !_loading,
              child: Text(context.t('Refresh area')),
            ),
            PopupMenuItem(value: 'in', child: Text(context.t('Zoom in'))),
            PopupMenuItem(value: 'out', child: Text(context.t('Zoom out'))),
          ],
        ),
      ),
    ],
  );

  Widget _mapInfo() => _surface(
    _selectedStation != null || _selectedPlace != null
        ? InkWell(
            key: const Key('selected-map-place'),
            onTap: _openDetail,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  if (_selectedStation != null)
                    StationPinMarker(size: 36, station: _selectedStation)
                  else
                    PlacePinMarker(
                      category: _selectedPlace!.category,
                      selected: true,
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _selectedStation?.title ?? _selectedPlace!.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.t('Details & reviews'),
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
          )
        : Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t('{count} stations · {places} places', {
                    'count': _showStations ? _stations.length : 0,
                    'places': _places.values
                        .where(
                          (p) =>
                              _allCategories ||
                              _categories.contains(p.category.discoveryFilter),
                        )
                        .length,
                  }),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.t(
                    widget.route != null
                        ? 'Charging stations and nearby places on your route'
                        : _browsing
                        ? 'Charging stations and places in this area'
                        : 'Select a station to explore nearby places',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                if (_partial)
                  Text(
                    context.t(
                      'Zoom in or move the map to discover more places.',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                if (!_loading && _stations.isEmpty)
                  Text(
                    context.t(
                      'No stations found here. Move the map to explore.',
                    ),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListenableBuilder(
          listenable: AppSettings.instance,
          builder: (context, _) => Stack(
            children: [
              FlutterMap(
                mapController: _controller,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom: 13,
                  initialCameraFit: widget.route == null
                      ? null
                      : CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(widget.route!.points),
                          padding: const EdgeInsets.fromLTRB(44, 125, 64, 125),
                        ),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onPositionChanged: _moved,
                  onTap: (_, _) {
                    if (_selectedStation != null || _selectedPlace != null) {
                      setState(() {
                        _selectedStation = null;
                        _selectedPlace = null;
                      });
                    }
                  },
                ),
                children: [
                  ColorFiltered(
                    colorFilter:
                        AppSettings.instance.mapAppearance ==
                            MapAppearance.night
                        ? const ColorFilter.matrix([
                            -.14,
                            -.47,
                            -.05,
                            0,
                            207,
                            -.14,
                            -.47,
                            -.05,
                            0,
                            213,
                            -.14,
                            -.47,
                            -.05,
                            0,
                            222,
                            0,
                            0,
                            0,
                            1,
                            0,
                          ])
                        : const ColorFilter.mode(
                            Colors.transparent,
                            BlendMode.srcOver,
                          ),
                    child: TileLayer(
                      tileProvider: widget.tileProvider,
                      // Geoapify's OSM Bright tiles have clearer road hierarchy,
                      // building footprints and POI labels than the raw OSM
                      // standard layer. Keep OSM as a no-key fallback so maps
                      // still render in local/dev builds without API secrets.
                      urlTemplate: ServiceConfiguration.geoapifyKey.isEmpty
                          ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
                          : 'https://maps.geoapify.com/v1/tile/osm-bright/{z}/{x}/{y}.png?apiKey=${ServiceConfiguration.geoapifyKey}',
                      userAgentPackageName: 'com.can.charger',
                    ),
                  ),
                  if (widget.route != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: widget.route!.points,
                          strokeWidth: 5,
                          color: AppColors.accentSoft,
                          borderStrokeWidth: 2,
                          borderColor: AppColors.surface,
                        ),
                      ],
                    ),
                  _featureLayer(),
                  MarkerLayer(
                    markers: [
                      if (widget.route != null) ...[
                        for (final endpoint in [
                          widget.route!.points.first,
                          widget.route!.points.last,
                        ])
                          Marker(
                            point: endpoint,
                            alignment:
                                _stations.any(
                                  (s) =>
                                      const Distance()(s.point, endpoint) < 50,
                                )
                                ? const Alignment(0, -3)
                                : Alignment.center,
                            width: 34,
                            height: 34,
                            child: Tooltip(
                              message: context.t(
                                endpoint == widget.route!.points.first
                                    ? 'Start'
                                    : 'Destination',
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: Icon(
                                  endpoint == widget.route!.points.first
                                      ? Icons.trip_origin
                                      : Icons.flag_rounded,
                                  size: 20,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                          ),
                      ],
                      if (_position != null)
                        Marker(
                          point: _position!,
                          width: 34,
                          height: 34,
                          child: Tooltip(
                            message: context.t('Your location'),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: .25),
                                shape: BoxShape.circle,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2488FF),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _surface(
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child: Image.asset(
                                    'assets/app_icon.png',
                                    width: 28,
                                    height: 28,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    context.t(
                                      widget.route == null
                                          ? 'Stations & places'
                                          : 'Along your route',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.bolt_rounded,
                                  color: AppColors.charging,
                                  size: 21,
                                ),
                              ],
                            ),
                          ),
                          if (_loading || _locating)
                            const LinearProgressIndicator(
                              minHeight: 2,
                              color: AppColors.charging,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: Colors.white,
                      elevation: 2,
                      borderRadius: BorderRadius.circular(16),
                      child: TextField(
                        key: const Key('map-place-search'),
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _searchPlace(),
                        style: const TextStyle(
                          color: Color(0xFF202124),
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: context.t('Search places or address'),
                          hintStyle: const TextStyle(color: Color(0xFF73777D)),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: Color(0xFF59636E),
                          ),
                          suffixIcon: IconButton(
                            tooltip: context.t('Search'),
                            onPressed: _searching ? null : _searchPlace,
                            icon: _searching
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Color(0xFF263238),
                                  ),
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              avatar: const Icon(
                                Icons.bolt_rounded,
                                color: AppColors.charging,
                                size: 19,
                              ),
                              label: Text(context.t('Charging')),
                              selected: _showStations,
                              backgroundColor: Colors.white,
                              selectedColor: const Color(0xFFFFE982),
                              labelStyle: const TextStyle(
                                color: Color(0xFF30343A),
                                fontSize: 12,
                              ),
                              side: BorderSide(
                                color: _showStations
                                    ? AppColors.charging
                                    : AppColors.border,
                              ),
                              showCheckmark: false,
                              onSelected: (value) => setState(() {
                                _showStations = value;
                                if (!value) _selectedStation = null;
                              }),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(context.t('All')),
                              selected: _allCategories,
                              backgroundColor: Colors.white,
                              selectedColor: const Color(0xFFFFE982),
                              labelStyle: const TextStyle(
                                color: Color(0xFF30343A),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              side: BorderSide(
                                color: _allCategories
                                    ? AppColors.charging
                                    : const Color(0xFFE4E7EB),
                              ),
                              showCheckmark: false,
                              onSelected: (_) => setState(() {
                                _allCategories = true;
                                _categories.addAll(_filterCategories);
                              }),
                            ),
                          ),
                          for (final filter in [
                            ('AC', _showAc, const Color(0xFFFF8877)),
                            ('DC', _showDc, const Color(0xFFB992FF)),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                label: Text(filter.$1),
                                selected: filter.$2,
                                backgroundColor: Colors.white,
                                selectedColor: filter.$3.withValues(alpha: .2),
                                labelStyle: const TextStyle(
                                  color: Color(0xFF30343A),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                                side: BorderSide(color: filter.$3),
                                showCheckmark: false,
                                onSelected: (value) => setState(() {
                                  if (filter.$1 == 'AC') _showAc = value;
                                  if (filter.$1 == 'DC') _showDc = value;
                                }),
                              ),
                            ),
                          for (final category in _filterCategories)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                avatar: Icon(
                                  category.icon,
                                  color: category.color,
                                  size: 17,
                                ),
                                label: Text(context.t(category.label)),
                                selected: _categories.contains(category),
                                backgroundColor: Colors.white,
                                selectedColor: category.color.withValues(
                                  alpha: .16,
                                ),
                                labelStyle: const TextStyle(
                                  color: Color(0xFF30343A),
                                  fontSize: 12,
                                ),
                                side: BorderSide(
                                  color: _categories.contains(category)
                                      ? category.color
                                      : AppColors.border,
                                ),
                                showCheckmark: false,
                                onSelected: (value) => setState(() {
                                  _allCategories = false;
                                  if (value) {
                                    _categories.add(category);
                                  } else {
                                    _categories.remove(category);
                                  }
                                  if (!value &&
                                      _selectedPlace?.category == category) {
                                    _selectedPlace = null;
                                  }
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_message != null)
                      _surface(
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(
                            context.t(_message!),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: _mapControls(),
                    ),
                    const SizedBox(height: 12),
                    _mapInfo(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const DataAttribution(),
    ],
  );
}
