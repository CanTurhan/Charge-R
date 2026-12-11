import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../components/charging_places_map.dart';
import '../components/place_pin_marker.dart';
import '../models/drive_enums.dart';
import '../models/journey_conditions.dart';
import '../models/map_place.dart';
import '../models/user_vehicle_profile.dart';
import '../services/geocoding_service.dart';
import '../services/route_planner.dart';
import '../services/user_preferences.dart';
import '../services/vehicle_profile_repository.dart';
import '../theme/text_styles.dart';
import 'place_detail_view.dart';

class RoutePlannerView extends StatefulWidget {
  const RoutePlannerView({
    super.key,
    this.onOpenProfile,
    this.planner,
    this.geocoder,
    this.loadProfile,
    this.locate,
  });
  final VoidCallback? onOpenProfile;
  final RoutePlannerService? planner;
  final GeocodingService? geocoder;
  final Future<UserVehicleProfile?> Function()? loadProfile;
  final Future<LatLng> Function()? locate;
  @override
  State<RoutePlannerView> createState() => _RoutePlannerViewState();
}

class _RoutePlannerViewState extends State<RoutePlannerView> {
  final _startController = TextEditingController(),
      _destinationController = TextEditingController();
  final _stopsController = TextEditingController(text: '2');
  late final RoutePlannerService _planner;
  late final GeocodingService _geocoder;
  UserVehicleProfile? _profile;
  bool _loading = false, _profileLoading = true, _useCurrentStart = true;
  bool _locating = false;
  int _locationRevision = 0;
  String? _error;
  double _charge = 80, _speed = 90, _temperature = 20, _reserve = 10;
  bool _climateOn = false;
  double _climatePowerFactor = 1.1;
  DriveMode _mode = DriveMode.normal;
  final Set<PlaceCategory> _placePreferences = {};
  LatLng? _start, _destination;
  List<PlaceSuggestion> _startSuggestions = [], _destinationSuggestions = [];
  RoutePlanResult? _plan;
  int _revision = 0,
      _profileRevision = 0,
      _startSearch = 0,
      _destinationSearch = 0;
  @override
  void initState() {
    super.initState();
    _planner = widget.planner ?? RoutePlannerService();
    _geocoder = widget.geocoder ?? GeocodingService();
    UserPreferences.changes.addListener(_profileChanged);
    _loadProfile();
  }

  void _profileChanged() {
    _invalidate();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final revision = ++_profileRevision;
    final profile =
        await (widget.loadProfile ?? VehicleProfileRepository.load)();
    if (!mounted || revision != _profileRevision) return;
    setState(() {
      _profile = profile;
      _profileLoading = false;
    });
  }

  @override
  void dispose() {
    _revision++;
    _profileRevision++;
    _startSearch++;
    _destinationSearch++;
    _locationRevision++;
    UserPreferences.changes.removeListener(_profileChanged);
    _startController.dispose();
    _destinationController.dispose();
    _stopsController.dispose();
    super.dispose();
  }

  void _invalidate() {
    _revision++;
    if (mounted) {
      setState(() {
        _plan = null;
        _loading = false;
        _error = null;
      });
    }
  }

  void _startChanged(String _) {
    _locationRevision++;
    _locating = false;
    _start = null;
    _useCurrentStart = false;
    _startSearch++;
    _startSuggestions = [];
    _invalidate();
  }

  void _destinationChanged(String _) {
    _destination = null;
    _destinationSearch++;
    _destinationSuggestions = [];
    _invalidate();
  }

  Future<void> _search(bool start) async {
    final query = (start ? _startController : _destinationController).text;
    final revision = start ? ++_startSearch : ++_destinationSearch;
    try {
      final suggestions = await _geocoder.searchSuggestions(query);
      if (!mounted || revision != (start ? _startSearch : _destinationSearch)) {
        return;
      }
      setState(() {
        if (start) {
          _startSuggestions = suggestions;
        } else {
          _destinationSuggestions = suggestions;
        }
      });
    } catch (_) {
      if (mounted && revision == (start ? _startSearch : _destinationSearch)) {
        setState(
          () => _error =
              'Address search could not be completed. Please try again.',
        );
      }
    }
  }

