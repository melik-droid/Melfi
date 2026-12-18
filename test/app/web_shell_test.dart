import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/home/home_parts.dart';
import 'package:melfi/features/settings/setting_row.dart';

import '../support/ledger.dart';
import '../support/payments.dart';
import '../support/recurring.dart';
import '../support/web.dart';

void main() {
  const sidebar = Key('sidebar');
  const bar = Key('bottomBar');
  const sheet = Key('sheet');

  Finder side(String label) =>
      find.descendant(of: find.byKey(sidebar), matching: find.text(label));

  Finder title() => find.byKey(const Key('pageTitle'));

  String titleText(WidgetTester t) => t.widget<Text>(title()).data!;

  Future<void> go(WidgetTester t, String label) async {
    await t.tap(side(label));
    await t.pumpAndSettle();
  }

  const pages = [
    ('/', 'Özet'),
    ('/hareketler', 'Hareketler'),
    ('/cuzdan', 'Cüzdan'),
    ('/birikim', 'Birikim'),
    ('/butce', 'Bütçe'),
    ('/tekrarlayanlar', 'Tekrarlayanlar'),
    ('/ayarlar', 'Ayarlar'),
  ];

  testWidgets('sidebar lists the seven pages and navigates', (t) async {
    await pumpWebApp(t);
    for (final (_, label) in pages) {
      expect(side(label), findsOneWidget, reason: label);
    }
    for (final (_, label) in pages.reversed) {
      await go(t, label);
      expect(titleText(t), label);
    }
  });

  testWidgets('web menu lists Birikim after Cüzdan', (t) async {
    await pumpWebApp(t);
    final cuzdan = t.getTopLeft(side('Cüzdan')).dy;
    final birikim = t.getTopLeft(side('Birikim')).dy;
    final butce = t.getTopLeft(side('Bütçe')).dy;
    expect(birikim, greaterThan(cuzdan));
    expect(butce, greaterThan(birikim));
  });

  testWidgets('the sidebar heads with the Melfi lockup', (t) async {
    final handle = t.ensureSemantics();
    for (final (mode, name) in [
      (ThemeMode.light, 'light'),
      (ThemeMode.dark, 'dark'),
    ]) {
      await pumpWebApp(t, prefs: AppPrefs(themeMode: mode));
      final image = t.widget<Image>(
        find.descendant(of: find.byKey(sidebar), matching: find.byType(Image)),
      );
      expect(
        (image.image as AssetImage).assetName,
        'assets/brand/lockup-$name.png',
      );
      expect(image.semanticLabel, 'Melfi');
    }
    // The name is part of the artwork, so it is not typed beside it.
    expect(side('Melfi'), findsNothing);
    handle.dispose();
  });

  testWidgets('no bottom bar when wide', (t) async {
    await pumpWebApp(t);
    expect(find.byKey(bar), findsNothing);
    expect(t.getSize(find.byKey(sidebar)).width, 220);
  });

  testWidgets('top bar Gider ekle opens the quick add dialog', (t) async {
    await pumpWebApp(t);
    await t.tap(find.bySemanticsLabel('Gider ekle'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('quickAdd')), findsOneWidget);
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('month arrows change Özet and Hareketler', (t) async {
    await pumpWebApp(
      t,
      moves: FakeMoves(moves: [mv('o', date: DateTime(2026, 10, 5))]),
    );
    expect(find.text('Kasım 2026'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Önceki ay'));
    await t.pumpAndSettle();
    expect(find.text('Ekim 2026'), findsOneWidget);
    expect(find.textContaining('Geçmiş bir aya'), findsOneWidget);
    await go(t, 'Hareketler');
    // The top bar's month and the side column's figures.
    expect(find.text('Ekim 2026'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Önceki ay'), findsOneWidget);
  });

  testWidgets('the top bar is one row at 1440', (t) async {
    // The test font is wider than Geist, hence the roomy window.
    await pumpWebApp(t, size: const Size(1440, 800));
    final y = t.getCenter(title()).dy;
    for (final label in ['Sonraki ay', 'Komut ara', 'Gider ekle']) {
      expect(
        t.getCenter(find.bySemanticsLabel(label)).dy,
        moreOrLessEquals(y, epsilon: 1),
        reason: label,
      );
    }
    expect(t.getTopRight(find.bySemanticsLabel('Gider ekle')).dx, 1416);
  });

  testWidgets('no month switcher on Cüzdan', (t) async {
    await pumpWebApp(t, location: '/cuzdan');
    expect(find.bySemanticsLabel('Önceki ay'), findsNothing);
  });

  testWidgets('Bütçe shows one month switcher', (t) async {
    await pumpWebApp(t, location: '/butce');
    expect(find.bySemanticsLabel('Sonraki ay'), findsOneWidget);
  });

  testWidgets('eye button hides every amount', (t) async {
    await pumpWebApp(
      t,
      moves: FakeMoves(moves: [mv('a', amount: 45000, note: 'Migros')]),
    );
    expect(find.textContaining('₺450'), findsWidgets);
    await t.tap(find.bySemanticsLabel('Tutarları gizle'));
    await t.pumpAndSettle();
    expect(find.textContaining('₺450'), findsNothing);
    expect(find.bySemanticsLabel('Tutarları göster'), findsOneWidget);
  });

  testWidgets('the sidebar has no theme switch and no key letters', (t) async {
    await pumpWebApp(t);
    expect(
      find.descendant(of: find.byKey(sidebar), matching: find.text('Koyu')),
      findsNothing,
    );
    for (final text in ['G O', 'G H', 'G A', '1', '2']) {
      expect(
        find.descendant(of: find.byKey(sidebar), matching: find.text(text)),
        findsNothing,
        reason: text,
      );
    }
  });

  testWidgets('Kısayollar lists the keys', (t) async {
    await pumpWebApp(t);
    await t.tap(find.byKey(const Key('sideShortcuts')));
    await t.pumpAndSettle();
    expect(find.text('Klavye kısayolları'), findsOneWidget);
    for (final (key, label) in [
      ('1', 'Özet'),
      ('2', 'Hareketler'),
      ('4', 'Birikim'),
      ('7', 'Ayarlar'),
      ('N', 'Gider ekle'),
    ]) {
      final row = find.byKey(Key('shortcut-$key'));
      expect(
        find.descendant(of: row, matching: find.text(label)),
        findsOneWidget,
        reason: key,
      );
      expect(
        find.descendant(of: row, matching: find.byType(KeyCap)),
        findsWidgets,
        reason: key,
      );
    }
    expect(find.byKey(const Key('shortcut-palette')), findsOneWidget);
  });

  testWidgets('the theme, with Sistem, is in Ayarlar > Görünüm', (t) async {
    await pumpWebApp(t);
    await go(t, 'Ayarlar');
    await t.tap(find.widgetWithText(SettingRow, 'Görünüm'));
    await t.pumpAndSettle();
    final dialog = find.byKey(sheet);
    await t.tap(find.descendant(of: dialog, matching: find.text('Koyu')));
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.byKey(sidebar))).brightness,
      Brightness.dark,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Sistem')),
      findsOneWidget,
    );
  });

  testWidgets('urgent dot on Cüzdan', (t) async {
    final handle = t.ensureSemantics();
    await pumpWebApp(t, wallet: paymentWallet());
    expect(find.byKey(const Key('walletDot')), findsOneWidget);
    expect(find.bySemanticsLabel('Cüzdan, ödeme uyarısı'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('Tekrarlayanlar page opens a rule in a dialog', (t) async {
    await pumpWebApp(
      t,
      location: '/tekrarlayanlar',
      recurring: FakeRecurring(rules: [rec('kira', name: 'Kira')]),
    );
    await t.tap(find.text('Kira'));
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(sheet)).width, 460);
  });

  testWidgets('Ayarlar page opens Görünüm in a dialog and has no '
      'Bildirimler row', (t) async {
    await pumpWebApp(t, location: '/ayarlar');
    expect(find.text('Bildirimler'), findsNothing);
    await t.tap(find.widgetWithText(SettingRow, 'Görünüm'));
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsOneWidget);
    expect(find.text('Sistem'), findsWidgets);
  });

  testWidgets('wide Özet and Hareketler drop their own headers', (t) async {
    await pumpWebApp(t);
    expect(find.byType(HomeHeader), findsNothing);
    expect(find.text('Gelir'), findsNothing);
    await go(t, 'Hareketler');
    expect(find.bySemanticsLabel('Hareket ekle'), findsNothing);
  });

  testWidgets('phone at 1280 keeps the bottom bar', (t) async {
    await pumpWebApp(t, phone: true);
    expect(find.byKey(bar), findsOneWidget);
    expect(find.byKey(sidebar), findsNothing);
  });

  testWidgets('resize keeps the search text on Hareketler', (t) async {
    await pumpWebApp(t, location: '/hareketler');
    await t.enterText(find.byType(TextField), 'migros');
    await t.pumpAndSettle();

    t.view.physicalSize = const Size(500, 800);
    await t.pumpAndSettle();
    expect(find.byKey(bar), findsOneWidget);
    expect(find.text('migros'), findsOneWidget);

    t.view.physicalSize = const Size(1280, 800);
    await t.pumpAndSettle();
    expect(find.text('migros'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('resize while on Ayarlar shows it with no tab selected', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    await pumpWebApp(t, location: '/ayarlar');
    t.view.physicalSize = const Size(500, 800);
    await t.pumpAndSettle();

    expect(find.text('Ayarlar'), findsOneWidget);
    for (final (_, label) in pages.take(4)) {
      final tab = find.descendant(
        of: find.byKey(bar),
        matching: find.text(label),
      );
      expect(
        t.getSemantics(tab),
        isNot(isSemantics(isSelected: true)),
        reason: label,
      );
    }
    expect(t.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('no overflow at 720 with text scale 1.6', (t) async {
    await pumpWebApp(
      t,
      size: const Size(720, 700),
      textScale: 1.6,
      wallet: paymentWallet(),
    );
    for (final (_, label) in pages) {
      await go(t, label);
      expect(t.takeException(), isNull, reason: label);
    }
  });

  group('the sidebar tray', () {
    Finder item(int i) => find.byKey(ValueKey('sideItem$i'));
    final pill = find.byKey(const Key('sidePill'));

    testWidgets('the sidebar is a tray', (t) async {
      await pumpWebApp(t);
      final box = t.widget<Container>(find.byKey(sidebar));
      final d = box.decoration! as BoxDecoration;
      final c = MelfiColors.light;
      expect(d.color, c.tray);
      expect(d.borderRadius, BorderRadius.circular(Radii.tile));
      expect(d.border, isNull);
      final rect = t.getRect(find.byKey(sidebar));
      expect(rect.left, 12);
      expect(rect.top, 12);
      expect(rect.bottom, 800 - 12);
    });

    testWidgets('the selected pill slides to the chosen page', (t) async {
      await pumpWebApp(t);
      await t.pumpAndSettle();
      final from = t.getTopLeft(item(0)).dy;
      final to = t.getTopLeft(item(1)).dy;
      expect(t.getTopLeft(pill).dy, from);
      await t.tap(side('Hareketler'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      final mid = t.getTopLeft(pill).dy;
      expect(mid, greaterThan(from));
      expect(mid, lessThan(to));
      await t.pumpAndSettle();
      expect(t.getTopLeft(pill).dy, to);
      final press = find.descendant(
        of: item(1),
        matching: find.byType(Pressable),
      );
      expect(t.getSize(pill).height, t.getSize(press).height);
      expect(
        t
            .widget<DecoratedBox>(
              find
                  .descendant(of: pill, matching: find.byType(DecoratedBox))
                  .first,
            )
            .decoration,
        isA<BoxDecoration>().having(
          (d) => d.color,
          'color',
          MelfiColors.light.inner,
        ),
      );
    });

    testWidgets('the pill follows a text size change', (t) async {
      await pumpWebApp(t);
      await t.pumpAndSettle();
      await t.tap(side('Hareketler'));
      await t.pumpAndSettle();
      // Large enough that the items grow, not only move.
      t.platformDispatcher.textScaleFactorTestValue = 2;
      await t.pump();
      final press = find.descendant(
        of: item(1),
        matching: find.byType(Pressable),
      );
      // The next frame already matches: no slide from the old size.
      await t.pump();
      final want = t.getRect(press);
      final got = t.getRect(pill);
      expect(got.top, moreOrLessEquals(want.top, epsilon: 1));
      expect(got.height, moreOrLessEquals(want.height, epsilon: 1));
      await t.pumpAndSettle();
      expect(t.getRect(pill).top, moreOrLessEquals(want.top, epsilon: 1));
      expect(
        t.getRect(pill).height,
        moreOrLessEquals(t.getRect(press).height, epsilon: 1),
      );
    });

    testWidgets('the pill jumps with reduced motion', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pumpWebApp(t);
      await t.pumpAndSettle();
      await t.tap(side('Hareketler'));
      await t.pump();
      await t.pump();
      expect(t.getTopLeft(pill).dy, t.getTopLeft(item(1)).dy);
    });
  });
}
