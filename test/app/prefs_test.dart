import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/design/design.dart';
import 'package:drift/native.dart';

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
      'lively_intro': '0',
    });
    expect(prefs.livelyIntro, isFalse);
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
    await prefs.setLivelyIntro(false);

    expect(container.read(prefsProvider).themeMode, ThemeMode.dark);
    final stored = AppPrefs.fromSettings(await db.readSettings());
    expect(stored.themeMode, ThemeMode.dark);
    expect(stored.showKurus, isFalse);
    expect(stored.hideAmounts, isTrue);
    expect(stored.livelyIntro, isFalse);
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

  test('a failed preference save reverts and says so', () async {
    // The toast also vibrates, which needs the platform channel.
    TestWidgetsFlutterBinding.ensureInitialized();
    final db = _BrokenSettings();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(prefsProvider.notifier).setHideAmounts(true);
    expect(container.read(prefsProvider).hideAmounts, isFalse);
    expect(container.read(toastProvider)?.message, 'Ayar kaydedilemedi.');
  });

  test('the lively intro is on unless switched off', () {
    expect(const AppPrefs().livelyIntro, isTrue);
    expect(AppPrefs.fromSettings({'lively_intro': 'x'}).livelyIntro, isTrue);
    expect(AppPrefs.fromSettings({'lively_intro': '0'}).livelyIntro, isFalse);
  });

  test('haptics are on unless switched off', () {
    expect(const AppPrefs().haptics, isTrue);
    expect(AppPrefs.fromSettings({'haptics': '0'}).haptics, isFalse);
  });

  test('money follows preferences', () {
    expect(const AppPrefs(showKurus: false).money(14050), '₺141');
    expect(const AppPrefs(hideAmounts: true).money(-45000), '−₺***');
    expect(const AppPrefs().money(4200000, plusSign: true), '+₺42.000');
  });

  test('the budget warning share is 80, 90 or 100, else 90', () {
    int read(String? stored) =>
        AppPrefs.fromSettings({'budget_warn_percent': ?stored}).budgetWarn;
    expect(read('80'), 80);
    expect(read('90'), 90);
    expect(read('100'), 100);
    expect(read('85'), 90);
    expect(read('x'), 90);
    expect(read(null), 90);
  });

  test('the notice switches persist together', () async {
    final db = testDb();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    const chosen = NoticePrefs(evening: false, eveningHour: 22, written: true);
    await container.read(prefsProvider.notifier).setNotices(chosen);
    expect(container.read(prefsProvider).notices, chosen);
    final stored = await db.readSettings();
    expect(stored['notify_evening'], '0');
    expect(stored['notify_evening_hour'], '22');
    expect(stored['notify_written'], '1');
    expect(AppPrefs.fromSettings(stored).notices, chosen);
  });

  test('the budget warning share persists', () async {
    final db = testDb();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(prefsProvider.notifier).setBudgetWarn(80);
    expect(container.read(prefsProvider).budgetWarn, 80);
    final stored = await db.readSettings();
    expect(stored['budget_warn_percent'], '80');
    expect(AppPrefs.fromSettings(stored).budgetWarn, 80);
  });
}

class _BrokenSettings extends AppDatabase {
  _BrokenSettings() : super(NativeDatabase.memory());

  @override
  Future<void> setSetting(String key, String value) async =>
      throw StateError('disk full');
}
