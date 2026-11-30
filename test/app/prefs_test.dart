import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/providers.dart';

import '../support/db.dart';

void main() {
  test('unknown stored values fall back to defaults', () {
    final prefs = AppPrefs.fromSettings({
      'theme_mode': 'blue',
      'show_kurus': 'x',
      'hide_amounts': '',
    });
    expect(prefs.themeMode, ThemeMode.system);
    expect(prefs.showKurus, isTrue);
    expect(prefs.hideAmounts, isFalse);
  });

  test('stored values are read', () {
    final prefs = AppPrefs.fromSettings({
      'theme_mode': 'dark',
      'show_kurus': '0',
      'hide_amounts': '1',
    });
    expect(prefs.themeMode, ThemeMode.dark);
    expect(prefs.showKurus, isFalse);
    expect(prefs.hideAmounts, isTrue);
  });

  test('preferences persist', () async {
    final db = testDb();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final prefs = container.read(prefsProvider.notifier);

    await prefs.setThemeMode(ThemeMode.dark);
    await prefs.setShowKurus(false);
    await prefs.setHideAmounts(true);

    expect(container.read(prefsProvider).themeMode, ThemeMode.dark);
    final stored = AppPrefs.fromSettings(await db.readSettings());
    expect(stored.themeMode, ThemeMode.dark);
    expect(stored.showKurus, isFalse);
    expect(stored.hideAmounts, isTrue);
  });

  test('startup reads the stored preferences', () async {
    final prefs = await loadPrefs(() async => {'theme_mode': 'light'});
    expect(prefs.themeMode, ThemeMode.light);
  });

  test('startup falls back to defaults when reading fails', () async {
    final errors = <Object>[];
    final prefs = await loadPrefs(
      () async => throw StateError('broken database'),
      onError: (error, _) => errors.add(error),
    );
    expect(prefs.themeMode, ThemeMode.system);
    expect(errors, hasLength(1));
  });

  test('startup does not wait forever for the database', () async {
    final errors = <Object>[];
    final prefs = await loadPrefs(
      () => Completer<Map<String, String>>().future,
      timeout: const Duration(milliseconds: 20),
      onError: (error, _) => errors.add(error),
    );
    expect(prefs.themeMode, ThemeMode.system);
    expect(errors.single, isA<TimeoutException>());
  });
}
