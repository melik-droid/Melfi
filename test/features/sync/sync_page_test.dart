import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/account.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/sync_service.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/sync/sync_auth.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/settings/setting_row.dart';
import 'package:melfi/features/settings/settings_page.dart';
import 'package:melfi/features/sync/overwritten_page.dart';
import 'package:melfi/features/sync/sync_page.dart';
import 'package:melfi/features/sync/sync_text.dart';
import 'package:melfi/l10n/l10n.dart';

import '../../support/account.dart';
import '../../support/db.dart';
import '../../support/fake_sync_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/l10n.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';

const _ayse = 'ayse@example.com';
const _row = 'Telefon ve web’i eşitle';
const _on = (state: AccountState.on, email: _ayse);
const _off = (state: AccountState.off, email: null);
const _ended = (state: AccountState.ended, email: null);

final _now = DateTime(2026, 12, 22, 10);
final _morning = DateTime(2026, 12, 22, 9, 14);

/// Says what the test wants, whatever the database holds.
class _Account extends AccountNotifier {
  _Account(this.first);

  final AccountStatus first;

  @override
  AccountStatus build() => first;

  void become(AccountStatus status) => state = status;

  @override
  Future<void> deleteAccount() async => become(_off);
}

class _Service extends SyncService {
  _Service(this.first);

  final SyncStatus first;
  int runs = 0;
  Completer<void>? run;

  @override
  SyncStatus build() => first;

  @override
  Future<void> syncNow() {
    runs++;
    return run?.future ?? Future.value();
  }

  void become(SyncStatus status) => state = status;
}

OverwrittenRow _lost(int i) => (
  version: OverwrittenVersion(
    id: '$i',
    kind: 'accounts',
    recordId: '$i',
    data: const {},
    winner: const {},
    lostAt: _now,
  ),
  record: const {},
);

