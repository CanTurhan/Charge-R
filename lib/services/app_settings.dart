import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage { system, turkish, english }

enum MapAppearance { standard, night }

class AppSettings extends ChangeNotifier with WidgetsBindingObserver {
  AppSettings();
  static final instance = AppSettings();
  static const languageKey = 'settings.language';
  static const mapAppearanceKey = 'settings.mapAppearance';

  AppLanguage _language = AppLanguage.system;
  MapAppearance _mapAppearance = MapAppearance.standard;
  AppLanguage get language => _language;
  MapAppearance get mapAppearance => _mapAppearance;
  Locale get locale => resolveLocale(
    WidgetsBinding.instance.platformDispatcher.locale,
    language: _language,
  );

  // Region takes priority: even an English-language device in Türkiye starts
  // in Turkish. A language-only Turkish locale is the platform fallback.
  static Locale resolveLocale(
    Locale device, {
    AppLanguage language = AppLanguage.system,
  }) => switch (language) {
    AppLanguage.turkish => const Locale('tr'),
    AppLanguage.english => const Locale('en'),
    AppLanguage.system => Locale(
      device.countryCode?.toUpperCase() == 'TR' ||
              ((device.countryCode == null || device.countryCode!.isEmpty) &&
                  device.languageCode == 'tr')
          ? 'tr'
          : 'en',
    ),
  };

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _language = AppLanguage.values.firstWhere(
      (v) => v.name == prefs.getString(languageKey),
      orElse: () => AppLanguage.system,
    );
    _mapAppearance = MapAppearance.values.firstWhere(
      (v) => v.name == prefs.getString(mapAppearanceKey),
      orElse: () => MapAppearance.standard,
    );
    WidgetsBinding.instance.addObserver(this);
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(languageKey, language.name)) {
      throw StateError('Settings could not be saved.');
    }
    _language = language;
    notifyListeners();
  }

  Future<void> setMapAppearance(MapAppearance appearance) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(mapAppearanceKey, appearance.name)) {
      throw StateError('Settings could not be saved.');
    }
    _mapAppearance = appearance;
    notifyListeners();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (_language == AppLanguage.system) notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
