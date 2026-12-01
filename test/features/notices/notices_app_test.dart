import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/budget/budget_screen.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/settings/notices_page.dart';
import 'package:melfi/features/settings/settings_page.dart';
import 'package:melfi/features/wallet/wallet_screen.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../../support/db.dart';
import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/notices.dart';
import '../../support/sheet.dart';

void main() {
  late AppDatabase db;
  late FakeNotices gateway;

  Future<ProviderContainer> launch(
    WidgetTester t, {
    AppPrefs prefs = const AppPrefs(),
    FakeNotices? notices,
    bool asked = false,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    gateway = notices ?? FakeNotices();
    db = testDb();
    await t.runAsync(() async {
      await db.readSettings();
      if (asked) await db.setSetting('notifications_asked', '1');
    });
    final router = buildRouter();
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(prefs: prefs, notices: gateway),
        ],
        child: MelfiApp(router: router),
      ),
    );
    await t.runAsync(pumpEventQueue);
    await t.pumpAndSettle();
    return ProviderScope.containerOf(t.element(find.byType(MelfiApp)));
  }

  Future<void> tapNotice(WidgetTester t, String route) async {
    gateway.tap(route);
    await t.runAsync(pumpEventQueue);
    await t.pumpAndSettle();
  }

  group('the permission', () {
    List<String> requests() => [
      for (final c in gateway.calls)
        if (c == 'request') c,
    ];

    testWidgets('is asked at the first launch, once', (t) async {
      await launch(t, notices: FakeNotices(granted: false));
      expect(requests(), ['request']);
      final stored = await t.runAsync(db.readSettings);
      expect(stored!['notifications_asked'], '1');
    });

    testWidgets('is not asked again', (t) async {
      await launch(t, asked: true);
      expect(requests(), isEmpty);
    });

    testWidgets('is not asked with everything off', (t) async {
      await launch(
        t,
        prefs: const AppPrefs(
          notices: NoticePrefs(evening: false, statement: false, due: false),
        ),
      );
      expect(requests(), isEmpty);
    });

    testWidgets('is not asked on the web', (t) async {
      await launch(t, notices: FakeNotices(supported: false));
      expect(gateway.calls, isEmpty);
    });

    testWidgets('the app schedules its notices', (t) async {
      await launch(t);
      expect(gateway.keys, contains('evening:2026-11-30'));
    });
  });

  group('a tap', () {
    testWidgets('on the evening reminder opens the keypad', (t) async {
      await launch(t);
      await tapNotice(t, 'add');
      expect(find.byType(Keypad), findsOneWidget);
    });

    testWidgets('on a card notice opens that card', (t) async {
      final container = await launch(t);
      await tapNotice(t, 'card:max');
      expect(find.byType(WalletScreen), findsOneWidget);
      expect(container.read(walletViewProvider).selectedCardId, 'max');
    });

    testWidgets('on a gone card opens Özet', (t) async {
      final container = await launch(t);
      await tapNotice(t, 'budget');
      await tapNotice(t, 'card:gone');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(container.read(walletViewProvider).selectedCardId, isNull);
    });

    testWidgets('on a budget notice opens Bütçe', (t) async {
      await launch(t);
      await tapNotice(t, 'budget');
      expect(find.byType(BudgetScreen), findsOneWidget);
    });

    for (final route in ['home', 'nonsense']) {
      testWidgets('on "$route" closes sheets and shows Özet', (t) async {
        await launch(t);
        await tapNotice(t, 'budget');
        await tapNotice(t, 'add');
        expect(find.byType(Keypad), findsOneWidget);
        await tapNotice(t, route);
        expect(find.byType(Keypad), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
      });
    }

    testWidgets('that started the app is followed', (t) async {
      await launch(t, notices: FakeNotices(launch: 'budget'));
      expect(find.byType(BudgetScreen), findsOneWidget);
    });

    testWidgets('wins over the opening keypad', (t) async {
      await launch(
        t,
        prefs: const AppPrefs(openAddOnLaunch: true),
        notices: FakeNotices(launch: 'card:max'),
      );
      expect(find.byType(Keypad), findsNothing);
      expect(find.byType(WalletScreen), findsOneWidget);
    });

    testWidgets('and the opening keypad appears once together', (t) async {
      await launch(
        t,
        prefs: const AppPrefs(openAddOnLaunch: true),
        notices: FakeNotices(launch: 'add'),
      );
      expect(find.byType(Keypad), findsOneWidget);
    });
  });

  group('the Bildirimler page', () {
    Future<ProviderContainer> open(
      WidgetTester t, {
      SheetPage? page,
      AppPrefs prefs = const AppPrefs(),
      FakeNotices? notices,
      bool phone = true,
      Size size = const Size(390, 1100),
      double textScale = 1,
    }) async {
      gateway = notices ?? FakeNotices();
      db = testDb();
      addTearDown(db.close);
      await t.runAsync(db.readSettings);
      await pumpSheet(
        t,
        page ?? noticesPage(),
        overrides: [
          databaseProvider.overrideWithValue(db),
          phoneProvider.overrideWithValue(phone),
          ...ledgerOverrides(prefs: prefs, notices: gateway),
        ],
        size: size,
        textScale: textScale,
      );
      return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
    }

    MSwitchRow row(WidgetTester t, String label) =>
        t.widget<MSwitchRow>(find.widgetWithText(MSwitchRow, label));

    testWidgets('shows every switch with its default', (t) async {
      await open(t);
      for (final text in [
        'Bildirimler',
        'Ekstre',
        'Kart son ödemesi',
        'Kaç gün kala uyarılacağı Kart uyarıları’nda.',
        'Akşam hatırlatması',
        'Yalnızca o gün hiç kayıt girmediysen.',
        '20:00',
        '21:00',
        '22:00',
        'Diğer bildirimler',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(row(t, 'Kesim gününde tutarı sor').value, isTrue);
      expect(row(t, 'Yaklaşınca uyar').value, isTrue);
      expect(row(t, 'Hatırlat').value, isTrue);
      expect(row(t, 'Tekrarlayan yazıldığında').value, isFalse);
      expect(row(t, 'Bütçe uyarısı').value, isFalse);
      expect(find.text('Telefon bildirimlere izin vermiyor.'), findsNothing);
    });

    testWidgets('each switch and the hour are saved', (t) async {
      final haptics = recordHaptics(t);
      final container = await open(t);
      NoticePrefs notices() => container.read(prefsProvider).notices;
      haptics.clear();
      await tapOn(t, find.text('22:00'));
      expect(notices().eveningHour, 22);
      expect(haptics, ['selectionClick']);
      await tapOn(t, find.text('Kesim gününde tutarı sor'));
      await tapOn(t, find.text('Yaklaşınca uyar'));
      await tapOn(t, find.text('Tekrarlayan yazıldığında'));
      await tapOn(t, find.text('Bütçe uyarısı'));
      await tapOn(t, find.text('Hatırlat'));
      expect(
        notices(),
        const NoticePrefs(
          evening: false,
          eveningHour: 22,
          statement: false,
          due: false,
          written: true,
          budget: true,
        ),
      );
      // The hours mean nothing while the reminder is off.
      expect(find.text('22:00'), findsNothing);
      final stored = await t.runAsync(db.readSettings);
      expect(stored!['notify_budget'], '1');
    });

    testWidgets('a missing permission can be asked for', (t) async {
      await open(t, notices: FakeNotices(granted: false));
      expect(find.text('Telefon bildirimlere izin vermiyor.'), findsOneWidget);
      await tapOn(t, find.text('İzin ver'));
      expect(gateway.calls, contains('request'));
      expect(find.text('İzin ver'), findsNothing);
    });

    testWidgets('a refused permission says where to go', (t) async {
      final fake = FakeNotices(granted: false)..grantOnRequest = false;
      await open(t, notices: fake);
      await tapOn(t, find.text('İzin ver'));
      expect(
        find.text('İzni telefonun ayarlarından açabilirsin.'),
        findsOneWidget,
      );
      expect(find.text('İzin ver'), findsOneWidget);
    });

    testWidgets('coming back from the phone settings rechecks', (t) async {
      final fake = FakeNotices(granted: false);
      await open(t, notices: fake);
      fake.granted = true;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('İzin ver'), findsNothing);
    });

    for (final (prefs, value) in [
      (const AppPrefs(), '21:00'),
      (const AppPrefs(notices: NoticePrefs(evening: false)), 'Kapalı'),
    ]) {
      testWidgets('the settings row reads $value and opens it', (t) async {
        await open(t, page: settingsPage(), prefs: prefs);
        expect(find.text(value), findsOneWidget);
        await tapOn(t, find.text('Bildirimler'));
        expect(find.text('Diğer bildirimler'), findsOneWidget);
      });
    }

    testWidgets('the web settings have no row', (t) async {
      await open(t, page: settingsPage(), phone: false);
      expect(find.text('Bildirimler'), findsNothing);
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await open(
        t,
        notices: FakeNotices(granted: false),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  });
}
