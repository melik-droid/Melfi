import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/savings/savings_screen.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../support/db.dart';
import '../support/haptics.dart';
import '../support/ledger.dart';
import '../support/payments.dart';
import '../support/wallet.dart';

void main() {
  late AppDatabase db;
  const bar = Key('bottomBar');

  Future<void> pumpApp(
    WidgetTester t, {
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
    String location = '/',
    bool settle = true,
    Wallet? wallet,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    db = testDb();
    await t.runAsync(db.readSettings);
    final router = buildRouter(initialLocation: location);
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(prefs: prefs, wallet: wallet ?? testWallet()),
        ],
        child: MelfiApp(router: router),
      ),
    );
    if (settle) await t.pumpAndSettle();
  }

  Finder tab(String label) =>
      find.descendant(of: find.byKey(bar), matching: find.text(label));

  Brightness brightness(WidgetTester t) =>
      Theme.of(t.element(find.byType(ToastHost))).brightness;

  /// Records whether Android is told that Flutter handles the back button;
  /// when it is not, the system closes the app without asking.
  bool Function() trackBackFlag(WidgetTester t) {
    var handles = false;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          handles = call.arguments as bool;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    return () => handles;
  }

  Future<bool> back(WidgetTester t) async {
    final handled = await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    return handled;
  }

  testWidgets('back returns to Özet from another tab, then leaves the app', (
    t,
  ) async {
    final flag = trackBackFlag(t);
    await pumpApp(t);
    for (final label in ['Hareketler', 'Cüzdan', 'Birikim', 'Bütçe']) {
      await t.tap(tab(label));
      await t.pumpAndSettle();
      expect(flag(), isTrue, reason: label);

      expect(await back(t), isTrue, reason: label);

      expect(
        t.getSemantics(tab('Özet')),
        isSemantics(isSelected: true),
        reason: label,
      );
      expect(flag(), isFalse, reason: label);
    }
    expect(await back(t), isFalse);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('back closes an open card before leaving Cüzdan', (t) async {
    await pumpApp(
      t,
      location: '/cuzdan',
      wallet: testWallet(cards: [cardRow('max', name: 'Maximum')]),
    );
    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(find.text('Tüm kartlar'), findsOneWidget);

    expect(await back(t), isTrue);

    expect(find.text('Tüm kartlar'), findsNothing);
    expect(t.getSemantics(tab('Cüzdan')), isSemantics(isSelected: true));

    expect(await back(t), isTrue);
    expect(t.getSemantics(tab('Özet')), isSemantics(isSelected: true));
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('tapping the open tab again returns to its first view', (
    t,
  ) async {
    await pumpApp(
      t,
      location: '/cuzdan',
      wallet: testWallet(cards: [cardRow('max', name: 'Maximum')]),
    );
    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(find.text('Tüm kartlar'), findsOneWidget);

    await t.tap(tab('Cüzdan'));
    await t.pumpAndSettle();

    expect(find.text('Tüm kartlar'), findsNothing);
    expect(t.getSemantics(tab('Cüzdan')), isSemantics(isSelected: true));
  });

  testWidgets('tapping the open tab again scrolls it to the top', (t) async {
    await pumpApp(t, size: const Size(390, 400));
    final list = find.byType(Scrollable).first;
    final state = t.state<ScrollableState>(list);
    state.position.jumpTo(state.position.maxScrollExtent);
    await t.pump();
    final scrolled = state.position.pixels;

    await t.tap(tab('Özet'));
    await t.pumpAndSettle();

    expect(scrolled, greaterThan(0), reason: 'page must be scrollable');
    expect(state.position.pixels, 0);
  });

  testWidgets('back closes a sheet and stays on its tab', (t) async {
    final flag = trackBackFlag(t);
    await pumpApp(t, location: '/hareketler');
    await t.tap(find.bySemanticsLabel('Hareket ekle'));
    await t.pumpAndSettle();
    expect(flag(), isTrue);

    expect(await back(t), isTrue);

    expect(find.text('Tutar gir'), findsNothing);
    expect(t.getSemantics(tab('Hareketler')), isSemantics(isSelected: true));
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('the haptics setting switches vibrations off', (t) async {
    final log = recordHaptics(t);
    await pumpApp(t, prefs: const AppPrefs(haptics: false));
    await t.tap(tab('Hareketler'));
    await t.pumpAndSettle();
    expect(log, isEmpty);
  });

  testWidgets('changing tabs clicks once', (t) async {
    final log = recordHaptics(t);
    await pumpApp(t);
    await t.tap(tab('Özet'));
    await t.tap(tab('Hareketler'));
    await t.pumpAndSettle();
    expect(log, ['selectionClick']);
  });

  testWidgets('first frame is dark for a dark user', (t) async {
    await pumpApp(
      t,
      prefs: const AppPrefs(themeMode: ThemeMode.dark),
      settle: false,
    );
    expect(brightness(t), Brightness.dark);
  });

  testWidgets('Material texts are Turkish', (t) async {
    await pumpApp(t);
    final context = t.element(find.byKey(bar));
    expect(MaterialLocalizations.of(context).okButtonLabel, 'Tamam');
    expect(Localizations.localeOf(context), const Locale('tr'));
  });

  testWidgets('a chosen language wins over the device', (t) async {
    await pumpApp(t, prefs: const AppPrefs(language: AppLanguage.en));
    final context = t.element(find.byKey(bar));
    expect(MaterialLocalizations.of(context).okButtonLabel, 'OK');
    expect(Localizations.localeOf(context), const Locale('en'));
  });

  testWidgets('another device language gets English', (t) async {
    t.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    await pumpApp(t);
    final context = t.element(find.byKey(bar));
    expect(Localizations.localeOf(context), const Locale('en'));
  });

  testWidgets('bottom bar has five tabs in order', (t) async {
    await pumpApp(t);
    final labels = [
      for (final w in t.widgetList<Text>(
        find.descendant(of: find.byKey(bar), matching: find.byType(Text)),
      ))
        w.data,
    ];
    expect(labels, ['Özet', 'Hareketler', 'Cüzdan', 'Birikim', 'Bütçe']);
  });

  testWidgets('tapping Birikim opens /birikim', (t) async {
    await pumpApp(t);
    await t.tap(tab('Birikim'));
    await t.pumpAndSettle();
    expect(find.byType(SavingsScreen), findsOneWidget);
    expect(t.getSemantics(tab('Birikim')), isSemantics(isSelected: true));
  });

  testWidgets('five tabs switch screens', (t) async {
    await pumpApp(t);
    expect(find.text('Bu ay kalan'), findsOneWidget);
    for (final (label, screen) in [
      ('Hareketler', find.text('Bu ayda kayıt yok.')),
      ('Cüzdan', find.text('Henüz kart eklemedin.')),
      ('Birikim', find.byType(SavingsScreen)),
      (
        'Bütçe',
        find.text('Harcamalara sınır koy, ilerlemesi burada görünsün.'),
      ),
      ('Özet', find.text('Bu ay kalan')),
    ]) {
      await t.tap(tab(label));
      await t.pumpAndSettle();
      expect(screen, findsOneWidget, reason: label);
      expect(
        t.getSemantics(tab(label)),
        isSemantics(isSelected: true, isButton: true),
        reason: label,
      );
    }
    expect(t.getSemantics(tab('Bütçe')), isSemantics(isSelected: false));
    // Özet's only button is `Gider ekle`.
    expect(find.byType(MButton), findsOneWidget);
    expect(find.text('Gider ekle'), findsOneWidget);
  });

  testWidgets('an unknown address opens Özet', (t) async {
    await pumpApp(t, location: '/yok');
    expect(find.text('Bu ay kalan'), findsOneWidget);
    expect(find.text('Gider ekle'), findsOneWidget);
  });

  testWidgets('the logo follows the theme', (t) async {
    String logo() =>
        (t.widget<Image>(find.byType(Image)).image as AssetImage).assetName;
    await pumpApp(t, prefs: const AppPrefs(themeMode: ThemeMode.light));
    expect(logo(), 'assets/brand/mark-light.png');
    await pumpApp(t, prefs: const AppPrefs(themeMode: ThemeMode.dark));
    expect(logo(), 'assets/brand/mark-dark.png');
  });

  testWidgets('Ayarlar lists Görünüm and Kategoriler', (t) async {
    await pumpApp(t);
    await t.tap(find.bySemanticsLabel('Ayarlar'));
    await t.pumpAndSettle();
    expect(find.text('Ayarlar'), findsOneWidget);
    expect(find.text('Görünüm'), findsOneWidget);
    expect(find.text('Kategoriler'), findsOneWidget);
  });

  testWidgets('settings changes the theme and stores it', (t) async {
    await pumpApp(t, prefs: const AppPrefs(themeMode: ThemeMode.light));
    await t.tap(find.bySemanticsLabel('Ayarlar'));
    await t.pumpAndSettle();
    expect(find.text('Görünüm'), findsOneWidget);

    await t.tap(find.text('Görünüm'));
    await t.pumpAndSettle();

    await t.tap(find.text('Koyu'));
    await t.pumpAndSettle();
    expect(brightness(t), Brightness.dark);

    await t.tap(find.text('Kuruşları göster'));
    await t.tap(find.text('Tutarları gizle'));
    await t.pumpAndSettle();
    final stored = await t.runAsync(db.readSettings);
    expect(stored, {
      'theme_mode': 'dark',
      'show_kurus': '0',
      'hide_amounts': '1',
      // Written at the first start.
      'notifications_asked': '1',
    });
  });

  testWidgets('a focused setting row keeps its ring inside the card', (
    t,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await pumpApp(t);
    await t.tap(find.bySemanticsLabel('Ayarlar'));
    await t.pumpAndSettle();
    final cards = find.byType(InnerCard);
    final ring = find.byKey(const Key('focusRing'));
    for (var i = 0; i < 12; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      if (ring.evaluate().isEmpty) continue;
      final rect = t.getRect(ring);
      for (var n = 0; n < cards.evaluate().length; n++) {
        final card = t.getRect(cards.at(n));
        if (card.contains(rect.center)) {
          expect(card.intersect(rect), rect);
          return;
        }
      }
    }
    fail('no setting row took focus');
  });

  testWidgets('no overflow at 320×640 with text scale 1.6', (t) async {
    await pumpApp(t, size: const Size(320, 640), textScale: 1.6);
    for (final label in ['Hareketler', 'Cüzdan', 'Bütçe', 'Özet']) {
      await t.tap(tab(label));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: label);
    }
    await t.tap(find.bySemanticsLabel('Ayarlar'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: 'sheet');
  });

  testWidgets('content is at most 560 wide on a wide screen', (t) async {
    await pumpApp(t, size: const Size(1200, 900));
    final text = find.text('Bu ay kalan');
    final screen = find.ancestor(of: text, matching: find.byType(ListView));
    expect(t.getSize(screen).width, 560);
    expect(t.getCenter(screen).dx, 600);
  });

  testWidgets('a near or late card payment dots the Cüzdan tab', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, wallet: paymentWallet());
    expect(find.byKey(const Key('walletDot')), findsOneWidget);
    expect(find.bySemanticsLabel('Cüzdan, ödeme uyarısı'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('no warning, no dot', (t) async {
    await pumpApp(t);
    expect(find.byKey(const Key('walletDot')), findsNothing);
  });
}
