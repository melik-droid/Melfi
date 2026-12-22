import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/account_set.dart';
import 'package:melfi/data/sync/account_switch.dart';
import 'package:melfi/data/sync/sync_engine.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/domain/savings.dart';
import 'package:melfi/domain/recurrence.dart';

import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';

void main() {
  late DateTime time;
  late FakeSyncServer server;

  /// The calls that reached the server, or tried to.
  late List<String> calls;

  setUp(() {
    time = DateTime(2026, 11, 30, 10);
    server = FakeSyncServer(clock: () => time);
    calls = [];
    server.before = (call) async => calls.add(call);
  });

  final market = seedId('cat-exp-0');
  final cash = PaymentRef(PaymentKind.account, cashAccountId);

  /// Time goes by for everyone.
  void pass(List<Device> devices, [Duration by = const Duration(minutes: 1)]) {
    time = time.add(by);
    for (final device in devices) {
      device.now = device.now.add(by);
    }
  }

  EntryDraft expense(int amount, {String? category, String? note}) =>
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: amount,
        date: DateTime(2026, 11, 30),
        categoryId: category ?? market,
        payment: cash,
        note: note,
      );

  Future<EntryRef> spend(Device on, int amount, {String? category}) =>
      on.moves.add(expense(amount, category: category));

  Future<Movement?> move(Device on, String id) => (on.db.select(
    on.db.movements,
  )..where((m) => m.id.equals(id))).getSingleOrNull();

  Future<List<int>> amounts(Device on) async => [
    for (final m in await on.db.select(on.db.movements).get())
      if (m.deletedAt == null) m.amountKurus,
  ]..sort();

  Future<List<SyncEntry>> entries(Device on) =>
      on.db.select(on.db.syncEntries).get();

  Future<Set<String>> waiting(Device on) async => {
    for (final e in await on.store.waiting()) e.recordId,
  };

  /// Everything on the device, what sync notes included.
  Future<Map<String, List<Map<String, Object?>>>> everything(Device on) async =>
      {
        for (final table in on.db.allTables)
          table.actualTableName: [
            for (final row
                in await on.db
                    .customSelect(
                      'SELECT * FROM "${table.actualTableName}" ORDER BY 1, 2',
                    )
                    .get())
              row.data,
          ],
      };

  /// The rows of every data table, as a backup holds them.
  Map<String, List<Map<String, Object?>>> data(
    Map<String, List<Map<String, Object?>>> all,
  ) => {...all}
    ..remove('sync_entries')
    ..remove('sync_state')
    ..remove('auto_backups');

  Future<({int epoch, List<ServerRecord> records})> account() async {
    final hook = server.before;
    server.before = null;
    final records = <ServerRecord>[];
    var epoch = 0;
    for (var after = 0; ;) {
      final page = await server.as(syncUser).pull(schema: 4, after: after);
      epoch = page.epoch;
      records.addAll(page.records);
      after = page.cursor;
      if (page.more) continue;
      server.before = hook;
      return (epoch: epoch, records: records);
    }
  }

  Future<List<String>> reasons(Device on) async => [
    for (final b in await on.backups.watchAll().first) b.reason,
  ];

  Future<Uint8List> latestBackup(Device on) async =>
      on.backups.read((await on.backups.watchAll().first).first.id);

  /// A device without an account that [file] was restored on.
  Future<Device> restored(Uint8List file) async {
    final device = Device(server);
    await device.backups.backup.restore(file);
    return device;
  }

  /// Runs [then] in the first [times] calls named [call].
  Future<void> Function(String) during(
    String call,
    Future<void> Function() then, {
    int times = 1,
  }) {
    var left = times;
    return (name) async {
      calls.add(name);
      if (name != call || left == 0) return;
      left--;
      await then();
    };
  }

  /// Until nobody has news for the others.
  Future<void> settle(List<Device> devices) async {
    for (var i = 0; i < 2; i++) {
      for (final device in devices) {
        await device.engine.run();
      }
    }
    for (final device in devices) {
      expect(await waiting(device), isEmpty);
    }
    await expectSame(devices);
  }

  group('comparing', () {
    test('a new account and a used phone ask nothing', () async {
      final phone = Device(server);
      await spend(phone, 100);
      final before = await everything(phone);

      final sides = await phone.switcher.compare();

      expect(sides.choice, LinkChoice.none);
      expect(sides.keepDevice, isTrue);
      expect(sides.device.own, isTrue);
      expect(sides.device.records, 1);
      expect(sides.device.latest, DateTime(2026, 11, 30, 10));
      expect(sides.account.own, isFalse);
      expect(sides.account.records, 0);
      expect(sides.account.latest, isNull);
      expect(await everything(phone), before);
      expect(calls, ['pull']);
    });

    test('a used account and a fresh browser ask nothing', () async {
      final [phone] = await linkedDevices(server, 1);
      await spend(phone, 100);
      pass([phone]);
      await spend(phone, 200);
      await phone.engine.run();
      final browser = Device(server);

      final sides = await browser.switcher.compare();

      expect(sides.choice, LinkChoice.none);
      expect(sides.keepDevice, isFalse);
      expect(sides.device.own, isFalse);
      expect(sides.account.own, isTrue);
      expect(sides.account.records, 2);
      expect(sides.account.latest, DateTime(2026, 11, 30, 10, 1));
    });

    test('two used sides ask', () async {
      final [phone] = await linkedDevices(server, 1);
      await spend(phone, 100);
      await phone.engine.run();
      final browser = Device(server);
      await spend(browser, 200);

      expect((await browser.switcher.compare()).choice, LinkChoice.ask);
    });

    test(
      'with nothing on either side the account stays, if it has a set',
      () async {
        final browser = Device(server);
        expect((await browser.switcher.compare()).keepDevice, isTrue);

        await linkedDevices(server, 1);
        final sides = await browser.switcher.compare();
        expect(sides.choice, LinkChoice.none);
        expect(sides.keepDevice, isFalse);
      },
    );

    test(
      'a device of another account asks, though this one is empty',
      () async {
        final web = Device(server);
        await spend(web, 100);
        await web.store.link('someone else');

        final sides = await web.switcher.compare();
        expect(sides.choice, LinkChoice.ask);
        expect(sides.device.records, 1);
        expect(sides.account.records, 0);
        expect(sides.account.latest, isNull);
        expect(sides.account.own, isFalse);

        // The same with a set that holds what every device starts with.
        await linkedDevices(server, 1);
        expect((await web.switcher.compare()).choice, LinkChoice.ask);

        // Not for its own account.
        await web.store.link(syncUser);
        expect((await web.switcher.compare()).choice, LinkChoice.none);
      },
    );

    test('a device of another account without records asks nothing', () async {
      final web = Device(server);
      await web.store.link('someone else');
      final sides = await web.switcher.compare();
      expect(sides.choice, LinkChoice.none);
      expect(sides.keepDevice, isFalse);
    });

    test('what was deleted for one account does not go to another', () async {
      final web = Device(server);
      await web.store.link('someone else');
      await web.moves.remove(await spend(web, 100));

      final sides = await web.switcher.compare();
      expect(sides.choice, LinkChoice.none);
      await web.switcher.link(
        syncUser,
        keepDevice: sides.keepDevice,
        comparison: sides,
      );

      expect(await web.store.account(), syncUser);
      final set = await collectAccount(
        server.as(syncUser),
        user: syncUser,
        schema: web.db.schemaVersion,
      );
      expect(set.records, isNotEmpty);
      expect(set.records.where((r) => r.kind == 'movements'), isEmpty);
    });

    test('what every device starts with is nobody\'s own', () async {
      final device = Device(server);
      Future<SideSummary> side() async =>
          (await device.switcher.compare()).device;

      await localizeSeed(device.db, 'en');
      await setCardSort(device.db, CardSort.debt);
      await device.moves.remove(await spend(device, 100));
      expect((await side()).own, isFalse);

      await device.accounts.correctBalance(cashAccountId, 5000);
      expect((await side()).own, isTrue);
      expect((await side()).records, 1);
    });

    test('a monthly limit on a starting category is the user\'s own', () async {
      final device = Device(server);
      await device.categories.setLimit(market, 500000);

      final sides = await device.switcher.compare();

      expect(sides.device.own, isTrue);
      expect(sides.device.records, 1);
    });

    test('a purchase counts once, and a page twice read too', () async {
      final [phone] = await linkedDevices(server, 1);
      final card = await phone.db
          .into(phone.db.cards)
          .insertReturning(
            CardsCompanion.insert(
              name: 'Kart',
              bankName: 'Banka',
              theme: 0,
              limitKurus: 100000,
              openingDebtKurus: 0,
              openingAt: phone.now,
              statementDay: 1,
              dueDay: 10,
              createdAt: phone.now,
              updatedAt: phone.now,
            ),
          );
      await phone.moves.add(
        EntryDraft(
          kind: EntryKind.expense,
          amountKurus: 900,
          date: DateTime(2026, 11, 30),
          categoryId: market,
          payment: PaymentRef(PaymentKind.card, card.id),
          installments: 3,
        ),
      );
      await phone.engine.run();
      final counts = <(int, int?)>[];

      final sides = await Device(server).switcher
          .compare(onProgress: (count, total) => counts.add((count, total)));

      expect(sides.account.records, 2);
      final all = (await account()).records.length;
      expect(counts, [(all, all)]);
    });
  });

  group('linking', () {
    late Device phone, browser;

    /// Both sides have records of their own.
    setUp(() async {
      [phone] = await linkedDevices(server, 1);
      await spend(phone, 100);
      await phone.engine.run();
      browser = Device(server);
      await spend(browser, 200);
      calls.clear();
    });

    test('keeping the account takes its records', () async {
      final own = data(await everything(browser));

      await browser.switcher.link(syncUser, keepDevice: false);

      expect(await browser.store.account(), syncUser);
      expect(await amounts(browser), [100]);
      expect(await reasons(browser), ['kept_account']);
      expect(browser.replaced, 1);
      await expectSame([phone, browser]);
      final old = await restored(await latestBackup(browser));
      expect(data(await everything(old)), own);
      await settle([phone, browser]);
      expect(browser.replaced, 1);
    });

    test('the losing side can be restored from its backup', () async {
      final theirs = await syncedRows(phone);

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(await amounts(browser), [200]);
      expect(await reasons(browser), ['kept_device']);
      expect(browser.replaced, 0);
      final old = await restored(await latestBackup(browser));
      expect(await syncedRows(old), theirs);
    });

    test('many large records go in more parts', () async {
      await browser.db.transaction(() async {
        // 10 KB each.
        for (var i = 1; i <= 120; i++) {
          await browser.moves.add(expense(i, note: 'a' * 10000));
        }
      });

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(calls.where((c) => c == 'addToReplacement'), hasLength(3));
      await phone.engine.run();
      expect(await amounts(phone), hasLength(121));
      await settle([phone, browser]);
    });

    test('keeping the device sends its records to the others', () async {
      final before = data(await everything(browser));

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(data(await everything(browser)), before);
      expect(await waiting(browser), isEmpty);
      final now = await account();
      expect(await browser.store.epoch(), now.epoch);
      expect(await browser.store.cursor(), now.records.length);
      expect(
        {
          for (final e in await entries(browser))
            (e.kind, e.recordId): e.serverNo,
        },
        {for (final r in now.records) (r.kind, r.id): r.no},
      );
      await phone.engine.run();
      expect(await amounts(phone), [200]);
      expect((await reasons(phone)).first, 'account_replaced');
      await settle([phone, browser]);
    });

    test('a first device fills the account, without a backup', () async {
      final fresh = FakeSyncServer(clock: () => time);
      final first = Device(fresh);
      await spend(first, 300);

      await first.switcher.link(syncUser, keepDevice: true);

      expect(await reasons(first), isEmpty);
      final second = Device(fresh);
      await second.switcher.link(syncUser, keepDevice: false);
      expect(await amounts(second), [300]);
      await settle([first, second]);
    });

    group('to keep an account without a set', () {
      late Device web;
      late Map<String, List<Map<String, Object?>>> before;

      /// In use for another account, for which a change waits.
      setUp(() async {
        server = FakeSyncServer(clock: () => time);
        server.before = (call) async => calls.add(call);
        web = Device(server);
        await spend(web, 300);
        await web.store.link('someone else');
        await web.db.setSetting(cardOrderKey, 'x');
        await web.db.setSetting('theme_mode', 'dark');
        await spend(web, 400);
        before = await everything(web);
      });

      Future<void> expectFresh() async {
        expect(await web.store.account(), syncUser);
        expect(await web.store.waiting(), isEmpty);
        expect(await amounts(web), isEmpty);
        expect((await web.switcher.compare()).device.own, isFalse);
        final settings = await web.db.readSettings();
        expect(settings, containsPair('theme_mode', 'dark'));
        expect(settings, isNot(contains(cardOrderKey)));
        final now = await account();
        expect(now.epoch, isNot(0));
        expect(now.records.map((r) => r.kind), isNot(contains('movements')));
      }

      test('both start from nothing, and a backup has the rest', () async {
        await web.switcher.link(syncUser, keepDevice: false);

        await expectFresh();
        expect(web.replaced, 1);
        expect(await reasons(web), ['kept_account']);
        final old = await restored(await latestBackup(web));
        expect(await amounts(old), [300, 400]);
        // It works like any other account from here on.
        await spend(web, 500);
        final phone = Device(server);
        await phone.switcher.link(syncUser, keepDevice: false);
        await settle([web, phone]);
        expect(await amounts(phone), [500]);
      });

      test('broken off at any call, the device is as it was', () async {
        for (final (what, breakOff) in <(String, void Function())>[
          ('no connection', () => web.offline = true),
          ('no session', () => web.user = null),
          ('another session', () => web.user = 'third'),
        ]) {
          for (final late in [false, true]) {
            for (var at = 0, came = true; came; at++) {
              server = FakeSyncServer(clock: () => time);
              var moment = 0;
              came = false;
              Future<void> count(String _) async {
                if (moment++ != at) return;
                came = true;
                breakOff();
              }

              if (late) {
                server.after = count;
              } else {
                server.before = count;
              }
              final device = web = Device(server);
              await spend(device, 300);
              await device.store.link('someone else');
              await spend(device, 400);
              final before = await everything(device);
              final reason = '$what at $at, late: $late';
              try {
                await device.switcher.link(syncUser, keepDevice: false);
              } on SyncException {
                expect(await everything(device), before, reason: reason);
              }
              server
                ..before = null
                ..after = null;
              final linked = await device.store.account();
              expect(await amounts(device), switch (linked) {
                syncUser => isEmpty,
                _ => [300, 400],
              }, reason: reason);
              expect(
                (await account()).records.map((r) => r.kind),
                isNot(contains('movements')),
                reason: reason,
              );
              if (linked == syncUser) continue;

              device
                ..offline = false
                ..user = syncUser;
              await device.switcher.link(syncUser, keepDevice: false);
              expect(await device.store.account(), syncUser, reason: reason);
              expect(await amounts(device), isEmpty, reason: reason);
            }
          }
        }
      });

      test('called off right before the last step', () async {
        await expectLater(
          web.switcher.link(syncUser, keepDevice: false, goOn: () => false),
          throwsA(isA<SyncSignedOut>()),
        );
        expect(await everything(web), before);
        expect((await account()).epoch, 0);
      });

      test('another device was faster: its records are taken', () async {
        final phone = Device(server);
        await spend(phone, 100);
        server.before = during('startReplacement', () async {
          server.before = null;
          await phone.switcher.link(syncUser, keepDevice: true);
        });

        await web.switcher.link(syncUser, keepDevice: false);

        expect(await amounts(web), [100]);
        expect(await reasons(web), ['kept_account']);
        await settle([web, phone]);
      });

      test('another tab signs out after the account got its set', () async {
        server.after = (call) async {
          if (call == 'commitReplacement') web.user = null;
        };
        await expectLater(
          web.switcher.link(syncUser, keepDevice: false),
          throwsA(isA<SyncSignedOut>()),
        );
        expect(await everything(web), before);
      });

      for (final other in ['third', syncUser]) {
        test('another tab links $other meanwhile: that link stays', () async {
          server.after = (call) async {
            if (call != 'commitReplacement') return;
            await web.store.link(other);
            await spend(web, 500);
          };
          final linking = web.switcher.link(syncUser, keepDevice: false);
          if (other == syncUser) {
            await linking;
          } else {
            await expectLater(linking, throwsA(isA<SyncSignedOut>()));
          }
          expect(await web.store.account(), other);
          expect(await amounts(web), [300, 400, 500]);
          expect(await web.store.waiting(), isNotEmpty);
          expect(await reasons(web), isEmpty);
        });
      }

      test('what is typed meanwhile is in the backup', () async {
        server.before = during('commitReplacement', () async {
          await spend(web, 500);
        });
        await web.switcher.link(syncUser, keepDevice: false);

        await expectFresh();
        final old = await restored(await latestBackup(web));
        expect(await amounts(old), [300, 400, 500]);
      });
    });

    test('without a connection nothing changes', () async {
      final before = await everything(browser);
      browser.offline = true;

      for (final keepDevice in [true, false]) {
        await expectLater(
          browser.switcher.link(syncUser, keepDevice: keepDevice),
          throwsA(isA<SyncOffline>()),
        );
      }

      expect(await everything(browser), before);
    });

    test('an edit made during the upload is not lost', () async {
      final kept = await spend(browser, 300);
      final gone = await spend(browser, 400);
      await browser.db.setSetting(cardOrderKey, 'x');
      late EntryRef added;
      pass([phone, browser]);
      server.before = during('commitReplacement', () async {
        await browser.moves.replace(kept, expense(350));
        await browser.moves.remove(gone);
        added = await spend(browser, 500);
        await browser.cards.restoreOrder(null, CardSort.manual);
      });

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(await waiting(browser), {
        kept.id,
        gone.id,
        added.id,
        cardOrderKey,
        cardSortKey,
      });
      await settle([phone, browser]);
      expect(await amounts(phone), [200, 350, 500]);
      expect(await phone.db.readSettings(), isNot(contains(cardOrderKey)));
    });

    test('a wipe during the upload starts over', () async {
      server.before = during(
        'commitReplacement',
        () => browser.backups.backup.wipe(language: 'tr'),
      );

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(await amounts(browser), isEmpty);
      expect(await waiting(browser), isEmpty);
      await settle([phone, browser]);
      // What the account had at first is not forgotten.
      expect(await reasons(browser), ['kept_device', 'kept_device']);
    });

    test('another device writes during the upload: its record is in the '
        'backup', () async {
      server.before = during('addToReplacement', () async {
        await spend(phone, 110);
        await phone.engine.run();
      });

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(calls.where((c) => c == 'startReplacement'), hasLength(2));
      expect(await reasons(browser), ['kept_device']);
      final old = await restored(await latestBackup(browser));
      expect(await amounts(old), [100, 110]);
      await settle([phone, browser]);
    });

    test('an account that never rests is left alone', () async {
      server.before = during('commitReplacement', () async {
        await spend(phone, 110);
        await phone.engine.run();
      }, times: 9);
      final before = await everything(browser);

      await expectLater(
        browser.switcher.link(syncUser, keepDevice: true),
        throwsA(isA<AccountChanged>()),
      );

      expect(calls.where((c) => c == 'startReplacement'), hasLength(3));
      expect(await everything(browser), before);
    });

    test('a lost reply to the commit is asked for again', () async {
      server.after = (call) async {
        if (call != 'commitReplacement') return;
        server.after = null;
        throw const SyncOffline();
      };

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(await browser.store.account(), syncUser);
      await settle([phone, browser]);
      expect(await amounts(phone), [200]);
    });

    test('too large a record changes nothing on either side', () async {
      await browser.moves.add(expense(300, note: 'x' * 40000));
      final before = await everything(browser);
      final theirs = await account();

      await expectLater(
        browser.switcher.link(syncUser, keepDevice: true),
        throwsA(isA<SyncAccountFull>()),
      );

      expect(await everything(browser), before);
      expect((await account()).epoch, theirs.epoch);
    });

    test('more records than an account holds change nothing', () async {
      final row = (await browser.db.select(browser.db.movements).get()).single;
      await browser.db.batch((batch) {
        batch.insertAll(browser.db.movements, [
          for (var i = 0; i < 20000; i++) row.copyWith(id: 'move-$i'),
        ]);
      });
      final epoch = (await account()).epoch;

      await expectLater(
        browser.switcher.link(syncUser, keepDevice: true),
        throwsA(isA<SyncAccountFull>()),
      );

      expect(await browser.store.account(), isNull);
      expect(await entries(browser), isEmpty);
      expect(await reasons(browser), isEmpty);
      expect((await account()).epoch, epoch);
    });

    test('another tab that linked meanwhile keeps its place', () async {
      late EntryRef later;
      server.after = (call) async {
        if (call != 'commitReplacement') return;
        server.after = null;
        await browser.store.link(syncUser);
        await browser.newEngine().run();
        later = await spend(browser, 300);
        await browser.newEngine().run();
        await browser.moves.replace(later, expense(310));
      };

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(await waiting(browser), {later.id});
      expect(await browser.store.cursor(), (await account()).records.last.no);
      await settle([phone, browser]);
      expect(await amounts(phone), [200, 310]);
      expect(await phone.switcher.overwritten(), isEmpty);
    });

    test('another account replaces the first one\'s notes', () async {
      final other = await browser.store.device();
      await browser.store.link('someone else');
      await spend(browser, 300);

      await browser.switcher.link(syncUser, keepDevice: true);

      expect(await browser.store.account(), syncUser);
      expect(await browser.store.device(), isNot(other));
      expect(await waiting(browser), isEmpty);
      await settle([phone, browser]);
    });

    test('screens are told of the new records', () async {
      final seen = <int>[];
      final sub = browser.db
          .select(browser.db.movements)
          .watch()
          .listen((rows) => seen.add(rows.single.amountKurus));
      addTearDown(sub.cancel);
      await pumpEventQueue();

      await browser.switcher.link(syncUser, keepDevice: false);
      await pumpEventQueue();

      expect(seen.last, 100);
    });
  });

  group('replacing everything', () {
    late Device a, b;

    setUp(() async {
      [a, b] = await linkedDevices(server, 2);
      await spend(a, 100);
      await settle([a, b]);
      calls.clear();
    });

    Future<void> wipe(Device on) => on.switcher.replaceEverything(
      () => on.backups.backup.wipe(language: 'tr'),
    );

    test(
      'a wipe on one device empties the other, which keeps a backup',
      () async {
        final before = await syncedRows(b);
        pass([a, b]);

        await wipe(a);

        expect(await amounts(a), isEmpty);
        expect(await waiting(a), isEmpty);
        expect((await reasons(a)).first, 'replaced');
        expect(a.replaced, 1);
        expect(await syncedRows(await restored(await latestBackup(a))), before);
        await b.engine.run();
        expect(await amounts(b), isEmpty);
        expect((await reasons(b)).first, 'account_replaced');
        expect(await syncedRows(await restored(await latestBackup(b))), before);
        await expectSame([a, b]);
        await a.engine.run();
        expect(a.replaced, 1);
      },
    );

    test('a slow upload still leaves the same rows on every device', () async {
      server.before = during(
        'commitReplacement',
        () async => pass([a, b], const Duration(minutes: 5)),
      );

      await wipe(a);
      await b.engine.run();

      // The cash account's opening time included.
      await expectSame([a, b]);
      expect(await waiting(a), isEmpty);
    });

    test('a restore brings its records and the settings that stay', () async {
      await a.db.setSetting('theme', 'dark');
      final file = await a.backups.backup.export();
      await a.db.setSetting('theme', 'light');
      await spend(a, 200);
      await settle([a, b]);
      pass([a, b]);

      await a.switcher.replaceEverything(() => a.backups.backup.restore(file));

      expect(await amounts(a), [100]);
      expect((await a.db.readSettings())['theme'], 'dark');
      await settle([a, b]);
      expect(await b.db.readSettings(), isNot(contains('theme')));
    });

    test('an offline wipe changes nothing', () async {
      await spend(a, 200);
      final before = await everything(a);
      a.offline = true;

      await expectLater(wipe(a), throwsA(isA<SyncOffline>()));

      expect(await everything(a), before);
      expect(a.replaced, 0);
    });

    test('a connection lost during the upload changes nothing', () async {
      final before = data(await everything(a));
      final epoch = (await account()).epoch;
      server.before = (call) async {
        if (call == 'addToReplacement') throw const SyncOffline();
      };

      await expectLater(wipe(a), throwsA(isA<SyncOffline>()));

      expect(data(await everything(a)), before);
      expect((await account()).epoch, epoch);
    });

    test('another device writes during the upload: the wipe pulls and tries '
        'again', () async {
      server.before = during('addToReplacement', () async {
        await spend(b, 200);
        await b.engine.run();
      });

      await wipe(a);

      expect(calls.where((c) => c == 'startReplacement'), hasLength(2));
      expect(await amounts(a), isEmpty);
      final old = await restored(await latestBackup(a));
      expect(await amounts(old), [100, 200]);
      await settle([a, b]);
      expect(await amounts(b), isEmpty);
    });

    test('three times at most', () async {
      server.before = during('addToReplacement', () async {
        await spend(b, 200);
        await b.engine.run();
      }, times: 9);

      await expectLater(wipe(a), throwsA(isA<AccountChanged>()));

      expect(calls.where((c) => c == 'startReplacement'), hasLength(3));
      expect(await amounts(a), [100, 200, 200]);
    });

    test(
      'one try is enough after records of the user\'s and a rule\'s',
      () async {
        await a.rules.add(
          RuleDraft(
            kind: 'expense',
            name: 'Kira',
            amountKurus: 900,
            isVariable: false,
            schedule: Schedule(
              frequency: Frequency.monthly,
              dayOfMonth: 30,
              startDate: DateTime(2026, 11, 30),
            ),
            autoPost: true,
            payment: cash,
            categoryId: market,
          ),
        );

        await wipe(a);

        expect(calls.where((c) => c == 'startReplacement'), hasLength(1));
        await settle([a, b]);
      },
    );

    test('a rolled-back rehearsal leaves no trace', () async {
      await spend(a, 200);
      await a.engine.run();
      final before = await everything(a);
      Future<int> version() async =>
          (await a.db.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version');
      final was = await version();
      final seen = <int>[];
      final sub = a.db
          .select(a.db.movements)
          .watch()
          .listen((rows) => seen.add(rows.length));
      addTearDown(sub.cancel);
      await pumpEventQueue();
      var runs = 0;
      server.before = (call) async {
        if (call == 'startReplacement') throw const SyncServerFailure();
      };

      await expectLater(
        a.switcher.replaceEverything(() async {
          runs++;
          await a.backups.backup.wipe(language: 'tr');
        }),
        throwsA(isA<SyncServerFailure>()),
      );
      await pumpEventQueue();

      expect(runs, 1);
      // A run notes its time and nothing else.
      Map<String, Object?> withoutTime(Map<String, List<Object?>> all) => {
        ...all,
        'sync_state': [
          for (final row in all['sync_state']!)
            if ((row! as Map)['key'] != 'last_sync') row,
        ],
      };
      expect(withoutTime(await everything(a)), withoutTime(before));
      expect(await version(), was);
      expect(seen.toSet(), {2});
      // Changes are noted as before.
      server.before = null;
      final next = await spend(a, 300);
      expect(await waiting(a), {next.id});
    });

    test(
      'what the change throws comes through, with nothing changed',
      () async {
        final before = data(await everything(a));

        await expectLater(
          a.switcher.replaceEverything(
            () => a.backups.backup.restore(Uint8List.fromList([1, 2])),
          ),
          throwsA(isA<BackupException>()),
        );

        expect(data(await everything(a)), before);
        expect(calls, isNot(contains('startReplacement')));
      },
    );

    test('a set the app cannot work with never reaches the account', () async {
      final before = data(await everything(a));

      await expectLater(
        a.switcher.replaceEverything(
          () => a.db
              .customStatement('DELETE FROM movements')
              .then(
                (_) => a.db.customStatement(
                  'UPDATE categories SET deleted_at = 1 WHERE is_fallback = 1',
                ),
              ),
        ),
        throwsA(isA<SyncServerFailure>()),
      );

      expect(data(await everything(a)), before);
      expect(calls, isNot(contains('startReplacement')));
    });

    test('an edit made during the upload is in the backup', () async {
      server.before = during('commitReplacement', () async {
        await spend(a, 200);
      });

      await wipe(a);

      expect(await amounts(a), isEmpty);
      expect(await waiting(a), isEmpty);
      final old = await restored(await latestBackup(a));
      expect(await amounts(old), [100, 200]);
    });

    test('a run that finds the new set first leaves nothing to do', () async {
      late EntryRef later;
      server.after = (call) async {
        if (call != 'commitReplacement') return;
        server.after = null;
        await a.engine.run();
        later = await spend(a, 300);
      };

      await wipe(a);

      expect(a.replaced, 1);
      expect((await reasons(a)).first, 'account_replaced');
      expect(await amounts(a), [300]);
      expect(await waiting(a), {later.id});
      await settle([a, b]);
    });

    test('a full account can be emptied', () async {
      final large = await a.moves.add(expense(200, note: 'x' * 40000));
      await expectLater(a.engine.run(), throwsA(isA<SyncAccountFull>()));

      await wipe(a);

      expect(await amounts(a), isEmpty);
      final old = await restored(await latestBackup(a));
      expect((await move(old, large.id))!.amountKurus, 200);
      await settle([a, b]);
    });

    test('too large a set leaves the account its old one', () async {
      final other = Device(server);
      await other.moves.add(expense(200, note: 'x' * 40000));
      final file = await other.backups.backup.export();
      final before = data(await everything(a));
      final epoch = (await account()).epoch;

      await expectLater(
        a.switcher.replaceEverything(() => a.backups.backup.restore(file)),
        throwsA(isA<SyncAccountFull>()),
      );

      expect(data(await everything(a)), before);
      expect((await account()).epoch, epoch);
    });

    test('one that ends the link meanwhile keeps the records', () async {
      server.before = during('commitReplacement', a.store.unlink);

      await expectLater(wipe(a), throwsStateError);

      expect(await amounts(a), [100]);
    });

    test('what another tab still misses is read before anything goes', () async {
      final engine = SyncEngine(
        db: a.db,
        store: a.store,
        server: a.session,
        backups: a.backups,
        // Another tab finds that it needs the whole account.
        onReplaced: () => a.store.readAgain(true),
      );
      final switcher = AccountSwitch(
        db: a.db,
        store: a.store,
        server: a.session,
        backups: a.backups,
        engine: engine,
        onReplaced: () async {},
        language: () => 'tr',
      );
      final missing = <String?>[];
      var pulls = 0;
      server.before = (call) async {
        // Between the run and the pull after it.
        if (call == 'pull' && ++pulls == 2) await wipe(b);
        if (call == 'startReplacement' && pulls > 0) {
          missing.add((await a.store.whereAt()).again);
        }
      };

      await switcher.replaceEverything(
        () => a.backups.backup.wipe(language: 'tr'),
      );

      // The other device's own replacement asks too, before anything is missed.
      expect(missing, [null, null]);
      await settle([a, b]);
    });

    test('without an account it runs once, on this device alone', () async {
      final alone = Device(server)..offline = true;
      await spend(alone, 200);
      var runs = 0;

      await alone.switcher.replaceEverything(() async {
        runs++;
        await alone.backups.backup.wipe(language: 'tr');
      });

      expect(runs, 1);
      expect(await amounts(alone), isEmpty);
      expect(await reasons(alone), isEmpty);
      expect(await entries(alone), isEmpty);
      expect(calls, isEmpty);
    });
  });

  group('bringing back', () {
    late Device a, b;

    setUp(() async {
      [a, b] = await linkedDevices(server, 2);
      calls.clear();
    });

    /// Changes one record on both devices, [b] later, so that [a] loses.
    Future<OverwrittenVersion> conflict(
      Future<void> Function() onA,
      Future<void> Function() onB,
    ) async {
      pass([a, b]);
      await onA();
      pass([a, b]);
      await onB();
      await settle([b, a]);
      return (await a.switcher.overwritten()).first;
    }

    test('the old version is a change made now, everywhere', () async {
      final ref = await spend(a, 100);
      await settle([a, b]);
      final lost = await conflict(
        () => a.moves.replace(ref, expense(110)),
        () => b.moves.replace(ref, expense(120)),
      );
      expect(await amounts(a), [120]);
      pass([a, b]);

      await a.switcher.bringBack(lost);

      final row = (await move(a, ref.id))!;
      expect(row.amountKurus, 110);
      expect(row.updatedAt, a.now);
      expect(row.generated, isFalse);
      expect(await waiting(a), {ref.id});
      await settle([a, b]);
      expect(await amounts(b), [110]);
      // It was made on the version that won, so it is no conflict.
      expect(await a.switcher.overwritten(), hasLength(1));
    });

    Future<bool> isBack(Device on, OverwrittenVersion version) async =>
        (await on.switcher.now(version)).back;

    test('a version is back while the record is as it was', () async {
      final ref = await spend(a, 100);
      await settle([a, b]);
      final lost = await conflict(
        () => a.moves.replace(ref, expense(110)),
        () => b.moves.replace(ref, expense(120)),
      );
      expect(await isBack(a, lost), isFalse);
      pass([a, b]);
      await a.switcher.bringBack(lost);
      expect(await isBack(a, lost), isTrue);
      // The server keeps it; another device sees that nothing is left to do.
      expect(await isBack(b, lost), isFalse);
      await settle([a, b]);
      expect(await isBack(b, lost), isTrue);
      await a.moves.replace(ref, expense(130));
      expect(await isBack(a, lost), isFalse);
    });

    test('a removed setting is back once it is gone', () async {
      OverwrittenVersion version(String kind, Map<String, Object?> data) =>
          OverwrittenVersion(
            id: '1',
            kind: kind,
            recordId: cardOrderKey,
            data: data,
            winner: const {},
            lostAt: time,
          );
      expect(await isBack(a, version('settings', const {})), isTrue);
      await a.db.setSetting(cardOrderKey, 'x');
      expect(await isBack(a, version('settings', const {})), isFalse);
      expect(
        await isBack(
          a,
          version('settings', const {'key': cardOrderKey, 'value': 'x'}),
        ),
        isTrue,
      );
      // Of a newer app.
      expect(await isBack(a, version('pets', const {})), isFalse);
      expect(await isBack(a, version('accounts', const {})), isFalse);
    });

    test('next to a version stands the record of now', () async {
      final ref = await spend(a, 100);
      await settle([a, b]);
      final lost = await conflict(
        () => a.moves.replace(ref, expense(110)),
        () => b.moves.replace(ref, expense(120)),
      );
      Future<Map<String, Object?>> now(Device on, [String? id]) async =>
          (await on.switcher.now(
            OverwrittenVersion(
              id: lost.id,
              kind: lost.kind,
              recordId: id ?? lost.recordId,
              data: lost.data,
              winner: lost.winner,
              lostAt: lost.lostAt,
            ),
          )).record;
      expect((await now(a))['amount_kurus'], 120);
      await a.moves.replace(ref, expense(130));
      expect((await now(a))['amount_kurus'], 130);
      await a.moves.remove(ref);
      expect((await now(a))['deleted_at'], isNotNull);
      // Not pulled yet.
      expect(await now(a, 'elsewhere'), lost.winner);
    });

    test("a rule's untouched record becomes the user's", () async {
      final ref = await spend(a, 100);
      final row = (await a.db.customSelect('SELECT * FROM movements').get())
          .single
          .data;

      await a.switcher.bringBack(
        OverwrittenVersion(
          id: '1',
          kind: 'movements',
          recordId: ref.id,
          data: {...row, 'amount_kurus': 90, 'generated': 1},
          winner: row,
          lostAt: time,
        ),
      );

      expect((await move(a, ref.id))!.amountKurus, 90);
      expect((await move(a, ref.id))!.generated, isFalse);
    });

    test('the latest is first', () async {
      final first = await spend(a, 100);
      final second = await spend(a, 200);
      await settle([a, b]);
      for (final ref in [first, second]) {
        await conflict(
          () => a.moves.replace(ref, expense(110)),
          () => b.moves.replace(ref, expense(120)),
        );
      }

      expect(
        [for (final v in await a.switcher.overwritten()) v.recordId],
        [second.id, first.id],
      );
    });

    test('a purchase comes back with its installments', () async {
      final card = await a.db
          .into(a.db.cards)
          .insertReturning(
            CardsCompanion.insert(
              name: 'Kart',
              bankName: 'Banka',
              theme: 0,
              limitKurus: 100000,
              openingDebtKurus: 0,
              openingAt: a.now,
              statementDay: 1,
              dueDay: 10,
              createdAt: a.now,
              updatedAt: a.now,
            ),
          );
      EntryDraft purchase(int installments) => EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 1200,
        date: DateTime(2026, 11, 30),
        categoryId: market,
        payment: PaymentRef(PaymentKind.card, card.id),
        installments: installments,
      );
      final ref = await a.moves.add(purchase(3));
      await settle([a, b]);

      for (final (mine, theirs) in [(2, 6), (4, 3)]) {
        final lost = await conflict(
          () => a.moves.replace(ref, purchase(mine)),
          () => b.moves.replace(ref, purchase(theirs)),
        );
        expect(await amounts(a), hasLength(theirs));
        pass([a, b]);

        await a.switcher.bringBack(lost);

        expect((await a.switcher.now(lost)).back, isTrue);
        expect(await amounts(a), List.filled(mine, 1200 ~/ mine));
        expect(await waiting(a), {ref.id});
        await settle([a, b]);
        expect(await amounts(b), hasLength(mine));
      }
    });

    test('a setting comes back, and so does its removal', () async {
      await a.db.setSetting(cardOrderKey, 'x');
      await settle([a, b]);
      final removed = await conflict(
        () => a.cards.restoreOrder(null, CardSort.manual),
        () => b.db.setSetting(cardOrderKey, 'y'),
      );
      expect(removed.recordId, cardOrderKey);

      await a.switcher.bringBack(removed);

      expect(await a.db.readSettings(), isNot(contains(cardOrderKey)));
      await settle([a, b]);
      expect(await b.db.readSettings(), isNot(contains(cardOrderKey)));
    });

    /// [bringBack] refuses [version], says nothing about it and does nothing.
    Future<void> expectRefused(OverwrittenVersion version) async {
      final before = await everything(a);
      await expectLater(
        a.switcher.bringBack(version),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'This version cannot be brought back.',
          ),
        ),
      );
      expect(await everything(a), before);
    }

    Future<String> category(String name) =>
        a.categories.add(name: name, kind: 'expense', icon: 'car');

    Future<void> rename(Device on, String id, String name) =>
        on.categories.update(
          id,
          name: name,
          icon: 'car',
          keywords: const [],
          monthlyLimitKurus: null,
        );

    test('not when its category is deleted', () async {
      final pets = await category('Evcil');
      final ref = await spend(a, 100, category: pets);
      await settle([a, b]);
      final lost = await conflict(
        () => a.moves.replace(ref, expense(110, category: pets)),
        () => b.moves.replace(ref, expense(120)),
      );
      await a.categories.delete(pets);
      await settle([a, b]);

      await expectRefused(lost);
    });

    RuleDraft rent({bool variable = false}) => RuleDraft(
      kind: 'expense',
      name: 'Kira',
      amountKurus: 900,
      isVariable: variable,
      schedule: Schedule(
        frequency: Frequency.monthly,
        dayOfMonth: 30,
        startDate: DateTime(2026, 11, 30),
      ),
      autoPost: !variable,
      payment: cash,
      categoryId: market,
    );

    /// The record as stored on [a], to be compared after it came back.
    Future<Map<String, Object?>> stored(String table, String id) async =>
        (await syncedRows(a))['$table $id']!;

    /// Brings [lost] back on [a] and expects its links and [b] to follow.
    Future<void> expectBack(OverwrittenVersion lost) async {
      pass([a, b]);
      await a.switcher.bringBack(lost);
      final row = await stored(lost.kind, lost.recordId);
      for (final MapEntry(:key, :value) in lost.data.entries) {
        if (key == 'updated_at' || key == 'movements') continue;
        expect(row[key], value, reason: key);
      }
      expect(await waiting(a), {lost.recordId});
      await settle([a, b]);
      expect((await syncedRows(b))['${lost.kind} ${lost.recordId}'], row);
    }

    test('a posted record of a rule deleted since', () async {
      final rule = await a.rules.add(rent());
      await settle([a, b]);
      final ref = MoveRef((await a.db.select(a.db.movements).getSingle()).id);
      final lost = await conflict(
        () => a.moves.replace(ref, expense(910)),
        () => b.moves.replace(ref, expense(920)),
      );
      await a.rules.delete(rule);
      await settle([a, b]);

      await expectBack(lost);

      final row = (await move(b, ref.id))!;
      expect(row.amountKurus, 910);
      expect(row.ruleId, rule);
      expect(row.ruleDate, DateTime(2026, 11, 30));
      expect(row.deletedAt, isNull);
    });

    test('a skipped record of a rule deleted since', () async {
      final rule = await a.rules.add(rent(variable: true));
      await settle([a, b]);
      final id = (await a.db.select(a.db.movements).getSingle()).id;
      final lost = await conflict(
        () => a.rules.skip(id),
        () => b.rules.approve(id, 920),
      );
      await a.rules.delete(rule);
      await settle([a, b]);

      await expectBack(lost);

      expect((await move(b, id))!.status, 'skipped');
    });

    test('not one that waits for a rule deleted since', () async {
      final rule = await a.rules.add(rent(variable: true));
      await settle([a, b]);
      final id = (await a.db.select(a.db.movements).getSingle()).id;
      final lost = await conflict(
        () => a.rules.reopen(id, 910),
        () => b.rules.approve(id, 920),
      );
      expect(lost.data['status'], 'pending');
      await a.rules.delete(rule);
      await settle([a, b]);

      await expectRefused(lost);
    });

    test('an installment of a loan deleted since', () async {
      final loan = await a.debts.addLoan(
        LoanDraft(
          name: 'Kredi',
          installmentKurus: 700,
          totalCount: 12,
          paidCount: 0,
          paymentDay: 30,
          payment: cash,
          todayCounted: false,
        ),
      );
      await settle([a, b]);
      final ref = MoveRef((await a.db.select(a.db.movements).getSingle()).id);
      final lost = await conflict(
        () => a.moves.replace(ref, expense(710)),
        () => b.moves.replace(ref, expense(720)),
      );
      expect(lost.data['loan_id'], loan);
      await a.debts.removeLoan(loan);
      await settle([a, b]);

      await expectBack(lost);
    });

    test('a payment of a debt deleted since', () async {
      final debt = await a.debts.addDebt(personName: 'Ali', totalKurus: 5000);
      DebtPaymentDraft payment(int amount) => DebtPaymentDraft(
        debtId: debt,
        accountId: cashAccountId,
        amountKurus: amount,
        date: DateTime(2026, 11, 30),
      );
      final ref = await a.moves.add(payment(100));
      await settle([a, b]);
      final lost = await conflict(
        () => a.moves.replace(ref, payment(110)),
        () => b.moves.replace(ref, payment(120)),
      );
      await a.debts.removeDebt(debt);
      await settle([a, b]);

      await expectBack(lost);
    });

    /// A version of the only row of [table] that lost, with [changes].
    Future<OverwrittenVersion> version(
      String table,
      Map<String, Object?> changes,
    ) async {
      final row =
          (await a.db.customSelect('SELECT * FROM $table').get()).single.data;
      return OverwrittenVersion(
        id: '1',
        kind: table,
        recordId: row['id']! as String,
        data: {...row, ...changes},
        winner: row,
        lostAt: time,
      );
    }

    test('money set aside for a goal, or moved by a transfer, deleted '
        'since', () async {
      final bank = await a.accounts.add(
        name: 'Hesap',
        bankName: 'Banka',
        balanceKurus: 0,
      );
      final goal = await a.savings.addGoal(name: 'Tatil', targetKurus: 9000);
      await a.savings.setAside(
        GoalRef(goal),
        accountId: cashAccountId,
        amountKurus: 100,
        date: DateTime(2026, 11, 30),
        moveToAccountId: bank,
      );
      await settle([a, b]);
      final lost = await version('set_asides', {'amount_kurus': 110});
      await a.moves.remove(MoveRef(lost.data['transfer_id']! as String));
      await a.savings.deleteGoal(goal);
      await settle([a, b]);

      await expectBack(lost);
    });

    test('a bought item whose expense or purchase is deleted since', () async {
      final card = await a.cards.add(
        name: 'Kart',
        bankName: 'Banka',
        theme: 0,
        limitKurus: 100000,
        debtKurus: 0,
        statementDay: 1,
        dueDay: 10,
      );
      final item = await a.savings.addItem(
        const WishDraft(
          name: 'Kulaklık',
          priceKurus: 1200,
          need: false,
          isGoal: false,
        ),
      );
      for (final (link, draft) in [
        ('movement_id', expense(1200)),
        (
          'purchase_id',
          EntryDraft(
            kind: EntryKind.expense,
            amountKurus: 1200,
            date: DateTime(2026, 11, 30),
            categoryId: market,
            payment: PaymentRef(PaymentKind.card, card),
            installments: 3,
          ),
        ),
      ]) {
        final bought = await a.savings.buy(item, draft);
        await settle([a, b]);
        final lost = await version('wish_items', {'note': 'mavi $link'});
        expect(lost.data[link], bought.id);
        await a.moves.remove(bought);
        await settle([a, b]);

        await expectBack(lost);
      }
    });

    test('not when its account, card or wish is deleted', () async {
      final bank = await a.accounts.add(
        name: 'Hesap',
        bankName: 'Banka',
        balanceKurus: 0,
      );
      final item = await a.savings.addItem(
        const WishDraft(
          name: 'Kulaklık',
          priceKurus: 1200,
          need: false,
          isGoal: true,
        ),
      );
      await spend(a, 100);
      await a.savings.setAside(
        ItemRef(item),
        accountId: cashAccountId,
        amountKurus: 100,
        date: DateTime(2026, 11, 30),
      );
      final onBank = await version('movements', {'account_id': bank});
      final forItem = await version('set_asides', {'amount_kurus': 110});
      await a.accounts.remove(bank);
      await a.savings.deleteItem(item);

      await expectRefused(onBank);
      await expectRefused(forItem);
    });

    test('not when what it points at is not here at all', () async {
      final ref = await spend(a, 100);
      final row = (await a.db.customSelect('SELECT * FROM movements').get())
          .single
          .data;

      await expectRefused(
        OverwrittenVersion(
          id: '1',
          kind: 'movements',
          recordId: ref.id,
          data: {...row, 'account_id': 'gone'},
          winner: row,
          lostAt: time,
        ),
      );
    });

    test('not when its name is taken', () async {
      final pets = await category('Evcil');
      await settle([a, b]);
      final lost = await conflict(
        () => rename(a, pets, 'Kedi'),
        () => rename(b, pets, 'Köpek'),
      );
      await category('Kedi');

      await expectRefused(lost);
    });

    test('a deleted category that comes back has its records again', () async {
      final pets = await category('Evcil');
      final ref = await spend(a, 100, category: pets);
      await settle([a, b]);
      final lost = await conflict(
        () => rename(a, pets, 'Kedi'),
        () => b.categories.delete(pets),
      );
      expect((await move(a, ref.id))!.categoryId, isNot(pets));

      await a.switcher.bringBack(lost);
      await settle([a, b]);

      expect((await move(a, ref.id))!.categoryId, pets);
      expect((await move(b, ref.id))!.categoryId, pets);
    });

    test('a category deleted again lets go of its records', () async {
      final pets = await category('Evcil');
      final ref = await spend(a, 100, category: pets);
      await settle([a, b]);
      final lost = await conflict(
        () => a.categories.delete(pets),
        () => rename(b, pets, 'Kedi'),
      );
      expect((await move(a, ref.id))!.categoryId, pets);

      await a.switcher.bringBack(lost);

      expect((await move(a, ref.id))!.categoryId, seedId('cat-exp-10'));
      expect(await waiting(a), {pets});
      await settle([a, b]);
    });

    test('a rule does not write again what it has passed', () async {
      final rule = await a.db
          .into(a.db.recurringRules)
          .insertReturning(
            RecurringRulesCompanion.insert(
              kind: 'expense',
              name: 'Kira',
              amountKurus: 900,
              isVariable: false,
              frequency: 'monthly',
              dayOfMonth: const Value(5),
              startDate: DateTime(2026, 11, 1),
              endKind: 'never',
              autoPost: true,
              remind: false,
              accountId: Value(cashAccountId),
              categoryId: market,
              generatedThrough: Value(DateTime(2026, 11, 30)),
              createdAt: a.now,
              updatedAt: a.now,
            ),
          );
      final row =
          (await a.db.customSelect('SELECT * FROM recurring_rules').get())
              .single
              .data;

      await a.switcher.bringBack(
        OverwrittenVersion(
          id: '1',
          kind: 'recurring_rules',
          recordId: rule.id,
          data: {...row, 'name': 'Ev', 'generated_through': '2026-10-01'},
          winner: row,
          lostAt: time,
        ),
      );

      final now = await a.db.select(a.db.recurringRules).getSingle();
      expect(now.name, 'Ev');
      expect(now.generatedThrough, DateTime(2026, 11, 30));
    });
  });
}