void main() {
  late AppDatabase db;
  late _Account account;
  late _Service service;
  late DateTime now;

  setUp(() {
    now = _now;
    db = testDb(clock: () => now);
  });
  tearDown(() => db.close());

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(pumpEventQueue);
      await t.pumpAndSettle();
    }
  }

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is MButton && w.label == label);

  /// The settings, whose account and sync stand as given.
  Future<void> settings(
    WidgetTester t, {
    AccountStatus status = _on,
    SyncStatus sync = const SyncStatus(phase: SyncPhase.upToDate),
    FutureOr<List<OverwrittenRow>> Function()? overwritten,
    bool phone = true,
    Size size = const Size(390, 1200),
    double textScale = 1,
  }) async {
    account = _Account(status);
    service = _Service(sync);
    await t.runAsync(db.readSettings);
    await pumpSheet(
      t,
      settingsPage(),
      overrides: [
        databaseProvider.overrideWithValue(db),
        ...ledgerOverrides(clock: () => now),
        phoneProvider.overrideWithValue(phone),
        // The e-mail page asks them.
        ...syncOverrides(FakeSyncAuth(), FakeSyncServer()),
        accountProvider.overrideWith(() => account),
        syncServiceProvider.overrideWith(() => service),
        overwrittenProvider.overrideWith(
          (ref) async => await overwritten?.call() ?? const [],
        ),
      ],
      size: size,
      textScale: textScale,
    );
  }

  Future<void> open(
    WidgetTester t, {
    AccountStatus status = _on,
    SyncStatus sync = const SyncStatus(phase: SyncPhase.upToDate),
    FutureOr<List<OverwrittenRow>> Function()? overwritten,
    bool phone = true,
    Size size = const Size(390, 1200),
    double textScale = 1,
  }) async {
    await settings(
      t,
      status: status,
      sync: sync,
      overwritten: overwritten,
      phone: phone,
      size: size,
      textScale: textScale,
    );
    await tapOn(t, find.text(_row));
  }

  /// The whole app at its settings, with a real account behind it.
  Future<(FakeSyncAuth, FakeSyncServer)> launch(
    WidgetTester t, {
    int records = 1,
    AppLanguage language = AppLanguage.tr,
    Size size = const Size(390, 1200),
    bool phone = true,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final user = AuthUser(id: FakeSyncAuth.idOf(_ayse), email: _ayse);
    final auth = FakeSyncAuth(kept: user);
    final server = FakeSyncServer(clock: () => now);
    await t.runAsync(() async {
      await db.readSettings();
      // A run that brings changes reads the preferences again.
      await db.setSetting('language', language.name);
      await accountOf(server, _ayse, records: records);
      await SyncStore(db).link(user.id);
    });
    final router = buildRouter(initialLocation: '/ayarlar');
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(
            clock: () => now,
            prefs: AppPrefs(language: language),
          ),
          phoneProvider.overrideWithValue(phone),
          ...syncOverrides(auth, server),
        ],
        child: MelfiApp(router: router),
      ),
    );
    await settle(t);
    return (auth, server);
  }

  Future<Set<String>> accounts(WidgetTester t) async => {
    for (final row in (await t.runAsync(() => db.select(db.accounts).get()))!)
      if (row.kind != 'cash') row.name,
  };

  Future<void> tap(WidgetTester t, String label) async {
    await t.ensureVisible(find.text(label).last);
    await t.pumpAndSettle();
    await t.tap(find.text(label).last);
    await settle(t);
  }

  group('the words', () {
    ({String title, String detail, StatusTone tone}) say(
      AccountStatus account,
      SyncStatus sync, {
      AppLocalizations? l10n,
      bool phone = true,
    }) => syncStatusText(
      l10n ?? l10nTr,
      account.state,
      sync,
      now: _now,
      phone: phone,
    );

    test('for every state', () {
      final table = [
        (
          _on,
          SyncStatus(phase: SyncPhase.upToDate, lastSync: _morning),
          'Güncel',
          'Güncel',
          'Son eşitleme bugün 09.14',
          StatusTone.good,
        ),
        (
          _on,
          const SyncStatus(phase: SyncPhase.waiting, waiting: 3),
          'Bekliyor',
          'Gönderiliyor',
          '3 değişiklik gönderiliyor.',
          StatusTone.resting,
        ),
        (
          _on,
          const SyncStatus(phase: SyncPhase.offline, waiting: 3),
          'İnternet yok',
          'İnternet yok',
          '3 değişiklik bekliyor. Bağlanınca kendiliğinden gider.',
          StatusTone.resting,
        ),
        (
          _on,
          const SyncStatus(phase: SyncPhase.offline),
          'İnternet yok',
          'İnternet yok',
          'Bağlanınca kendiliğinden eşitlenir.',
          StatusTone.resting,
        ),
        for (final (account, phase) in [
          (_ended, SyncPhase.upToDate),
          (_ended, SyncPhase.signedOut),
          (_on, SyncPhase.signedOut),
        ])
          (
            account,
            SyncStatus(phase: phase, waiting: 2),
            'Dikkat',
            'Tekrar giriş yap',
            'Oturumun kapandı. Kayıtların burada duruyor.',
            StatusTone.attention,
          ),
        (
          _on,
          const SyncStatus(phase: SyncPhase.updateRequired),
          'Dikkat',
          'Güncelleme gerekli',
          'Hesabında daha yeni bir sürümün kayıtları var. '
              'Eşitlemek için Melfi’yi güncelle.',
          StatusTone.attention,
        ),
        (
          _on,
          const SyncStatus(phase: SyncPhase.full, waiting: 1),
          'Dikkat',
          'Yer kalmadı',
          'Hesabın dolu. Yeni kayıtların bu telefonda kalıyor.',
          StatusTone.attention,
        ),
        (
          _on,
          const SyncStatus(phase: SyncPhase.failed, waiting: 1),
          'Dikkat',
          'Eşitlenemedi',
          'Birazdan yeniden denenecek.',
          StatusTone.resting,
        ),
      ];
      for (final (account, sync, row, title, detail, tone) in table) {
        final reason = '${account.state} ${sync.phase} ${sync.waiting}';
        expect(syncRowValue(l10nTr, account.state, sync), row, reason: reason);
        expect(say(account, sync), (
          title: title,
          detail: detail,
          tone: tone,
        ), reason: reason);
      }
      // What waits while signed out is nobody's business yet.
      expect(
        syncRowValue(
          l10nTr,
          AccountState.off,
          const SyncStatus(phase: SyncPhase.waiting, waiting: 4),
        ),
        'Kapalı',
      );
    });

    test('for the time of the last sync', () {
      String at(DateTime? last, [AppLocalizations? l10n]) => say(
        _on,
        SyncStatus(phase: SyncPhase.upToDate, lastSync: last),
        l10n: l10n,
      ).detail;
      expect(at(_now.subtract(const Duration(seconds: 59))), endsWith('önce'));
      expect(
        at(_now.subtract(const Duration(seconds: 60))),
        'Son eşitleme bugün 09.59',
      );
      expect(at(DateTime(2026, 12, 21, 23, 5)), 'Son eşitleme 21 Aralık 23.05');
      expect(
        at(DateTime(2025, 12, 21, 9, 14)),
        'Son eşitleme 21 Aralık 2025 09.14',
      );
      expect(at(_morning, l10nEn), 'Last synced today at 09:14');
      expect(
        at(DateTime(2026, 12, 21, 9, 14), l10nEn),
        'Last synced December 21 at 09:14',
      );
      // Before the first one there is no time to tell.
      expect(at(null), 'Kayıtların eşitleniyor.');
    });

    test('English counts one change and several', () {
      String of(SyncPhase phase, int waiting) => say(
        _on,
        SyncStatus(phase: phase, waiting: waiting),
        l10n: l10nEn,
      ).detail;
      expect(of(SyncPhase.waiting, 1), 'Sending 1 change.');
      expect(of(SyncPhase.waiting, 3), 'Sending 3 changes.');
      expect(of(SyncPhase.offline, 1), startsWith('1 change is waiting.'));
      expect(of(SyncPhase.offline, 3), startsWith('3 changes are waiting.'));
      expect(of(SyncPhase.offline, 0), isNot(contains('0')));
    });

    test('a browser is not called a phone', () {
      for (final phase in SyncPhase.values) {
        for (final state in AccountState.values) {
          for (final l10n in [l10nTr, l10nEn]) {
            final detail = say(
              (state: state, email: null),
              SyncStatus(phase: phase, waiting: 1),
              l10n: l10n,
              phone: false,
            ).detail;
            expect(detail, isNot(contains('telefon')));
            expect(detail, isNot(contains('phone')));
          }
        }
      }
      expect(
        say(_on, const SyncStatus(phase: SyncPhase.full), phone: false).detail,
        'Hesabın dolu. Yeni kayıtların bu tarayıcıda kalıyor.',
      );
    });
  });

  group('the row', () {
    testWidgets('is not there without sync', (t) async {
      await t.runAsync(db.readSettings);
      await pumpSheet(
        t,
        settingsPage(),
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(),
        ],
        size: const Size(390, 1200),
      );
      expect(find.byKey(const Key('settingsGroup-sync')), findsNothing);
      expect(find.text(_row), findsNothing);
      expect(find.byKey(const Key('settingsGroup-app')), findsOneWidget);
    });

    testWidgets('comes first and says how it stands', (t) async {
      await settings(t, status: _off);
      Finder value(String text) => find.descendant(
        of: find.byKey(const Key('settingsGroup-sync')),
        matching: find.text(text),
      );
      expect(value('Eşitleme'), findsOneWidget);
      expect(value('Kapalı'), findsOneWidget);
      expect(
        t.getTopLeft(find.byKey(const Key('settingsGroup-sync'))).dy,
        lessThan(t.getTopLeft(find.byKey(const Key('settingsGroup-app'))).dy),
      );
      account.become(_on);
      await t.pumpAndSettle();
      expect(value('Güncel'), findsOneWidget);
      service.become(const SyncStatus(phase: SyncPhase.offline));
      await t.pumpAndSettle();
      expect(value('İnternet yok'), findsOneWidget);
      account.become(_ended);
      await t.pumpAndSettle();
      expect(value('Dikkat'), findsOneWidget);
    });

    testWidgets('opens the e-mail page when off', (t) async {
      await open(t, status: _off);
      expect(find.byKey(const Key('sheetBack')), findsOneWidget);
      expect(find.byKey(const Key('syncStatus')), findsNothing);
    });

    for (final status in [_on, _ended]) {
      testWidgets('opens the sync page when ${status.state.name}', (t) async {
        await open(t, status: status);
        expect(find.byKey(const Key('syncStatus')), findsOneWidget);
      });
    }
  });

  group('the page', () {
    testWidgets('has the account, the actions and the note', (t) async {
      await open(t, overwritten: () => [_lost(1), _lost(2)]);
      final order = [
        'Güncel',
        'Hesap',
        _ayse,
        'Üzerine yazılanlar',
        'Şimdi eşitle',
        'Çıkış yap',
        'Hesabı sil',
        'Çıkış yapınca kayıtların bu telefonda kalır, eşitleme durur. '
            'Tema, dil ve bildirimler her cihazda ayrıdır.',
      ];
      var above = 0.0;
      for (final text in order) {
        final top = t.getTopLeft(find.text(text).last).dy;
        expect(top, greaterThan(above), reason: text);
        above = top;
      }
      expect(
        t
            .widget<SettingRow>(
              find.widgetWithText(SettingRow, 'Üzerine yazılanlar'),
            )
            .value,
        '2',
      );
      expect(button('Giriş yap'), findsNothing);
      await tapOn(t, find.text('Üzerine yazılanlar'));
      expect(find.text('Çıkış yap'), findsNothing);
      expect(find.text('Üzerine yazılanlar'), findsOneWidget);
    });

    testWidgets('says browser on the web', (t) async {
      await open(t, phone: false);
      expect(find.textContaining('bu tarayıcıda kalır'), findsOneWidget);
      expect(find.textContaining('telefonda'), findsNothing);
    });

    for (final (name, ask) in <(String, List<OverwrittenRow> Function())>[
      ('none', () => const []),
      ('an unknown number of', () => throw const SyncServerFailure()),
    ]) {
      testWidgets('is quiet about $name overwritten versions', (t) async {
        await open(t, overwritten: ask);
        expect(find.text('Üzerine yazılanlar'), findsNothing);
        expect(find.text(_ayse), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('offline it cannot be told to sync', (t) async {
      await open(
        t,
        sync: SyncStatus(
          phase: SyncPhase.offline,
          waiting: 3,
          lastSync: _morning,
        ),
      );
      expect(find.text('Şimdi eşitle'), findsNothing);
      expect(find.text('Çıkış yap'), findsOneWidget);
      expect(find.text('Hesabı sil'), findsOneWidget);
      final last = find.text('Son eşitleme bugün 09.14');
      expect(last, findsOneWidget);
      // It starts where the note below it does.
      expect(
        t.getTopLeft(last).dx,
        t.getTopLeft(find.textContaining('Çıkış yapınca')).dx,
      );
    });

    for (final (status, phase) in [
      (_ended, SyncPhase.upToDate),
      (_on, SyncPhase.signedOut),
    ]) {
      testWidgets('leads back in when ${status.state.name} and '
          '${phase.name}', (t) async {
        await open(
          t,
          status: status,
          sync: SyncStatus(phase: phase),
        );
        expect(find.text('Tekrar giriş yap'), findsOneWidget);
        expect(
          t.getTopLeft(button('Giriş yap')).dy,
          lessThan(t.getTopLeft(find.text('Çıkış yap')).dy),
        );
        expect(find.text('Şimdi eşitle'), findsNothing);
        await tapOn(t, button('Giriş yap'));
        expect(button('Giriş yap'), findsNothing);
        expect(find.text('Eşitleme'), findsOneWidget);
      });
    }

    testWidgets('follows what happens while it is open', (t) async {
      await open(t);
      expect(find.text('Güncel'), findsOneWidget);
      service.become(const SyncStatus(phase: SyncPhase.waiting, waiting: 1));
      await t.pumpAndSettle();
      expect(find.text('1 değişiklik gönderiliyor.'), findsOneWidget);
      account.become(_ended);
      await t.pumpAndSettle();
      expect(find.text('Tekrar giriş yap'), findsOneWidget);
      expect(find.text(_ayse), findsNothing);
      account.become(_off);
      await t.pumpAndSettle();
      expect(find.text('Kapalı'), findsOneWidget);
      expect(button('Giriş yap'), findsOneWidget);
      expect(find.text('Çıkış yap'), findsNothing);
      expect(find.text('Hesabı sil'), findsNothing);
      account.become(_on);
      await t.pumpAndSettle();
      expect(find.text(_ayse), findsOneWidget);
    });

    testWidgets('"az önce" turns into the time after a minute', (t) async {
      now = DateTime(2026, 12, 22, 9, 14, 20);
      await open(
        t,
        sync: SyncStatus(phase: SyncPhase.upToDate, lastSync: _morning),
      );
      expect(find.text('Son eşitleme az önce'), findsOneWidget);
      now = DateTime(2026, 12, 22, 9, 15);
      await t.pump(const Duration(seconds: 40));
      expect(find.text('Son eşitleme bugün 09.14'), findsOneWidget);
    });

    testWidgets('syncs once per tap and shows that it does', (t) async {
      await open(t);
      service.run = Completer();
      await t.tap(find.text('Şimdi eşitle'));
      await t.pump();
      expect(service.runs, 1);
      expect(find.text('Eşitleniyor'), findsOneWidget);
      await t.tap(find.text('Eşitleniyor'));
      await t.pump();
      expect(service.runs, 1);
      service.run!.complete();
      await t.pumpAndSettle();
      expect(find.text('Şimdi eşitle'), findsOneWidget);
    });

    testWidgets('deleting returns to the settings in the same sheet', (
      t,
    ) async {
      await open(t);
      await tapOn(t, find.text('Hesabı sil'));
      await tapOn(t, button('Hesabı ve sunucudaki kayıtları sil'));
      expect(find.byKey(const Key('sheetBack')), findsNothing);
      expect(find.text('Kapalı'), findsOneWidget);
      expect(find.text('Verilerim'), findsOneWidget);
      expect(find.text('Hesap silindi'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('the status is read out as it changes', (t) async {
      final handle = t.ensureSemantics();
      await open(t);
      expect(
        t.getSemantics(find.byKey(const Key('syncStatus'))),
        matchesSemantics(
          label: 'Güncel\nKayıtların eşitleniyor.',
          isLiveRegion: true,
        ),
      );
      handle.dispose();
    });
  });

  group('no overflow at 320 with scale 2', () {
    setUpAll(() async {
      final geist = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold']) {
        geist.addFont(rootBundle.load('assets/fonts/Geist-$weight.ttf'));
      }
      await geist.load();
    });
    const long =
        'cok.uzun.bir.adres.ayse.fatma.yilmazoglu@posta.kurumsal-ornek.com.tr';

    testWidgets('in any state', (t) async {
      await settings(t, size: const Size(320, 640), textScale: 2);
      expect(t.takeException(), isNull);
      await tapOn(t, find.text(_row));
      for (final state in AccountState.values) {
        for (final phase in SyncPhase.values) {
          account.become((
            state: state,
            email: state == AccountState.on ? long : null,
          ));
          service.become(
            SyncStatus(phase: phase, waiting: 12, lastSync: _morning),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$state $phase');
        }
      }
      account.become((state: AccountState.on, email: long));
      await t.pumpAndSettle();
      // All of the address is there to read.
      final text = t.widget<Text>(find.text(long));
      expect(text.maxLines, isNull);
      expect(t.getRect(find.text(long)).right, lessThan(320 - 20 - 13));
    });

    testWidgets('on the delete page, whose button says it all', (t) async {
      await open(t, size: const Size(320, 640), textScale: 2);
      await tapOn(t, find.text('Hesabı sil'));
      expect(t.takeException(), isNull);
      final label = find.text('Hesabı ve sunucudaki kayıtları sil');
      expect(t.widget<Text>(label).maxLines, isNot(1));
    });
  });

  group('with an account', () {
    testWidgets('signing out asks nothing and leaves the records', (t) async {
      final (auth, server) = await launch(t, records: 2);
      expect(await accounts(t), {'Banka 1', 'Banka 2'});
      await tap(t, _row);
      expect(find.text(_ayse), findsOneWidget);
      server.offline = true;
      await t.runAsync(
        () => AccountsRepo(db).add(name: 'Kasa', balanceKurus: 500),
      );
      await tap(t, 'Çıkış yap');
      expect(auth.user, isNull);
      expect(find.text('Kapalı'), findsWidgets);
      expect(button('Giriş yap'), findsOneWidget);
      expect(await accounts(t), {'Banka 1', 'Banka 2', 'Kasa'});
      // It goes on being noted for when the user is back.
      final waiting = await t.runAsync(SyncStore(db).waiting);
      expect(waiting, isNotEmpty);
      await closeApp(t);
    });

    testWidgets('deleting it leaves the records and returns to the settings', (
      t,
    ) async {
      final (auth, server) = await launch(t);
      await tap(t, _row);
      await tap(t, 'Hesabı sil');
      expect(
        find.text(
          'Hesabın ve sunucudaki bütün kayıtların silinir. '
          'Bu geri alınamaz.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Bu telefondaki kayıtlar kalır. Giriş yaptığın diğer cihazlarda da '
          'kayıtlar durur, ama artık eşitlenmez.',
        ),
        findsOneWidget,
      );
      await tap(t, 'Hesabı ve sunucudaki kayıtları sil');
      expect(find.byKey(const Key('sheet')), findsNothing);
      expect(find.text('Hesap silindi'), findsOneWidget);
      expect(find.text('Kapalı'), findsOneWidget);
      expect(auth.user, isNull);
      expect(await t.runAsync(SyncStore(db).account), isNull);
      expect(await accounts(t), {'Banka 1'});
      await expectLater(
        server.as(FakeSyncAuth.idOf(_ayse)).pull(schema: 99, after: 0),
        throwsA(isA<SyncSignedOut>()),
      );
      await closeApp(t);
    });

    testWidgets('offline nothing is deleted', (t) async {
      final (auth, server) = await launch(t);
      await tap(t, _row);
      await tap(t, 'Hesabı sil');
      server.offline = true;
      await tap(t, 'Hesabı ve sunucudaki kayıtları sil');
      final said = find.text('İnternet gerekiyor.');
      expect(said, findsOneWidget);
      expect(
        t.getTopLeft(said).dy,
        greaterThan(
          t.getBottomLeft(button('Hesabı ve sunucudaki kayıtları sil')).dy,
        ),
      );
      expect(auth.user, isNotNull);
      expect(await t.runAsync(SyncStore(db).account), auth.user!.id);
      // It can be tried again once there is a connection.
      server.offline = false;
      await tap(t, 'Hesabı ve sunucudaki kayıtları sil');
      expect(find.text('Hesap silindi'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('"Vazgeç" goes back and deletes nothing', (t) async {
      final (auth, _) = await launch(t);
      await tap(t, _row);
      await tap(t, 'Hesabı sil');
      await tap(t, 'Vazgeç');
      expect(find.byKey(const Key('syncStatus')), findsOneWidget);
      expect(auth.user, isNotNull);
      await closeApp(t);
    });

    group('a deletion under way', () {
      late Completer<void> answer;
      late int asked;

      Future<(FakeSyncAuth, FakeSyncServer)> start(WidgetTester t) async {
        final (auth, server) = await launch(t);
        await tap(t, _row);
        await tap(t, 'Hesabı sil');
        answer = Completer();
        asked = 0;
        server.before = (call) async {
          if (call != 'deleteAccount') return;
          asked++;
          await answer.future;
        };
        final delete = find.text('Hesabı ve sunucudaki kayıtları sil');
        await t.tap(delete);
        await t.tap(delete);
        await settle(t);
        return (auth, server);
      }

      testWidgets('is not started twice', (t) async {
        await start(t);
        expect(asked, 1);
        expect(button('Hesabı ve sunucudaki kayıtları sil'), findsNothing);
        expect(t.widget<MButton>(button('Siliniyor')).onPressed, isNull);
        expect(t.widget<MButton>(button('Vazgeç')).onPressed, isNull);
        // Leaving the page and coming back finds it still running.
        await t.tap(find.byKey(const Key('sheetBack')));
        await settle(t);
        await tap(t, 'Hesabı sil');
        expect(t.widget<MButton>(button('Siliniyor')).onPressed, isNull);
        answer.complete();
        await settle(t);
        expect(asked, 1);
        expect(find.byKey(const Key('sheet')), findsNothing);
        expect(find.text('Hesap silindi'), findsOneWidget);
        await closeApp(t);
      });

      testWidgets('goes on after the sheet is closed', (t) async {
        final (auth, _) = await start(t);
        await t.tapAt(const Offset(195, 10));
        await settle(t);
        expect(find.byKey(const Key('sheet')), findsNothing);
        answer.complete();
        await settle(t);
        expect(find.text('Hesap silindi'), findsOneWidget);
        expect(auth.user, isNull);
        expect(await t.runAsync(SyncStore(db).account), isNull);
        await closeApp(t);
      });

      testWidgets('that fails unseen says so', (t) async {
        final (auth, server) = await start(t);
        await t.tapAt(const Offset(195, 10));
        await settle(t);
        server.offline = true;
        answer.complete();
        await settle(t);
        expect(find.text('Hesap silinemedi. İnternet gerekiyor.'), findsOne);
        expect(auth.user, isNotNull);
        await closeApp(t);
      });

      for (final (where, words) in [
        ('here', 'Silinemedi. Biraz sonra yeniden dene.'),
        ('unseen', 'Hesap silinemedi. Biraz sonra yeniden dene.'),
      ]) {
        testWidgets('that the server refuses says so once, $where', (t) async {
          await start(t);
          if (where == 'unseen') await t.tapAt(const Offset(195, 10));
          await settle(t);
          answer.completeError(const SyncServerFailure());
          await settle(t);
          expect(find.text(words), findsOneWidget);
          await closeApp(t);
        });
      }

      testWidgets('is told of once, by the page opened last', (t) async {
        final (_, server) = await start(t);
        await t.tap(find.byKey(const Key('sheetBack')));
        await settle(t);
        await tap(t, 'Hesabı sil');
        server.offline = true;
        answer.complete();
        await settle(t);
        expect(find.text('İnternet gerekiyor.'), findsOneWidget);
        expect(find.textContaining('Hesap silinemedi'), findsNothing);
        await closeApp(t);
      });

      testWidgets('that ends as the user goes back takes no page along', (
        t,
      ) async {
        await start(t);
        await t.tap(find.byKey(const Key('sheetBack')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 60));
        answer.complete();
        await settle(t);
        expect(find.byKey(const Key('syncStatus')), findsOneWidget);
        expect(find.text('Hesap silindi'), findsOneWidget);
        await closeApp(t);
      });

      testWidgets('leaves the page the user went back to', (t) async {
        await start(t);
        await t.tap(find.byKey(const Key('sheetBack')));
        await settle(t);
        answer.complete();
        await settle(t);
        // The sync page, in its new state.
        expect(find.byKey(const Key('syncStatus')), findsOneWidget);
        expect(button('Giriş yap'), findsOneWidget);
        await closeApp(t);
      });
    });

    testWidgets('a session that ends on the delete page', (t) async {
      final (auth, _) = await launch(t);
      await tap(t, _row);
      await tap(t, 'Hesabı sil');
      auth.become(null);
      await settle(t);
      expect(
        find.text('Oturumun kapandı. Hesabı silmek için tekrar giriş yap.'),
        findsOneWidget,
      );
      expect(
        t
            .widget<MButton>(button('Hesabı ve sunucudaki kayıtları sil'))
            .onPressed,
        isNull,
      );
      await closeApp(t);
    });

    testWidgets('in English there is no Turkish letter', (t) async {
      final turkish = RegExp('[çğıöşüÇĞİÖŞÜ]');
      void expectEnglish(String where) {
        for (final w in t.widgetList<Text>(find.byType(Text))) {
          expect(w.data ?? '', isNot(matches(turkish)), reason: where);
        }
      }

      final (auth, server) = await launch(t, language: AppLanguage.en);
      expectEnglish('settings');
      await tap(t, 'Sync phone and web');
      expect(find.text('Sync now'), findsOneWidget);
      expectEnglish('sync');
      await tap(t, 'Delete account');
      expectEnglish('delete');
      server.offline = true;
      await tap(t, 'Delete account and synced records');
      expect(find.text('You need to be online.'), findsOneWidget);
      expectEnglish('delete offline');
      auth.become(null);
      await settle(t);
      expectEnglish('delete signed out');
      await closeApp(t);
    });
  });

  group('the overwritten versions', () {
    late List<String> calls;

    Future<FakeSyncServer> opened(WidgetTester t) async {
      final (_, server) = await launch(t);
      calls = [];
      server.before = (call) async => calls.add(call);
      await tap(t, _row);
      return server;
    }

    int asked() => calls.where((c) => c == 'overwritten').length;

    testWidgets('are asked for again only after something came', (t) async {
      final server = await opened(t);
      expect(asked(), 1);
      // A run that brings nothing, and the page drawn anew.
      await tap(t, 'Şimdi eşitle');
      expect(calls, contains('pull'));
      expect(asked(), 1);
      await t.runAsync(() => accountOf(server, _ayse, records: 3));
      await tap(t, 'Şimdi eşitle');
      expect(await accounts(t), hasLength(3));
      expect(asked(), 2);
      await closeApp(t);
    });

    testWidgets('are asked for again once the connection is back', (t) async {
      final (_, server) = await launch(t);
      calls = [];
      server.before = (call) async => calls.add(call);
      server.offline = true;
      await tap(t, _row);
      await tap(t, 'Şimdi eşitle');
      expect(find.text('İnternet yok'), findsWidgets);
      final before = asked();
      server.offline = false;
      // The pause after the first failure.
      await t.pump(const Duration(seconds: 5));
      await settle(t);
      expect(find.text('Güncel'), findsWidgets);
      expect(asked(), before + 1);
      await closeApp(t);
    });
  });

  testWidgets('the page is a dialog on the wide web', (t) async {
    await launch(t, size: const Size(1280, 900), phone: false);
    await tap(t, _row);
    expect(find.byKey(const Key('syncStatus')), findsOneWidget);
    expect(find.byKey(const Key('sheetBack')), findsNothing);
    await tap(t, 'Hesabı sil');
    await tap(t, 'Hesabı ve sunucudaki kayıtları sil');
    expect(find.byKey(const Key('sheet')), findsNothing);
    expect(find.text('Hesap silindi'), findsOneWidget);
    await closeApp(t);
  });

  test('syncPage names itself', () {
    expect(syncPage().titleFor(l10nTr), 'Eşitleme');
    expect(syncPage().titleFor(l10nEn), 'Sync');
  });
}
