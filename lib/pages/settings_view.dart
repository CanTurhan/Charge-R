import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../l10n/app_localizations.dart';
import '../services/app_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'account_view.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  Future<void> _save(
    BuildContext context,
    Future<void> Function() update,
  ) async {
    try {
      await update();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('Settings could not be saved.'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppSettings.instance,
    builder: (context, _) {
      final settings = AppSettings.instance;
      return Scaffold(
        appBar: AppBar(title: Text(context.t('Settings'))),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(context.t('Language'), style: AppTextStyles.title),
            const SizedBox(height: 8),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final language in AppLanguage.values)
                    ListTile(
                      key: ValueKey('language-${language.name}'),
                      leading: const Icon(Icons.language_outlined),
                      title: Text(switch (language) {
                        AppLanguage.system => context.t('Automatic'),
                        AppLanguage.turkish => 'Türkçe',
                        AppLanguage.english => 'English',
                      }),
                      subtitle: language == AppLanguage.system
                          ? Text(
                              context.t(
                                'Türkiye: Turkish · Other regions: English',
                              ),
                            )
                          : null,
                      selected: settings.language == language,
                      selectedColor: AppColors.accent,
                      trailing: settings.language == language
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.accent,
                            )
                          : null,
                      onTap: () =>
                          _save(context, () => settings.setLanguage(language)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(context.t('Map appearance'), style: AppTextStyles.title),
            const SizedBox(height: 12),
            SegmentedButton<MapAppearance>(
              segments: [
                ButtonSegment(
                  value: MapAppearance.standard,
                  icon: const Icon(Icons.light_mode_outlined),
                  label: Text(context.t('Standard')),
                ),
                ButtonSegment(
                  value: MapAppearance.night,
                  icon: const Icon(Icons.dark_mode_outlined),
                  label: Text(context.t('Night')),
                ),
              ],
              selected: {settings.mapAppearance},
              onSelectionChanged: (values) => _save(
                context,
                () => settings.setMapAppearance(values.single),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on_outlined),
              title: Text(context.t('Location settings')),
              subtitle: Text(
                context.t('Manage location access on your device'),
              ),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () async {
                try {
                  if (await Geolocator.openAppSettings()) return;
                } catch (_) {
                  // Unsupported platforms use the same actionable message.
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        context.t('Location settings could not be opened.'),
                      ),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 16),
            const AccountPanel(),
          ],
        ),
      );
    },
  );
}
