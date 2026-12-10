import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../components/reviews_panel.dart';
import '../components/data_attribution.dart';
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
          if (station!.connectors.isNotEmpty)
            Text(station!.connectors.join(' · ')),
          if (station!.maximumPowerKw != null)
            Text(
              'Listed power: ${station!.maximumPowerKw!.toStringAsFixed(0)} kW',
            ),
          const Text(
            'Check connector compatibility and current availability before travelling.',
          ),
        ],
        const SizedBox(height: 12),
        ElevatedButton.icon(
          icon: const Icon(Icons.navigation),
          label: const Text('Navigate'),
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
          NearbyPlacesList(center: point),
        ],
        const SizedBox(height: 24),
        ReviewsPanel(placeId: id),
        const DataAttribution(),
      ],
    ),
  );
}

class NearbyPlacesList extends StatefulWidget {
  const NearbyPlacesList({super.key, required this.center, this.provider});
  final LatLng center;
  final NearbyPlacesProvider? provider;
  @override
  State<NearbyPlacesList> createState() => _NearbyPlacesListState();
}

class _NearbyPlacesListState extends State<NearbyPlacesList> {
  late Future<List<MapPlace>> _places;
  static final _shared = NearbyPlacesService.shared;
  @override
  void initState() {
    super.initState();
    _places = (widget.provider ?? _shared).nearby(widget.center);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Places within 1 km', style: AppTextStyles.title),
      const Text(
        'Nearby locations by straight-line distance; walking access may differ.',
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
              child: const Text('Places could not be loaded. Retry'),
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          if (snapshot.data!.isEmpty) {
            return const Text('No places were returned for this area.');
          }
          return Column(
            children: [
              for (final place in snapshot.data!)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(place.title),
                  subtitle: Text(place.category.label),
                  trailing: const Icon(Icons.chevron_right),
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
