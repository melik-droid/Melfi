import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/sync_config.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/onboarding/onboarding_screen.dart';

import 'account.dart';
import 'db.dart';
import 'fake_sync_auth.dart';
import 'fake_sync_server.dart';
import 'ledger.dart';
import 'notices.dart';

/// The app at its first launch, with an account to sign in to.
class FirstLaunch {
  FirstLaunch() {
    db = testDb(clock: () => now, firstLaunch: true);
    server = FakeSyncServer(clock: () => now);
  }

  DateTime now = DateTime(2026, 12, 22, 10);
  final auth = FakeSyncAuth();
  late final AppDatabase db;
  late final FakeSyncServer server;

  /// The sizes on these pages depend on the real letters.
  static Future<void> loadFont() async {
    final geist = FontLoader('Geist');
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      geist.addFont(rootBundle.load('assets/fonts/Geist-$weight.ttf'));
    }
    await geist.load();
  }

  Future<void> start(
    WidgetTester t, {
    Size size = const Size(390, 844),
    bool phone = true,
    bool sync = true,
    double textScale = 1,
    Map<String, String> settings = const {'language': 'tr'},
    List<Override> overrides = const [],
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final prefs = await t.runAsync(() async {
      for (final MapEntry(:key, :value) in settings.entries) {
        await db.setSetting(key, value);
      }
      return loadPrefs(db.readSettings);
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(
            clock: () => now,
            prefs: prefs!,
            notices: FakeNotices(supported: phone),
          ),
          phoneProvider.overrideWithValue(phone),
          if (sync)
            ...syncOverrides(auth, server)
          else
            syncOfferedProvider.overrideWithValue(false),
          ...overrides,
        ],
        child: const MelfiApp(),
      ),
    );
    await settle(t);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(pumpEventQueue);
      await t.pumpAndSettle();
    }
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await settle(t);
  }

  /// The phone's own back, a swipe on newer Androids.
  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await settle(t);
  }

  /// Opens or closes the keyboard, as high as in the drawing.
  Future<void> keyboard(WidgetTester t, {double height = 300}) async {
    t.view.viewInsets = FakeViewPadding(bottom: height);
    await settle(t);
  }

  /// Time goes by.
  Future<void> pass(WidgetTester t, Duration time) async {
    now = now.add(time);
    await t.pump(time);
    await settle(t);
  }

  void expectInside(WidgetTester t) {
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  }

  /// Another start of the app would open on the steps again.
  Future<bool> pending(WidgetTester t) async => (await t.runAsync(
    () async => (await db.readSettings()).containsKey(onboardingKey),
  ))!;

  Future<String?> linked(WidgetTester t) =>
      t.runAsync<String?>(() => SyncStore(db).account());

  Future<void> own(WidgetTester t, String name) =>
      t.runAsync(() => AccountsRepo(db).add(name: name, balanceKurus: 5));

  /// The bank accounts on this device.
  Future<Set<String>> accounts(WidgetTester t) async => {
    for (final row in (await t.runAsync(() => db.select(db.accounts).get()))!)
      if (row.kind != 'cash' && row.deletedAt == null) row.name,
  };
}