  Future<LatLng> _currentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError(
        'Location services are disabled. Enter a start address instead.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission is unavailable. Enter a start address.',
      );
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    ).timeout(const Duration(seconds: 15));
    return LatLng(p.latitude, p.longitude);
  }

  Future<void> _selectCurrentStart() async {
    _invalidate();
    final revision = ++_locationRevision;
    _startSearch++;
    setState(() {
      _locating = true;
      _useCurrentStart = true;
      _start = null;
      _startController.clear();
      _startSuggestions = [];
    });
    try {
      final point = await (widget.locate ?? _currentLocation)();
      if (!mounted || revision != _locationRevision) return;
      setState(() {
        _start = point;
        _startController.text =
            '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
      });
      final address = await _geocoder.reverseGeocode(point);
      if (!mounted || revision != _locationRevision) return;
      if (address != null) setState(() => _startController.text = address);
    } catch (_) {
      if (mounted && revision == _locationRevision) {
        setState(() {
          _useCurrentStart = false;
          _error =
              'Location could not be found. Try again or enter an address.';
        });
      }
    } finally {
      if (mounted && revision == _locationRevision) {
        setState(() => _locating = false);
      }
    }
  }

  Future<void> _planRoute() async {
    final profile = _profile;
    if (profile == null || _loading) return;
    final stops = int.tryParse(_stopsController.text);
    if (stops == null || stops < 0 || stops > 8) {
      setState(() => _error = 'Choose between 0 and 8 charging stops.');
      return;
    }
    final revision = ++_revision;
    final startText = _startController.text,
        destinationText = _destinationController.text;
    final useCurrent = _useCurrentStart;
    final selectedStart = _start, selectedDestination = _destination;
    final conditions = JourneyConditions(
      currentChargePercent: _charge,
      speedKph: _speed,
      temperatureCelsius: _temperature,
      driveMode: _mode,
      climateOn: _climateOn,
      climatePowerFactor: _climatePowerFactor,
      minimumArrivalPercent: _reserve,
    );
    setState(() {
      _loading = true;
      _error = null;
      _plan = null;
    });
    try {
      final start = useCurrent
          ? selectedStart ?? await (widget.locate ?? _currentLocation)()
          : selectedStart ?? await _geocoder.addressToLatLng(startText);
      if (!mounted || revision != _revision) return;
      final end =
          selectedDestination ??
          await _geocoder.addressToLatLng(destinationText);
      if (!mounted || revision != _revision) return;
      if (start == null || end == null) {
        throw StateError('Choose valid start and destination addresses.');
      }
      final result = await _planner.plan(
        start: start,
        destination: end,
        stopsRequested: stops,
        profile: profile,
        conditions: conditions,
        preferredPlaces: Set.unmodifiable(_placePreferences),
      );
      if (!mounted || revision != _revision) return;
      setState(() {
        _start = start;
        if (useCurrent && _startController.text.isEmpty) {
          _startController.text =
              '${start.latitude.toStringAsFixed(5)}, ${start.longitude.toStringAsFixed(5)}';
        }
        _destination = end;
        _plan = result;
        _error = result.message;
      });
    } catch (_) {
      if (mounted && revision == _revision) {
        setState(
          () => _error =
              'The journey could not be calculated. Check the addresses, location permission and connection.',
        );
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  Future<void> _openMaps() async {
    if (_plan == null || !_plan!.ok || _start == null || _destination == null) {
      return;
    }
    final parameters = {
      'api': '1',
      'origin': '${_start!.latitude},${_start!.longitude}',
      'destination': '${_destination!.latitude},${_destination!.longitude}',
      if (_plan!.stops.isNotEmpty)
        'waypoints': _plan!.stops
            .map(
              (s) => '${s.station.point.latitude},${s.station.point.longitude}',
            )
            .join('|'),
    };
    try {
      if (!await launchUrl(
        Uri.https('www.google.com', '/maps/dir/', parameters),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('Maps unavailable');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('Maps could not be opened.'))),
        );
      }
    }
  }

  Widget _suggestions(List<PlaceSuggestion> suggestions, bool start) => Column(
    children: [
      for (final suggestion in suggestions)
        ListTile(
          title: Text(suggestion.displayName, style: AppTextStyles.caption),
          onTap: () {
            _invalidate();
            setState(() {
              if (start) {
                _startSearch++;
                _start = suggestion.point;
                _startController.text = suggestion.displayName;
                _useCurrentStart = false;
                _startSuggestions = [];
              } else {
                _destinationSearch++;
                _destination = suggestion.point;
                _destinationController.text = suggestion.displayName;
                _destinationSuggestions = [];
              }
            });
          },
        ),
    ],
  );
  Widget _slider(
    String title,
    double value,
    double min,
    double max,
    ValueChanged<double> changed,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$title: ${value.round()}', style: AppTextStyles.caption),
      Slider(
        value: value,
        min: min,
        max: max,
        divisions: (max - min).round(),
        onChanged: (v) {
          _invalidate();
          setState(() => changed(v));
        },
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(context.t('Route Planner'), style: AppTextStyles.headline),
        const SizedBox(height: 16),
        if (_profileLoading)
          const LinearProgressIndicator()
        else if (_profile == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t(
                      'Save your vehicle in Profile to estimate this journey.',
                    ),
                  ),
                  if (widget.onOpenProfile != null)
                    TextButton(
                      onPressed: widget.onOpenProfile,
                      child: Text(context.t('Open Profile')),
                    ),
                ],
              ),
            ),
          )
        else
          Text(
            '${_profile!.vehicle.brand} ${_profile!.vehicle.model} · ${_profile!.vehicle.version}',
            style: AppTextStyles.title,
          ),
        TextField(
          key: const Key('route-start'),
          controller: _startController,
          onChanged: _startChanged,
          onSubmitted: (_) => _search(true),
          decoration: InputDecoration(
            labelText: context.t('Start'),
            hintText: _useCurrentStart ? context.t('Current location') : null,
            suffixIcon: IconButton(
              tooltip: context.t('Search start address'),
              icon: const Icon(Icons.search),
              onPressed: () => _search(true),
            ),
          ),
        ),
        _suggestions(_startSuggestions, true),
        TextButton.icon(
          key: const Key('use-current-start'),
          onPressed: _locating ? null : _selectCurrentStart,
          icon: const Icon(Icons.my_location),
          label: Text(
            _locating
                ? context.t('Finding your location…')
                : context.t('Use current location as start'),
          ),
        ),
        if (_useCurrentStart && _start != null)
          ListTile(
            key: const Key('current-start-location'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.location_on_outlined),
            title: Text(context.t('Your starting point')),
            subtitle: Text(
              '${_start!.latitude.toStringAsFixed(5)}, ${_start!.longitude.toStringAsFixed(5)}',
            ),
          ),
        TextField(
          key: const Key('route-destination'),
          controller: _destinationController,
          onChanged: _destinationChanged,
          onSubmitted: (_) => _search(false),
          decoration: InputDecoration(
            labelText: context.t('Destination'),
            suffixIcon: IconButton(
              tooltip: context.t('Search destination address'),
              icon: const Icon(Icons.search),
              onPressed: () => _search(false),
            ),
          ),
        ),
        _suggestions(_destinationSuggestions, false),
        const SizedBox(height: 16),
        Text(
          context.t('What would you like to do while charging?'),
          style: AppTextStyles.title,
        ),
        Text(
          context.t(
            'Nearby businesses are matched within 250 m of safe charging stations.',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final category in [
              PlaceCategory.coffee,
              PlaceCategory.food,
              PlaceCategory.shopping,
              PlaceCategory.market,
              PlaceCategory.restroom,
              PlaceCategory.restArea,
              PlaceCategory.petFriendly,
              PlaceCategory.familyFriendly,
            ])
              FilterChip(
                avatar: Icon(category.icon, size: 18, color: category.color),
                label: Text(context.t(category.label)),
                selected: _placePreferences.contains(category),
                showCheckmark: false,
                onSelected: (selected) => setState(() {
                  if (selected) {
                    _placePreferences.add(category);
                  } else {
                    _placePreferences.remove(category);
                  }
                  _invalidate();
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _slider(
          context.t('Starting battery (%)'),
          _charge,
          1,
          100,
          (v) => _charge = v,
        ),
        _slider(
          context.t('Average speed (km/h)'),
          _speed,
          30,
          160,
          (v) => _speed = v,
        ),
        _slider(
          context.t('Temperature (°C)'),
          _temperature,
          -20,
          50,
          (v) => _temperature = v,
        ),
        DropdownButtonFormField<DriveMode>(
          initialValue: _mode,
          decoration: InputDecoration(labelText: context.t('Drive mode')),
          items: [
            for (final mode in DriveMode.values)
              DropdownMenuItem(value: mode, child: Text(context.t(mode.name))),
          ],
          onChanged: (value) {
            if (value != null) {
              _invalidate();
              setState(() => _mode = value);
            }
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.t('Climate control')),
          value: _climateOn,
          onChanged: (v) {
            _invalidate();
            setState(() => _climateOn = v);
          },
        ),
        if (_climateOn)
          DropdownButtonFormField<double>(
            initialValue: _climatePowerFactor,
            decoration: InputDecoration(
              labelText: context.t('Climate intensity'),
            ),
            items: [
              DropdownMenuItem(value: 1.05, child: Text(context.t('Low'))),
              DropdownMenuItem(value: 1.1, child: Text(context.t('Medium'))),
              DropdownMenuItem(value: 1.2, child: Text(context.t('High'))),
            ],
            onChanged: (value) {
              if (value != null) {
                _invalidate();
                setState(() => _climatePowerFactor = value);
              }
            },
          ),
        TextField(
          controller: _stopsController,
          onChanged: (_) => _invalidate(),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: context.t('Charging stops (0–8)'),
          ),
        ),
        const SizedBox(height: 12),
        _slider(
          context.t('Minimum arrival battery (%)'),
          _reserve,
          0,
          80,
          (v) => _reserve = v,
        ),
        if (_error != null)
          Text(context.t(_error!), style: AppTextStyles.caption),
        ElevatedButton(
          key: const Key('plan-route'),
          onPressed: _loading || _locating || _profile == null
              ? null
              : _planRoute,
          child: _loading
              ? const CircularProgressIndicator()
              : Text(context.t('Plan Route')),
        ),
        if (_plan != null) ...[
          const SizedBox(height: 16),
          Text(context.t('Journey estimate'), style: AppTextStyles.title),
          Text(
            context.t('Road distance: {distance} km', {
              'distance': _plan!.totalDistanceKm.toStringAsFixed(1),
            }),
          ),
          Text(
            context.t('Starting estimated range: {range} km', {
              'range': _plan!.initialRangeKm.toStringAsFixed(0),
            }),
          ),
          if (_plan!.ok)
            Text(
              context.t('Estimated arrival: {charge}% · {range} km remaining', {
                'charge': _plan!.estimatedArrivalPercent.toStringAsFixed(0),
                'range': _plan!.estimatedRemainingRangeKm.toStringAsFixed(0),
              }),
            ),
          Text(
            context.t(
              'Estimates use the saved vehicle and selected conditions. Traffic, elevation, weather changes and real battery condition can affect range.',
            ),
          ),
          ..._plan!.stops.expand(
            (s) => <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.station.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlaceDetailView(
                      id: 'ocm_${s.station.id}',
                      title: s.station.title,
                      point: s.station.point,
                      station: s.station,
                    ),
                  ),
                ),
                subtitle: Text(
                  context.t(
                    'Arrive about {arrival}% · Charge to at least {departure}%',
                    {
                      'arrival': s.arrivalPercent.toStringAsFixed(0),
                      'departure': s.departPercent,
                    },
                  ),
                ),
              ),
              for (final place in s.nearbyPlaces.where(
                (p) => s.matchedPreferences.contains(p.category),
              ))
                Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 6),
                  child: Row(
                    children: [
                      Icon(
                        place.category.icon,
                        size: 17,
                        color: place.category.color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${place.title} · ${const Distance()(s.station.point, place.point).round()} m',
                        ),
                      ),
                      IconButton(
                        tooltip: context.t('Walking directions'),
                        icon: const Icon(Icons.directions_walk),
                        onPressed: () => launchUrl(
                          Uri.https('www.google.com', '/maps/dir/', {
                            'api': '1',
                            'origin':
                                '${s.station.point.latitude},${s.station.point.longitude}',
                            'destination':
                                '${place.point.latitude},${place.point.longitude}',
                            'travelmode': 'walking',
                          }),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 520 + (MediaQuery.textScalerOf(context).scale(100) - 100),
            child: ChargingPlacesMap(
              key: ValueKey(_plan),
              route: _plan!.route,
              initialStations: _plan!.corridorStations,
              chargingStops: _plan!.stops.map((s) => s.station).toList(),
              currentPosition: _useCurrentStart ? _start : null,
              initialCenter: _plan!.route.points.first,
            ),
          ),
          ElevatedButton(
            onPressed: _plan!.ok ? _openMaps : null,
            child: Text(context.t('Open in Maps')),
          ),
        ],
      ],
    ),
  );
}
