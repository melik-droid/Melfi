import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/prefs.dart';

void main() {
  group('resolveLocale', () {
    test('a fixed choice ignores the device', () {
      const device = [Locale('de')];
      expect(resolveLocale(AppLanguage.tr, device), const Locale('tr'));
      expect(resolveLocale(AppLanguage.en, device), const Locale('en'));
    });

    test('system follows the first language the app has', () {
      expect(
        resolveLocale(AppLanguage.system, const [Locale('tr', 'TR')]),
        const Locale('tr'),
      );
      expect(
        resolveLocale(AppLanguage.system, const [
          Locale('de'),
          Locale('tr', 'TR'),
        ]),
        const Locale('tr'),
      );
    });

    test('system falls back to English', () {
      expect(
        resolveLocale(AppLanguage.system, const [Locale('de')]),
        const Locale('en'),
      );
      expect(resolveLocale(AppLanguage.system, const []), const Locale('en'));
    });
  });

  group('stored language', () {
    test('reads the name and keeps the default for anything else', () {
      expect(AppPrefs.fromSettings({}).language, AppLanguage.system);
      expect(
        AppPrefs.fromSettings({'language': 'en'}).language,
        AppLanguage.en,
      );
      expect(
        AppPrefs.fromSettings({'language': 'klingon'}).language,
        AppLanguage.system,
      );
    });
  });

  test('the locale and strings follow the setting and the device', () {
    final container = ProviderContainer(
      overrides: [
        initialPrefsProvider.overrideWithValue(
          const AppPrefs(language: AppLanguage.system),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(localeProvider), const Locale('tr'));
    expect(container.read(l10nProvider).languageLabel, 'Dil');
    container.read(deviceLocalesProvider.notifier).update(const [Locale('fr')]);
    expect(container.read(localeProvider), const Locale('en'));
    expect(container.read(l10nProvider).languageLabel, 'Language');
  });
}
