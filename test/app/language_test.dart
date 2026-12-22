import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/sync/sync_store.dart';

import '../support/db.dart';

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

  test("a linked device keeps the account's names", () async {
    final db = testDb();
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialPrefsProvider.overrideWithValue(
          const AppPrefs(language: AppLanguage.en),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    final category = db.select(db.categories)
      ..where((c) => c.id.equals(seedId('cat-exp-0')));
    final store = container.read(syncStoreProvider);
    await store.link('a');

    container.listen(seedLanguageProvider, (_, _) {});
    await container.read(seedLanguageProvider.future);
    expect((await category.getSingle()).name, 'Market');

    await store.unlink();
    await category
        .watchSingle()
        .firstWhere((c) => c.name == 'Groceries')
        .timeout(const Duration(seconds: 5));
  });

  test('deleting a category does not rename the starter ones', () async {
    final db = testDb();
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialPrefsProvider.overrideWithValue(
          const AppPrefs(language: AppLanguage.en),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    final repo = CategoriesRepo(db);
    // Takes the English name, so the starter category keeps the Turkish one.
    final own = await repo.add(kind: 'expense', name: 'Groceries', icon: 'tag');
    final starter = db.select(db.categories)
      ..where((c) => c.id.equals(seedId('cat-exp-0')));
    container.listen(seedLanguageProvider, (_, _) {});
    await container.read(seedLanguageProvider.future);
    expect((await starter.getSingle()).name, 'Market');

    final removal = await repo.delete(own);
    await pumpEventQueue();
    await container.read(seedLanguageProvider.future);
    expect((await starter.getSingle()).name, 'Market');

    // A rename would have taken the name that the undo needs back.
    await repo.undoDelete(removal);
    final back = await (db.select(
      db.categories,
    )..where((c) => c.id.equals(own))).getSingle();
    expect(back.deletedAt, isNull);
  });
}
