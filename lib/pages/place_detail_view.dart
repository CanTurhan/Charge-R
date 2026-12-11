import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../components/reviews_panel.dart';
import '../components/data_attribution.dart';
import '../components/place_pin_marker.dart';
import '../models/map_place.dart';
import '../services/nearby_places_service.dart';
import '../services/open_charge_map_service.dart';
import '../theme/text_styles.dart';

class PlaceDetailView extends StatelessWidget {
  const PlaceDetailView({
    super.key,
    required this.id,
    required this.title,
    required this.point,
    this.station,
  });
  final String id, title;
  final LatLng point;
  final OcmStation? station;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(title, style: AppTextStyles.headline),
        if (station != null) ...[
          Text(
            context.t('Charging type: {type}', {'type': station!.chargingType}),
          ),
          if (station!.operatorName != null)
            Text(
              context.t('Network: {name}', {'name': station!.operatorName!}),
            ),
          if (station!.address?.isNotEmpty == true) Text(station!.address!),
          if (station!.connectors.isNotEmpty)
            Text(station!.connectors.join(' · ')),
          if (station!.maximumPowerKw != null)
            Text(
              context.t('Listed power: {power} kW', {
                'power': station!.maximumPowerKw!.toStringAsFixed(0),
              }),
            ),
          Text(
            context.t(
              'Check connector compatibility and current availability before travelling.',
            ),
          ),
        ],
        const SizedBox(height: 12),
        ElevatedButton.icon(
          icon: const Icon(Icons.navigation),
          label: Text(context.t('Navigate')),
          onPressed: () => launchUrl(
            Uri.https('www.google.com', '/maps/dir/', {
              'api': '1',
              'destination': '${point.latitude},${point.longitude}',
            }),
            mode: LaunchMode.externalApplication,
          ),
        ),
        if (station != null) ...[
          const SizedBox(height: 16),
          NearbyPlacesList(center: point, station: station),
        ],
        const SizedBox(height: 24),
        ReviewsPanel(placeId: id),
        const DataAttribution(),
      ],
    ),
  );
}

class NearbyPlacesList extends StatefulWidget {
  const NearbyPlacesList({
    super.key,
    required this.center,
    this.provider,
    this.station,
  });
  final LatLng center;
  final NearbyPlacesProvider? provider;
  final OcmStation? station;
  @override
  State<NearbyPlacesList> createState() => _NearbyPlacesListState();
}

class _NearbyPlacesListState extends State<NearbyPlacesList> {
  late Future<List<MapPlace>> _places;
  double _radius = 250;
  static final _shared = NearbyPlacesService.shared;
  @override
  void initState() {
    super.initState();
    _places = (widget.provider ?? _shared).nearby(
      widget.center,
      radiusMeters: _radius,
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.t('While Your Car Charges'), style: AppTextStyles.title),
      DropdownButton<double>(
        value: _radius,
        items: [
          for (final radius in [100.0, 250.0, 500.0, 1000.0])
            DropdownMenuItem(
              value: radius,
              child: Text(radius >= 1000 ? '1 km' : '${radius.round()} m'),
            ),
        ],
        onChanged: (value) {
          if (value != null) {
            setState(() {
              _radius = value;
              _places = (widget.provider ?? _shared).nearby(
                widget.center,
                radiusMeters: value,
              );
            });
          }
        },
      ),
      Text(
        context.t(
          'Distances are straight-line; walking routes are unavailable.',
        ),
      ),
      FutureBuilder<List<MapPlace>>(
        future: _places,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return TextButton(
              onPressed: () => setState(
                () => _places = (widget.provider ?? _shared).nearby(
                  widget.center,
                ),
              ),
              child: Text(context.t('Places could not be loaded. Retry')),
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          if (snapshot.data!.isEmpty) {
            return Text(context.t('No places were returned for this area.'));
          }
          return Column(
            children: [
              for (final place in snapshot.data!.where(
                (place) =>
                    const Distance()(widget.center, place.point) <= _radius,
              ))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    place.category.icon,
                    color: place.category.color,
                  ),
                  title: Text(place.title),
                  subtitle: Text(
                    '${context.t(place.category.label)} · ${const Distance()(widget.center, place.point).round()} m',
                  ),
                  trailing: IconButton(
                    tooltip: context.t('Walking directions'),
                    icon: const Icon(Icons.directions_walk),
                    onPressed: () => launchUrl(
                      Uri.https('www.google.com', '/maps/dir/', {
                        'api': '1',
                        'origin':
                            '${widget.center.latitude},${widget.center.longitude}',
                        'destination':
                            '${place.point.latitude},${place.point.longitude}',
                        'travelmode': 'walking',
                      }),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlaceDetailView(
                        id: place.id,
                        title: place.title,
                        point: place.point,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}
