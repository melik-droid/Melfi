import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/features/budget/budget_screen.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/notices/notice_sync.dart';
import 'package:melfi/features/onboarding/onboarding_screen.dart';
import 'package:melfi/features/wallet/wallet_screen.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../../generated_migrations/schema.dart';
import '../../support/db.dart';
import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';
import '../../support/ledger.dart';
import '../../support/notices.dart';

void main() {
  Future<bool> waiting(AppDatabase db) async =>
      AppPrefs.fromSettings(await db.readSettings()).onboarding;

  Future<void> end(AppDatabase db) async {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialPrefsProvider.overrideWithValue(
          const AppPrefs(onboarding: true),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(prefsProvider.notifier).endOnboarding();
    expect(container.read(prefsProvider).onboarding, isFalse);
  }

  group('who sees it', () {
    test('a new database does, until it ends', () async {
      final db = testDb(firstLaunch: true);
      addTearDown(db.close);
      expect(await waiting(db), isTrue);
      await end(db);
      expect(await waiting(db), isFalse);
      expect(await db.readSettings(), isEmpty);
    });

    for (final from in [1, 2, 3]) {
      test('a database of schema $from without records does not', () async {
        final verifier = SchemaVerifier(GeneratedHelper());
        final schema = await verifier.schemaAt(from);
        final db = AppDatabase(schema.newConnection());
        addTearDown(db.close);
        expect(await waiting(db), isFalse);
      });
    }

    test('nor do preferences that could not be read', () async {
      final prefs = await loadPrefs(() async => throw StateError('disk'));
      expect(prefs.onboarding, isFalse);
    });

    test('"Tümünü sil" and a backup do not bring it back', () async {
      final fresh = testDb(firstLaunch: true);
      final db = testDb(firstLaunch: true);
      addTearDown(fresh.close);
      addTearDown(db.close);
      final file = await BackupRepo(fresh).export();
      await end(db);
      final repo = BackupRepo(db);
      await repo.wipe(language: 'tr');
      expect(await waiting(db), isFalse);
      await repo.restore(file);
      expect(await waiting(db), isFalse);
    });

    test('taking the records of an account leaves it as it is', () async {
      final server = FakeSyncServer();
      final first = Device(server);
      final done = Device(server);
      final midway = Device(server);
      for (final device in [first, midway]) {
        await device.db.setSetting(onboardingKey, 'pending');
      }
      await uploadAll(first);
      for (final device in [done, midway]) {
        await device.switcher.link(syncUser, keepDevice: false);
        await device.engine.run();
      }
      expect(await waiting(done.db), isFalse);
      expect(await waiting(midway.db), isTrue);
      // Nor does a set that replaces the records later.
      await first.switcher.replaceEverything(
        () => first.backups.backup.wipe(language: 'tr'),
      );
      for (final device in [done, midway]) {
        await device.engine.run();
      }
      expect(await waiting(done.db), isFalse);
      expect(await waiting(midway.db), isTrue);
      // The automatic copies hold no mark either.
      for (final copy in await done.db.select(done.db.autoBackups).get()) {
        await done.backups.backup.restore(copy.content);
        expect(await waiting(done.db), isFalse);
      }
    });
  });

  group('the preference', () {
    test('a reload neither ends it nor brings it back', () async {
      final db = testDb(firstLaunch: true);
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialPrefsProvider.overrideWithValue(
            AppPrefs.fromSettings(await db.readSettings()),
          ),
        ],
      );
      addTearDown(container.dispose);
      final prefs = container.read(prefsProvider.notifier);
      await prefs.reload();
      expect(container.read(prefsProvider).onboarding, isTrue);
      await prefs.endOnboarding();
      // As if it could not be deleted.
      await db.setSetting(onboardingKey, 'pending');
      await prefs.reload();
      expect(container.read(prefsProvider).onboarding, isFalse);
    });

    test('a mark that cannot be deleted does not keep the user out', () async {
      final db = testDb(firstLaunch: true);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialPrefsProvider.overrideWithValue(
            AppPrefs.fromSettings(await db.readSettings()),
          ),
        ],
      );
      addTearDown(container.dispose);
      await db.customStatement(
        'CREATE TRIGGER refuse BEFORE DELETE ON settings '
        "BEGIN SELECT RAISE(ABORT, 'no'); END",
      );
      addTearDown(db.close);
      final errors = <FlutterErrorDetails>[];
      final before = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = before);
      await container.read(prefsProvider.notifier).endOnboarding();
      FlutterError.onError = before;
      expect(container.read(prefsProvider).onboarding, isFalse);
      expect(errors, hasLength(1));
    });

    test('the permission can be marked as asked', () async {
      final db = testDb();
      addTearDown(db.close);
      final notices = FakeNotices(granted: false);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(notices: notices),
        ],
      );
      addTearDown(container.dispose);
      await container.read(noticesAskedProvider)();
      await container.read(askForNoticesProvider)();
      expect(notices.calls, isEmpty);
    });
  });

  group('the app', () {
    late AppDatabase db;
    late FakeNotices gateway;

    /// Starts the app on [db] as main does, at the address [at].
    Future<ProviderContainer> launch(
      WidgetTester t, {
      String at = '/',
      bool phone = true,
      FakeNotices? notices,
      Map<String, String> settings = const {},
    }) async {
      t.view.physicalSize = phone
          ? const Size(390, 844)
          : const Size(1280, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.defaultRouteNameTestValue = at;
      addTearDown(t.platformDispatcher.clearDefaultRouteNameTestValue);
      gateway = notices ?? FakeNotices(supported: phone);
      final prefs = await t.runAsync(() async {
        for (final MapEntry(:key, :value) in settings.entries) {
          await db.setSetting(key, value);
        }
        return loadPrefs(db.readSettings);
      });
      await t.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            databaseProvider.overrideWithValue(db),
            phoneProvider.overrideWithValue(phone),
            ...ledgerOverrides(prefs: prefs!, notices: gateway),
          ],
          child: const MelfiApp(),
        ),
      );
      await t.runAsync(pumpEventQueue);
      await t.pumpAndSettle();
      return ProviderScope.containerOf(t.element(find.byType(MelfiApp)));
    }

    /// Goes through the first launch; the phone also asks about
    /// notifications.
    Future<void> start(WidgetTester t, {String notices = 'Şimdi değil'}) async {
      for (final label in ['Başla', if (gateway.supported) notices]) {
        await t.ensureVisible(find.text(label));
        await t.tap(find.text(label));
        await t.runAsync(pumpEventQueue);
        await t.pumpAndSettle();
      }
    }

    Future<void> tapNotice(WidgetTester t, String route) async {
      gateway.tap(route);
      await t.runAsync(pumpEventQueue);
      await t.pumpAndSettle();
    }

    void expectWelcome() {
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(
        find.text('Ay sonunda ne kalacağını şimdiden gör'),
        findsOneWidget,
      );
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byKey(const Key('bottomBar')), findsNothing);
      expect(find.byKey(const Key('sidebar')), findsNothing);
    }

    setUp(() => db = testDb(firstLaunch: true));
    tearDown(() => db.close());

    testWidgets('starts on the first page, and its end is for good', (t) async {
      await launch(t);
      expectWelcome();
      await start(t);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      await launch(t);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('closing it midway starts it again', (t) async {
      await launch(t);
      await t.pumpWidget(const SizedBox());
      await launch(t);
      expectWelcome();
    });

    for (final address in ['/ayarlar', '/hosgeldin', '/yok']) {
      testWidgets('the web address $address ends at Özet', (t) async {
        await launch(t, at: address, phone: false);
        expectWelcome();
        await start(t);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(t.widget<Text>(find.byKey(const Key('pageTitle'))).data, 'Özet');
      });
    }

    testWidgets('an address opened midway comes back to it', (t) async {
      await launch(t, phone: false);
      await t.binding.handlePushRoute('/butce');
      await t.pumpAndSettle();
      expectWelcome();
    });

    testWidgets('its address leads to Özet once it is over', (t) async {
      await t.runAsync(() => end(db));
      await launch(t, at: '/hosgeldin', phone: false);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a router from outside is led the same way', (t) async {
      final router = buildRouter(initialLocation: '/butce');
      addTearDown(router.dispose);
      await t.runAsync(db.readSettings);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ...ledgerOverrides(prefs: const AppPrefs(onboarding: true)),
          ],
          child: MelfiApp(router: router),
        ),
      );
      await t.pumpAndSettle();
      expectWelcome();
    });

    group('what waits:', () {
      testWidgets('the notification that started the app', (t) async {
        final container = await launch(
          t,
          notices: FakeNotices(launch: 'card:max'),
        );
        expectWelcome();
        await start(t);
        expect(find.byType(WalletScreen), findsOneWidget);
        expect(container.read(walletViewProvider).selectedCardId, 'max');
      });

      testWidgets('a tapped notification, the last one', (t) async {
        await launch(t, notices: FakeNotices(launch: 'card:max'));
        await tapNotice(t, 'add');
        await tapNotice(t, 'budget');
        expectWelcome();
        expect(find.byType(Keypad), findsNothing);
        await start(t);
        expect(find.byType(BudgetScreen), findsOneWidget);
        // It was followed once.
        await tapNotice(t, 'home');
        expect(find.byType(HomeScreen), findsOneWidget);
      });

      testWidgets('the evening reminder', (t) async {
        await launch(t);
        await tapNotice(t, 'add');
        expectWelcome();
        await start(t);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(Keypad), findsOneWidget);
      });

      testWidgets('opening on add', (t) async {
        await launch(t, settings: {'open_add_on_launch': '1'});
        expectWelcome();
        expect(find.byType(Keypad), findsNothing);
        await start(t);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(Keypad), findsOneWidget);
      });

      testWidgets('the question for the permission', (t) async {
        await launch(t, notices: FakeNotices(granted: false));
        expect(gateway.calls, isNot(contains('request')));
        await start(t, notices: 'Bildirimlere izin ver');
        expect(gateway.calls, contains('request'));
      });
    });

    testWidgets('the shortcuts do nothing until it ends', (t) async {
      await launch(t, phone: false);
      Future<bool> press(LogicalKeyboardKey key, [String? character]) async {
        final handled = await t.sendKeyEvent(key, character: character);
        await t.pumpAndSettle();
        return handled;
      }

      Future<bool> palette() async {
        await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        final handled = await press(LogicalKeyboardKey.keyK);
        await t.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        return handled;
      }

      expect(await press(LogicalKeyboardKey.digit3, '3'), isFalse);
      expect(await press(LogicalKeyboardKey.keyN, 'n'), isFalse);
      expect(await palette(), isFalse);
      expectWelcome();
      expect(find.byKey(const Key('quickAdd')), findsNothing);
      await start(t);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(await press(LogicalKeyboardKey.digit3, '3'), isTrue);
      expect(find.byType(WalletScreen), findsOneWidget);
    });

    for (final (size, scale) in [
      (const Size(320, 568), 2.0),
      (const Size(844, 390), 1.0),
    ]) {
      testWidgets('it fits $size at text scale $scale', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await launch(t);
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await start(t);
        expect(find.byType(HomeScreen), findsOneWidget);
      });
    }
  });
}
