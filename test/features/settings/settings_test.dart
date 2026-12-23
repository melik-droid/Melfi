import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:melfi/features/settings/setting_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/settings/appearance_page.dart';
import 'package:melfi/features/settings/general_page.dart';
import 'package:melfi/features/settings/settings_page.dart';

import '../../support/account.dart';
import '../../support/db.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';

void main() {
  late AppDatabase db;

  Future<ProviderContainer> open(
    WidgetTester t,
    SheetPage page, {
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    db = testDb();
    addTearDown(() async {
      // Lets go of what the pages watch in the database.
      await closeApp(t);
      await db.close();
    });
    await t.runAsync(db.readSettings);
    await pumpSheet(
      t,
      page,
      overrides: [
        databaseProvider.overrideWithValue(db),
        ...ledgerOverrides(prefs: prefs),
      ],
      size: size,
      textScale: textScale,
    );
    return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
  }

  group('the settings root', () {
    testWidgets('each group is a tray with its rows on an inner card', (
      t,
    ) async {
      await open(t, settingsPage(), size: const Size(390, 1200));
      for (final title in ['app', 'records', 'wallet', 'data']) {
        final tray = find.byKey(Key('settingsGroup-$title'));
        expect(t.widget<Tile>(tray).kind, TileKind.tray, reason: title);
      }
      expect(
        find.descendant(
          of: find.descendant(
            of: find.byKey(const Key('settingsGroup-app')),
            matching: find.byType(InnerCard),
          ),
          matching: find.text('Görünüm'),
        ),
        findsOneWidget,
      );
      expect(find.byType(SettingCard), findsNothing);
    });

    testWidgets('sub-pages keep their look', (t) async {
      await open(t, settingsPage(), size: const Size(390, 1200));
      await t.tap(find.text('Genel'));
      await t.pumpAndSettle();
      expect(find.byType(SettingCard), findsWidgets);
    });

    testWidgets('groups its rows', (t) async {
      await open(
        t,
        settingsPage(),
        prefs: const AppPrefs(themeMode: ThemeMode.dark),
        size: const Size(390, 1200),
      );
      final order = [
        'Uygulama',
        'Görünüm',
        'Genel',
        'Kayıtlar',
        'Tekrarlayanlar',
        'Kategoriler',
        'Bütçe',
        'Cüzdan',
        'Kart sırası ve varsayılan',
        'Kart uyarıları',
        'Veri',
        'Ay sonu özeti',
        'Verilerim',
      ];
      var above = 0.0;
      for (final text in order) {
        final top = t.getTopLeft(find.text(text)).dy;
        expect(top, greaterThan(above), reason: text);
        above = top;
      }
      expect(find.text('Koyu'), findsOneWidget);
      expect(find.text('Eşitleme'), findsNothing);
    });

    for (final (row, shows) in [
      ('Genel', 'Açılışta gider ekranı'),
      ('Kart sırası ve varsayılan', 'Eklenme sırasına dön'),
      ('Ay sonu özeti', 'Belgeyi kopyala'),
      ('Verilerim', 'Yedek indir'),
    ]) {
      testWidgets('$row opens', (t) async {
        await open(t, settingsPage());
        await tapOn(t, find.text(row));
        expect(find.text(shows), findsOneWidget);
      });
    }

    testWidgets('no overflow on a small screen with large text', (t) async {
      await open(t, settingsPage(), size: const Size(320, 640), textScale: 1.6);
      expect(t.takeException(), isNull);
    });
  });

  group('Görünüm', () {
    testWidgets('Görünüm switches the lively intro', (t) async {
      final container = await open(t, appearancePage());
      expect(find.text('Canlı açılış'), findsOneWidget);
      expect(
        find.text('Sayfalar açılırken karolar sırayla gelir.'),
        findsOneWidget,
      );
      expect(container.read(prefsProvider).livelyIntro, isTrue);
      await tapOn(t, find.text('Canlı açılış'));
      expect(container.read(prefsProvider).livelyIntro, isFalse);
      final stored = await t.runAsync(db.readSettings);
      expect(stored!['lively_intro'], '0');
    });

    testWidgets('the switch sits between hiding amounts and haptics', (
      t,
    ) async {
      await open(t, appearancePage(), size: const Size(390, 1200));
      final hide = t.getTopLeft(find.text('Tutarları gizle')).dy;
      final lively = t.getTopLeft(find.text('Canlı açılış')).dy;
      final haptics = t.getTopLeft(find.text('Dokunsal geri bildirim')).dy;
      expect(hide < lively && lively < haptics, isTrue);
    });
  });

  group('Genel', () {
    testWidgets('names the default payment and opens the choice', (t) async {
      await open(t, generalPage());
      expect(find.text('Varsayılan ödeme'), findsOneWidget);
      expect(find.text('Maximum ••4821'), findsOneWidget);
      expect(
        find.text('Uygulamayı açınca tuş takımı hazır gelir.'),
        findsOneWidget,
      );
      await tapOn(t, find.text('Varsayılan ödeme'));
      expect(find.text('Gider eklerken bu seçili gelir.'), findsOneWidget);
    });

    testWidgets('the launch switch is saved', (t) async {
      final container = await open(t, generalPage());
      expect(container.read(prefsProvider).openAddOnLaunch, isFalse);
      await tapOn(t, find.text('Açılışta gider ekranı'));
      expect(container.read(prefsProvider).openAddOnLaunch, isTrue);
      final stored = await t.runAsync(db.readSettings);
      expect(stored!['open_add_on_launch'], '1');
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await open(t, generalPage(), size: const Size(320, 640), textScale: 1.6);
      expect(t.takeException(), isNull);
    });
  });

  group('opening on the expense screen', () {
    Future<void> launch(WidgetTester t, {required bool open}) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      db = testDb();
      await t.runAsync(db.readSettings);
      final router = buildRouter();
      addTearDown(router.dispose);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ...ledgerOverrides(prefs: AppPrefs(openAddOnLaunch: open)),
          ],
          child: MelfiApp(router: router),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('shows the keypad once', (t) async {
      await launch(t, open: true);
      expect(find.byType(Keypad), findsOneWidget);
      await t.tapAt(const Offset(195, 10));
      await t.pumpAndSettle();
      expect(find.byType(Keypad), findsNothing);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.byType(Keypad), findsNothing);
    });

    testWidgets('stays away when the switch is off', (t) async {
      await launch(t, open: false);
      expect(find.byType(Keypad), findsNothing);
    });
  });

  test('the launch choice is off unless stored', () {
    expect(const AppPrefs().openAddOnLaunch, isFalse);
    expect(
      AppPrefs.fromSettings({'open_add_on_launch': '1'}).openAddOnLaunch,
      isTrue,
    );
  });

  test('reload reads the stored preferences again', () async {
    final db = testDb();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    expect(container.read(prefsProvider).showKurus, isTrue);
    await db.setSetting('show_kurus', '0');
    await container.read(prefsProvider.notifier).reload();
    expect(container.read(prefsProvider).showKurus, isFalse);
  });
}
