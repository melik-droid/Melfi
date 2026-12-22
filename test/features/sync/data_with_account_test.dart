import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/platform/file_gateway.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/auto_backups_repo.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/sync/account_switch.dart';
import 'package:melfi/data/sync/sync_auth.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/settings/data_page.dart';

import '../../support/account.dart';
import '../../support/db.dart';
import '../../support/devices.dart';
import '../../support/fake_sync_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/files.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';

const _ayse = 'ayse@example.com';
const _everywhere = 'Giriş yaptığın diğer cihazlarda da değişir.';
const _leaves = 'Bu telefon hesabından ayrılır. Hesabındaki kayıtlar durur.';
const _kept = 'Önceki hali Otomatik yedekler’de duruyor.';
const _offline = 'İnternet gerekiyor';

final _now = DateTime(2026, 12, 22, 10, 14);
final _ayseId = FakeSyncAuth.idOf(_ayse);

void main() {
  late AppDatabase db;
  late FakeSyncAuth auth;
  late FakeSyncServer server;
  late FakeFiles files;

  setUpAll(() async {
    final geist = FontLoader('Geist');
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      geist.addFont(rootBundle.load('assets/fonts/Geist-$weight.ttf'));
    }
    await geist.load();
  });

  setUp(() {
    db = testDb(clock: () => _now);
    server = FakeSyncServer(clock: () => _now);
    files = FakeFiles();
  });
  tearDown(() => db.close());

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(pumpEventQueue);
      await t.pumpAndSettle();
    }
  }

  Future<void> tap(WidgetTester t, String label) async {
    await t.ensureVisible(find.text(label).last);
    await t.pumpAndSettle();
    await t.tap(find.text(label).last);
    await settle(t);
  }

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is MButton && w.label == label);

  Future<T> real<T>(WidgetTester t, Future<T> Function() run) async =>
      (await t.runAsync(run)) as T;

  Future<Set<String>> accountsOf(WidgetTester t, AppDatabase db) => real(
    t,
    () async => {
      for (final row in await db.select(db.accounts).get())
        if (row.kind != 'cash' && row.deletedAt == null) row.name,
    },
  );

  Future<List<String>> copies(WidgetTester t, [AppDatabase? of]) => real(
    t,
    () async => [
      for (final copy in await AutoBackupsRepo(
        of ?? db,
        BackupRepo(of ?? db),
      ).watchAll().first)
        copy.reason,
    ],
  );

  Future<String?> linked(WidgetTester t) => real(t, SyncStore(db).account);

  /// What a new device would get from the account.
  Future<Set<String>> inAccount(WidgetTester t) async {
    final fresh = Device(server)..user = _ayseId;
    await real(t, () => fresh.switcher.link(_ayseId, keepDevice: false));
    return accountsOf(t, fresh.db);
  }

  ProviderContainer containerOf(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(Scaffold).first));

  /// The page on a device whose user is signed in, unless [signedIn] is false
  /// or it is not [link]ed. The account holds "Banka 1" from the device that
  /// is returned.
  Future<Device> open(
    WidgetTester t, {
    bool link = true,
    bool signedIn = true,
    bool phone = true,
    Size size = const Size(390, 1200),
    double textScale = 1,
    AppLanguage language = AppLanguage.tr,
    bool app = false,
    Future<void> Function()? before,
  }) async {
    auth = FakeSyncAuth(
      kept: link && signedIn ? AuthUser(id: _ayseId, email: _ayse) : null,
    );
    late Device other;
    await t.runAsync(() async {
      await db.readSettings();
      await db.setSetting('language', language.name);
      other = await accountOf(server, _ayse);
      if (link) {
        final here = Device(server)..user = _ayseId;
        await here.db.close();
        // As after signing in here: the account's records, and nothing waits.
        await AccountSwitch(
          db: db,
          store: SyncStore(db),
          server: server.session(() => _ayseId),
          backups: AutoBackupsRepo(db, BackupRepo(db)),
          engine: other.engine,
          onReplaced: () async {},
          language: () => 'tr',
        ).link(_ayseId, keepDevice: false);
        await db.delete(db.autoBackups).go();
      }
      await before?.call();
    });
    final overrides = <Override>[
      databaseProvider.overrideWithValue(db),
      ...ledgerOverrides(
        clock: () => _now,
        prefs: AppPrefs(language: language),
      ),
      phoneProvider.overrideWithValue(phone),
      fileGatewayProvider.overrideWithValue(files),
      ...syncOverrides(auth, server),
    ];
    if (!app) {
      await pumpSheet(
        t,
        dataPage(),
        overrides: overrides,
        size: size,
        textScale: textScale,
      );
      await settle(t);
      return other;
    }
    // Only the whole app knows other languages than Turkish.
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final router = buildRouter(initialLocation: '/ayarlar');
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MelfiApp(router: router),
      ),
    );
    await settle(t);
    return other;
  }

  /// A backup file of a device with one bank account, "Dosyadaki".
  Future<Uint8List> file(WidgetTester t) => real(t, () async {
    final device = Device(server);
    await device.accounts.add(name: 'Dosyadaki', balanceKurus: 100);
    return device.backups.backup.export();
  });

  Future<void> add(WidgetTester t, String name) =>
      real(t, () => AccountsRepo(db).add(name: name, balanceKurus: 100));

  group('signed in', () {
    testWidgets('deleting everything says so first, and reaches the others', (
      t,
    ) async {
      final other = await open(t);
      expect(find.textContaining(_everywhere), findsOneWidget);
      await add(t, 'Buradaki');
      await tap(t, 'Tüm verileri sil');
      expect(find.text('Silmek için tekrar dokun'), findsOneWidget);
      expect(find.textContaining(_everywhere), findsOneWidget);
      expect(await accountsOf(t, db), {'Banka 1', 'Buradaki'});
      await tap(t, 'Silmek için tekrar dokun');

      expect(find.text('Tüm veriler silindi. $_kept'), findsOneWidget);
      expect(find.text('Geri al'), findsNothing);
      expect(await accountsOf(t, db), isEmpty);
      expect(await copies(t), ['replaced']);
      expect(await linked(t), _ayseId);
      expect(await inAccount(t), isEmpty);
      // The other device takes it over and keeps what it had.
      await real(t, other.engine.run);
      expect(await accountsOf(t, other.db), isEmpty);
      expect(await copies(t, other.db), ['account_replaced']);
      await closeApp(t);
    });

    testWidgets('a restore says so first, and arrives with a copy there', (
      t,
    ) async {
      final other = await open(t);
      files.picked = await file(t);
      await tap(t, 'Yedekten geri yükle');
      expect(
        find.textContaining('Şimdiki veriler bununla değişir. $_everywhere'),
        findsOneWidget,
      );
      expect(await accountsOf(t, db), {'Banka 1'});
      await tap(t, 'Geri yükle');
      expect(find.text('Yedek geri yüklendi. $_kept'), findsOneWidget);
      expect(find.text('Geri al'), findsNothing);
      expect(button('Geri yükle'), findsNothing);
      expect(await accountsOf(t, db), {'Dosyadaki'});
      await real(t, other.engine.run);
      expect(await accountsOf(t, other.db), {'Dosyadaki'});
      final theirs = await real(t, () async {
        final copy = (await other.backups.watchAll().first).single;
        await other.backups.backup.restore(await other.backups.read(copy.id));
        return copy.reason;
      });
      expect(theirs, 'account_replaced');
      expect(await accountsOf(t, other.db), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('the copy in the list brings it all back, everywhere', (
      t,
    ) async {
      final other = await open(t);
      await tap(t, 'Tüm verileri sil');
      await tap(t, 'Silmek için tekrar dokun');
      expect(find.text('Otomatik yedekler'), findsOneWidget);
      await tap(t, 'Silmeden veya yedekten dönmeden önce');
      expect(
        find.textContaining('22 Aralık 2026 10.14 tarihli yedek · 0 hareket.'),
        findsOneWidget,
      );
      expect(await accountsOf(t, db), isEmpty);
      await tap(t, 'Geri yükle');
      expect(await accountsOf(t, db), {'Banka 1'});
      expect(await copies(t), ['replaced', 'replaced']);
      await real(t, other.engine.run);
      expect(await accountsOf(t, other.db), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('known to be offline, both rows say so and nothing starts', (
      t,
    ) async {
      await open(t, before: () async => server.offline = true);
      expect(find.text(_offline), findsNWidgets(2));
      await tap(t, 'Tüm verileri sil');
      expect(find.text('Silmek için tekrar dokun'), findsNothing);
      expect(find.text('$_offline.'), findsOneWidget);
      await tap(t, 'Yedekten geri yükle');
      expect(files.calls, isEmpty);
      // The toast lies over the row.
      containerOf(t).read(toastProvider.notifier).dismiss();
      await t.pumpAndSettle();
      // The connection is back before the next run would have found out.
      server.offline = false;
      await tap(t, 'Tüm verileri sil');
      expect(find.text('Silmek için tekrar dokun'), findsOneWidget);
      expect(find.text(_offline), findsNothing);
      expect(await accountsOf(t, db), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('offline without knowing, the attempt says so', (t) async {
      await open(t);
      await add(t, 'Buradaki');
      server.offline = true;
      await tap(t, 'Tüm verileri sil');
      await tap(t, 'Silmek için tekrar dokun');
      expect(find.text('Silinemedi. $_offline.'), findsOneWidget);
      expect(find.text('Geri al'), findsNothing);
      expect(await accountsOf(t, db), {'Banka 1', 'Buradaki'});
      expect(await copies(t), isEmpty);
      // Now it is known.
      expect(find.text(_offline), findsNWidgets(2));
      server.offline = false;
      expect(await inAccount(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('a restore that fails can be tried again', (t) async {
      await open(t);
      files.picked = await file(t);
      await tap(t, 'Yedekten geri yükle');
      server.offline = true;
      await tap(t, 'Geri yükle');
      expect(find.text('Geri yüklenemedi. $_offline.'), findsOneWidget);
      expect(await accountsOf(t, db), {'Banka 1'});
      server.offline = false;
      await tap(t, 'Geri yükle');
      expect(await accountsOf(t, db), {'Dosyadaki'});
      await closeApp(t);
    });

    testWidgets('a session that ends meanwhile changes nothing', (t) async {
      await open(t);
      await tap(t, 'Tüm verileri sil');
      server.before = (call) async {
        if (call == 'startReplacement') auth.become(null);
      };
      await tap(t, 'Silmek için tekrar dokun');
      expect(
        find.text('Silinemedi. Oturumun kapandı; önce tekrar giriş yap.'),
        findsOneWidget,
      );
      expect(await accountsOf(t, db), {'Banka 1'});
      expect(await linked(t), _ayseId);
      expect(await copies(t), isEmpty);
      expect(await inAccount(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('an account that keeps changing changes nothing', (t) async {
      final other = await open(t);
      await tap(t, 'Tüm verileri sil');
      var busy = false;
      var n = 1;
      server.before = (call) async {
        if (call != 'startReplacement' || busy) return;
        busy = true;
        await other.accounts.add(name: 'Banka ${++n}', balanceKurus: 1);
        await other.engine.run();
        busy = false;
      };
      await tap(t, 'Silmek için tekrar dokun');
      expect(
        find.text(
          'Silinemedi. Bu sırada başka bir cihazdan kayıt geldi; '
          'biraz sonra yeniden dene.',
        ),
        findsOneWidget,
      );
      server.before = null;
      // Three tries, and what came with them is here.
      expect(await inAccount(t), {'Banka 1', 'Banka 2', 'Banka 3', 'Banka 4'});
      expect(await accountsOf(t, db), containsAll(['Banka 1', 'Banka 2']));
      expect(await copies(t), isEmpty);
      await closeApp(t);
    });

    testWidgets('while it runs the page is busy, also when opened again', (
      t,
    ) async {
      await open(t);
      final answer = Completer<void>();
      var asked = 0;
      server.before = (call) async {
        if (call != 'commitReplacement') return;
        asked++;
        await answer.future;
      };
      await tap(t, 'Tüm verileri sil');
      final again = find.text('Silmek için tekrar dokun');
      await t.tap(again);
      await t.tap(again);
      await settle(t);
      expect(find.text('Siliniyor'), findsOneWidget);
      // The sheet goes, the deletion does not.
      await t.tapAt(const Offset(195, 10));
      await settle(t);
      expect(find.byKey(const Key('sheet')), findsNothing);
      await tap(t, 'Aç');
      expect(find.text('Siliniyor'), findsOneWidget);
      await t.tap(find.text('Siliniyor'));
      await t.tap(find.text('Yedekten geri yükle'));
      await settle(t);
      expect(files.calls, isEmpty);
      await t.tapAt(const Offset(195, 10));
      await settle(t);
      answer.complete();
      await settle(t);
      expect(asked, 1);
      expect(find.text('Tüm veriler silindi. $_kept'), findsOneWidget);
      expect(await accountsOf(t, db), isEmpty);
      expect(await copies(t), ['replaced']);
      await closeApp(t);
    });

    testWidgets('signed out by another tab after it was asked: not done here '
        'instead', (t) async {
      await open(t);
      files.picked = await file(t);
      await tap(t, 'Yedekten geri yükle');
      // The page has not been drawn anew yet.
      auth.become(null);
      await t.tap(find.text('Geri yükle'));
      await settle(t);
      expect(find.textContaining('Geri yüklenemedi.'), findsOneWidget);
      expect(await accountsOf(t, db), {'Banka 1'});
      expect(await linked(t), _ayseId);
      await closeApp(t);
    });
  });

  testWidgets('what the deletion reaches changes between the taps: it asks '
      'again', (t) async {
    await open(t, signedIn: false);
    await tap(t, 'Tüm verileri sil');
    auth.become(AuthUser(id: _ayseId, email: _ayse));
    await settle(t);
    expect(find.text('Silmek için tekrar dokun'), findsNothing);
    expect(find.textContaining(_everywhere), findsOneWidget);
    await tap(t, 'Tüm verileri sil');
    expect(await accountsOf(t, db), {'Banka 1'});
    await closeApp(t);
  });

  testWidgets('unlinked by another tab after it was asked: not done here '
      'without a copy', (t) async {
    await open(t);
    await tap(t, 'Tüm verileri sil');
    await real(t, SyncStore(db).unlink);
    await t.tap(find.text('Silmek için tekrar dokun'));
    await settle(t);
    expect(
      find.text('Silinemedi. Bu sırada oturumun değişti; yeniden dene.'),
      findsOneWidget,
    );
    expect(await accountsOf(t, db), {'Banka 1'});
    expect(await inAccount(t), {'Banka 1'});
    await closeApp(t);
  });

  group('linked without a session', () {
    testWidgets('deleting ends the link and never reaches the account', (
      t,
    ) async {
      final other = await open(t, signedIn: false);
      expect(find.textContaining(_everywhere), findsNothing);
      expect(find.textContaining(_leaves), findsOneWidget);
      await add(t, 'Buradaki');
      await tap(t, 'Tüm verileri sil');
      await tap(t, 'Silmek için tekrar dokun');
      expect(find.text('Tüm veriler silindi'), findsOneWidget);
      expect(await accountsOf(t, db), isEmpty);
      expect(await linked(t), isNull);
      expect(await real(t, SyncStore(db).waiting), isEmpty);
      expect(await copies(t), isEmpty);

      await tap(t, 'Geri al');
      expect(await accountsOf(t, db), {'Banka 1', 'Buradaki'});
      // The records are back, the link is not: the next sign-in asks.
      expect(await linked(t), isNull);
      final comparison = await real(
        t,
        () => AccountSwitch(
          db: db,
          store: SyncStore(db),
          server: server.session(() => _ayseId),
          backups: AutoBackupsRepo(db, BackupRepo(db)),
          engine: other.engine,
          onReplaced: () async {},
          language: () => 'tr',
        ).compare(),
      );
      expect(comparison.choice, LinkChoice.ask);
      expect(await inAccount(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('broken off between the end of the link and the change, both '
        'are as before', (t) async {
      await open(t, signedIn: false);
      await add(t, 'Buradaki');
      final waiting = await real(t, SyncStore(db).waiting);
      expect(waiting, isNotEmpty);
      // Refused once it has begun: what it wrote is undone, as after a kill.
      await real(
        t,
        () => db.customStatement(
          'CREATE TEMP TRIGGER broken BEFORE DELETE ON main.accounts '
          "BEGIN SELECT RAISE(ABORT, 'killed'); END",
        ),
      );
      await tap(t, 'Tüm verileri sil');
      await tap(t, 'Silmek için tekrar dokun');
      expect(find.text('Silinemedi.'), findsOneWidget);
      expect(await accountsOf(t, db), {'Banka 1', 'Buradaki'});
      expect(await linked(t), _ayseId);
      expect(
        [for (final e in await real(t, SyncStore(db).waiting)) e.recordId],
        [for (final e in waiting) e.recordId],
      );
      expect(await inAccount(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('a restore works offline and says that the device leaves', (
      t,
    ) async {
      await open(t, signedIn: false, phone: false);
      server.offline = true;
      files.picked = await file(t);
      await tap(t, 'Yedekten geri yükle');
      expect(find.textContaining('Bu tarayıcı hesabından'), findsNWidgets(2));
      expect(find.textContaining('telefon'), findsNothing);
      await tap(t, 'Geri yükle');
      expect(find.text('Yedek geri yüklendi'), findsOneWidget);
      expect(find.text('Geri al'), findsOneWidget);
      expect(await accountsOf(t, db), {'Dosyadaki'});
      expect(await linked(t), isNull);
      server.offline = false;
      expect(await inAccount(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('signed in by another tab after it was asked: nothing is '
        'done', (t) async {
      await open(t, signedIn: false);
      files.picked = await file(t);
      await tap(t, 'Yedekten geri yükle');
      auth.become(AuthUser(id: _ayseId, email: _ayse));
      await t.tap(find.text('Geri yükle'));
      await settle(t);
      expect(
        find.text(
          'Geri yüklenemedi. Bu sırada oturumun değişti; yeniden dene.',
        ),
        findsOneWidget,
      );
      expect(await accountsOf(t, db), {'Banka 1'});
      expect(await inAccount(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('an undo after another tab linked an account changes '
        'nothing', (t) async {
      await open(t, signedIn: false);
      await tap(t, 'Tüm verileri sil');
      await tap(t, 'Silmek için tekrar dokun');
      await real(t, () => SyncStore(db).link('another'));
      await tap(t, 'Geri al');
      expect(find.text('Kaydedilemedi.'), findsOneWidget);
      expect(await accountsOf(t, db), isEmpty);
      expect(await real(t, SyncStore(db).waiting), isEmpty);
      await closeApp(t);
    });
  });

  group('the automatic backups', () {
    /// Keeps three copies, "Eski 1" being the oldest, and leaves "Şimdi".
    Future<void> three() async {
      final backups = AutoBackupsRepo(db, BackupRepo(db));
      final accounts = AccountsRepo(db);
      for (final (i, reason) in [
        'kept_account',
        'kept_device',
        'account_replaced',
      ].indexed) {
        final id = await accounts.add(name: 'Eski ${i + 1}', balanceKurus: 1);
        await backups.save(reason);
        await accounts.remove(id);
      }
      await accounts.add(name: 'Şimdi', balanceKurus: 1);
    }

    testWidgets('are not there without any', (t) async {
      await open(t, link: false);
      expect(find.text('Otomatik yedekler'), findsNothing);
      expect(find.textContaining(_everywhere), findsNothing);
      expect(find.textContaining('hesab'), findsNothing);
      await closeApp(t);
    });

    testWidgets('say when and why, newest first, without an account too', (
      t,
    ) async {
      await open(t, link: false, before: three);
      var above = t.getTopLeft(find.text('Otomatik yedekler')).dy;
      for (final reason in [
        'Başka cihaz hepsini değiştirmeden önce',
        'Hesapta duran kayıtlar',
        'Hesaptakiler alınmadan önce',
      ]) {
        final top = t.getTopLeft(find.text(reason)).dy;
        expect(top, greaterThan(above), reason: reason);
        above = top;
      }
      expect(find.text('22 Aralık 2026 10.14'), findsNWidgets(3));
      await closeApp(t);
    });

    testWidgets('the oldest can be restored although a new one is taken, and '
        'undone', (t) async {
      await open(t, link: false, before: three);
      await tap(t, 'Hesaptakiler alınmadan önce');
      expect(await accountsOf(t, db), {'Şimdi'});
      await tap(t, 'Geri yükle');
      expect(await accountsOf(t, db), {'Eski 1'});
      expect(await copies(t), ['replaced', 'account_replaced', 'kept_device']);
      expect(find.text('Yedek geri yüklendi'), findsOneWidget);
      await tap(t, 'Geri al');
      expect(await accountsOf(t, db), {'Şimdi'});
      // Undone, it is still there.
      expect(await copies(t), [
        'account_replaced',
        'kept_device',
        'kept_account',
      ]);
      await closeApp(t);
    });

    testWidgets('the oldest can be restored for the whole account', (t) async {
      final other = await open(t, before: three);
      await tap(t, 'Hesaptakiler alınmadan önce');
      expect(find.textContaining(_everywhere), findsNWidgets(2));
      await tap(t, 'Geri yükle');
      expect(await accountsOf(t, db), {'Banka 1', 'Eski 1'});
      expect(await copies(t), ['replaced', 'account_replaced', 'kept_device']);
      await real(t, other.engine.run);
      expect(await accountsOf(t, other.db), {'Banka 1', 'Eski 1'});
      await closeApp(t);
    });

    testWidgets('one that is gone by now says so', (t) async {
      await open(t, link: false, before: three);
      final row = find.text('Hesapta duran kayıtlar');
      await real(t, () => db.customStatement('DELETE FROM auto_backups'));
      await t.tap(row);
      await settle(t);
      expect(find.text('Geri yüklenemedi.'), findsOneWidget);
      expect(await accountsOf(t, db), {'Şimdi'});
      await closeApp(t);
    });
  });

  testWidgets('in English there is no Turkish letter', (t) async {
    await open(
      t,
      language: AppLanguage.en,
      app: true,
      before: () => AutoBackupsRepo(db, BackupRepo(db)).save('kept_device'),
    );
    void expectEnglish(String where) {
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        expect(
          w.data ?? '',
          isNot(matches(RegExp('[çğıöşüÇĞİÖŞÜ]'))),
          reason: where,
        );
      }
    }

    await tap(t, 'My data');
    expect(find.text('What was in the account'), findsOneWidget);
    expect(find.text('December 22, 2026 at 10:14'), findsOneWidget);
    expectEnglish('page');
    await tap(t, 'What was in the account');
    expectEnglish('question');
    server.offline = true;
    await tap(t, 'Restore');
    expect(
      find.text('Could not restore. You need to be online.'),
      findsOneWidget,
    );
    expectEnglish('offline');
    await closeApp(t);
  });

  testWidgets('no overflow at 320 with scale 2', (t) async {
    await open(
      t,
      size: const Size(320, 640),
      textScale: 2,
      before: () async {
        await AutoBackupsRepo(db, BackupRepo(db)).save('account_replaced');
        server.offline = true;
      },
    );
    expect(find.text(_offline), findsNWidgets(2));
    expect(t.takeException(), isNull);
    server.offline = false;
    await tap(t, 'Başka cihaz hepsini değiştirmeden önce');
    await tap(t, 'Başka cihaz hepsini değiştirmeden önce');
    expect(button('Geri yükle').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
    await tap(t, 'Geri yükle');
    expect(t.takeException(), isNull);
    await closeApp(t);
  });
}
