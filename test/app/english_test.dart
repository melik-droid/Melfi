import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';

import '../support/account.dart';
import '../support/db.dart';
import '../support/ledger.dart';
import '../support/wallet.dart';

/// Letters only Turkish has. English text must not hold any: one means a
/// string that was never translated.
final _turkish = RegExp('[çğıöşüÇĞİÖŞÜ]');

/// What may stay Turkish: the test data's own category names, which the user
/// writes, and the name of the Turkish choice in the language picker.
const _userWords = {'Ulaşım', 'Diğer', 'Türkçe'};

void main() {
  const english = AppPrefs(language: AppLanguage.en);

  late AppDatabase db;

  Future<void> pumpApp(
    WidgetTester t,
    String location, {
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    db = testDb();
    await t.runAsync(db.readSettings);
    final router = buildRouter(initialLocation: location);
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(prefs: english, wallet: testWallet()),
        ],
        child: MelfiApp(router: router),
      ),
    );
    await t.pumpAndSettle();
  }

  /// Every string on screen: text and what a screen reader would say.
  List<String> shown(WidgetTester t) => [
    for (final w in t.widgetList<Text>(find.byType(Text)))
      if (w.data != null) w.data!,
    for (final w in t.widgetList<Semantics>(find.byType(Semantics)))
      if (w.properties.label case final label? when label.isNotEmpty) label,
  ];

  void expectEnglish(WidgetTester t, String where) {
    final all = shown(t);
    expect(all, isNotEmpty, reason: where);
    final turkish = all
        .where((text) => _turkish.hasMatch(text) && !_userWords.contains(text))
        .toSet();
    expect(turkish, isEmpty, reason: where);
  }

  const pages = {
    '/': 'Home',
    '/hareketler': 'Transactions',
    '/cuzdan': 'Wallet',
    '/butce': 'Budget',
    '/tekrarlayanlar': 'Recurring',
    '/ayarlar': 'Settings',
  };

  for (final MapEntry(key: path, value: name) in pages.entries) {
    for (final (label, size) in [
      ('phone', const Size(390, 844)),
      ('web', const Size(1280, 800)),
    ]) {
      testWidgets('$name on a $label has no Turkish text', (t) async {
        final handle = t.ensureSemantics();
        await pumpApp(t, path, size: size);
        expectEnglish(t, '$name on a $label');
        handle.dispose();
      });
    }
  }

  testWidgets('the screens are in English', (t) async {
    await pumpApp(t, '/ayarlar', size: const Size(390, 1200));
    expect(find.text('Appearance'), findsWidgets);
    expect(find.text('Görünüm'), findsNothing);
  });

  testWidgets('the settings pages have no Turkish text', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, '/ayarlar', size: const Size(390, 1200));
    for (final row in [
      'Appearance',
      'General',
      'Recurring',
      'Categories',
      'Budget',
      'Card order and default',
      'Card warnings',
      'Month-end summary',
      'My data',
    ]) {
      await t.tap(find.text(row).first);
      await t.pumpAndSettle();
      expectEnglish(t, row);
      await t.tapAt(const Offset(195, 20));
      await t.pumpAndSettle();
    }
    // Lets go of what the pages watched in the database.
    await closeApp(t);
    handle.dispose();
  });

  testWidgets('the forms have no Turkish text', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, '/ayarlar', size: const Size(390, 1200));
    // Each row opens a page; its button opens a form on top of it.
    for (final (row, button) in [
      ('Recurring', 'New recurring'),
      ('Categories', 'New category'),
    ]) {
      await t.tap(find.text(row).first);
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(button));
      await t.tap(find.text(button));
      await t.pumpAndSettle();
      expectEnglish(t, '$row form');
      await t.tapAt(const Offset(195, 20));
      await t.pumpAndSettle();
      await t.tapAt(const Offset(195, 20));
      await t.pumpAndSettle();
    }
    handle.dispose();
  });

  testWidgets('the wallet forms have no Turkish text', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, '/cuzdan', size: const Size(390, 1200));
    for (final button in ['Add an account', 'Add a debt']) {
      final finder = find.text(button);
      if (finder.evaluate().isEmpty) continue;
      await t.ensureVisible(finder.first);
      await t.tap(finder.first);
      await t.pumpAndSettle();
      expectEnglish(t, button);
      await t.tapAt(const Offset(195, 20));
      await t.pumpAndSettle();
    }
    handle.dispose();
  });

  testWidgets('the starter rows follow the language', (t) async {
    await pumpApp(t, '/ayarlar');
    // The test database was seeded in Turkish; the app is English.
    final account = await t.runAsync(() => db.select(db.accounts).getSingle());
    expect(account!.name, 'Cash');
    final names = await t.runAsync(() => db.select(db.categories).get());
    expect(names!.map((c) => c.name), contains('Groceries'));
    expect(names.map((c) => c.name), isNot(contains('Market')));
  });
}
