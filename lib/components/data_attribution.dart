import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class DataAttribution extends StatelessWidget {
  const DataAttribution({super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(10) + 16,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in const {
            '© OpenStreetMap contributors':
                'https://www.openstreetmap.org/copyright',
            'Powered by Geoapify': 'https://www.geoapify.com/',
            'Open Charge Map': 'https://openchargemap.org/',
          }.entries)
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => launchUrl(Uri.parse(entry.value)),
              child: Text(entry.key, style: const TextStyle(fontSize: 10)),
            ),
        ],
      ),
    ),
  );
}
