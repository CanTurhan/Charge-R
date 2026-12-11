import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:charge_r/l10n/app_localizations.dart';
import 'package:charge_r/pages/profile_view.dart';
import 'package:charge_r/pages/settings_view.dart';
import 'package:charge_r/services/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'automatic language follows region and explicit language overrides it',
    () {
      expect(
        AppSettings.resolveLocale(const Locale('en', 'TR')),
        const Locale('tr'),
      );
      expect(
        AppSettings.resolveLocale(const Locale('tr', 'DE')),
        const Locale('en'),
      );
      expect(
        AppSettings.resolveLocale(const Locale('fr', 'FR')),
        const Locale('en'),
      );
      expect(AppSettings.resolveLocale(const Locale('tr')), const Locale('tr'));
      expect(
        AppSettings.resolveLocale(
          const Locale('en', 'TR'),
          language: AppLanguage.english,
        ),
        const Locale('en'),
      );
      expect(
        AppSettings.resolveLocale(
          const Locale('en', 'US'),
          language: AppLanguage.turkish,
        ),
        const Locale('tr'),
      );
    },
  );

  test('language and map appearance survive a new settings instance', () async {
    final settings = AppSettings();
    await settings.setLanguage(AppLanguage.turkish);
    await settings.setMapAppearance(MapAppearance.night);
    final reopened = AppSettings();
    await reopened.load();
    expect(reopened.language, AppLanguage.turkish);
    expect(reopened.mapAppearance, MapAppearance.night);
    await reopened.setLanguage(AppLanguage.system);
    expect(
      (await SharedPreferences.getInstance()).getString(
        AppSettings.languageKey,
      ),
      'system',
    );
    settings.dispose();
    reopened.dispose();
  });

  testWidgets(
    'Profile opens Settings and switching language updates the open page',
    (tester) async {
      final settings = AppSettings.instance;
      await settings.setLanguage(AppLanguage.english);
      addTearDown(() => settings.setLanguage(AppLanguage.system));
      await tester.pumpWidget(
        ListenableBuilder(
          listenable: settings,
          builder: (context, _) => MaterialApp(
            locale: settings.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(body: ProfileView()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-settings')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsView), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('language-turkish')));
      await tester.pumpAndSettle();
      expect(find.text('Ayarlar'), findsOneWidget);
      expect(find.text('Harita görünümü'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('language-english')));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Vehicle Profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
