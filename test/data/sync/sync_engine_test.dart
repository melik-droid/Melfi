import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/domain/recurrence.dart';

import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';

void main() {
  late DateTime time;
  late FakeSyncServer server;
  late Device a, b;

  /// The calls that reached the server, or tried to.
  late List<String> calls;

  setUp(() async {
    time = DateTime(2026, 11, 30, 10);
    server = FakeSyncServer(clock: () => time);
    [a, b] = await linkedDevices(server, 2);
    calls = [];
    server.before = (call) async => calls.add(call);
  });

  final market = seedId('cat-exp-0');
  final other = seedId('cat-exp-10');
  final cash = PaymentRef(PaymentKind.account, cashAccountId);

  /// Time goes by for everyone.
  void pass([Duration by = const Duration(minutes: 1)]) {
    time = time.add(by);
    a.now = a.now.add(by);
    b.now = b.now.add(by);
  }

  EntryDraft expense(
    int amount, {
    String? category,
    DateTime? date,
    String? note,
  }) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: date ?? DateTime(2026, 11, 30),
    categoryId: category ?? market,
    payment: cash,
    note: note,
  );

  Future<EntryRef> spend(Device on, int amount, {String? category}) =>
      on.moves.add(expense(amount, category: category));

  Future<Movement?> move(Device on, String id) => (on.db.select(
    on.db.movements,
  )..where((m) => m.id.equals(id))).getSingleOrNull();

  Future<int?> amount(Device on, EntryRef ref) async =>
      (await move(on, ref.id))?.amountKurus;

  Future<Set<String>> waiting(Device on) async => {
    for (final e in await on.store.waiting()) e.recordId,
  };

  Future<SyncEntry?> entry(Device on, String id) => (on.db.select(
    on.db.syncEntries,
  )..where((e) => e.recordId.equals(id))).getSingleOrNull();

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

  Future<List<ServerRecord>> account() async {
    final records = <ServerRecord>[];
    for (var after = 0; ;) {
      final page = await server.as(syncUser).pull(schema: 4, after: after);
      records.addAll(page.records);
      after = page.cursor;
      if (!page.more) return records;
    }
  }

  Future<bool> stored(String id) async =>
      (await account()).any((r) => r.id == id);

  /// Runs [then] in the first call named [call] only.
  Future<void> Function(String) once(
    String call,
    Future<void> Function() then,
  ) {
    var done = false;
    return (name) async {
      if (name != call || done) return;
      done = true;
      await then();
    };
  }

  /// Until nobody has news for the other.
  Future<void> settle() async {
    for (var i = 0; i < 2; i++) {
      await a.engine.run();
      await b.engine.run();
    }
    expect(await waiting(a), isEmpty);
    expect(await waiting(b), isEmpty);
    await expectSame([a, b]);
  }

  /// Replaces the account by [records] under a new epoch, as a third device.
  Future<void> replaceAccount(List<OutgoingRecord> records) async {
    final session = server.as(syncUser);
    final now = await account();
    final page = await session.pull(schema: 4, after: 0);
    final number = await session.startReplacement(
      epoch: page.epoch,
      lastNo: now.last.no,
      schema: 4,
    );
    await session.addToReplacement(
      replacement: number,
      device: 'third',
      now: time,
      firstNo: 1,
      records: records,
    );
    await session.commitReplacement(replacement: number, count: records.length);
  }

  OutgoingRecord outgoing(ServerRecord r) => OutgoingRecord(
    kind: r.kind,
    id: r.id,
    data: r.data,
    changedAt: r.changedAt,
    version: 0,
  );

  group('two devices', () {
    test('a record made on one device appears on the other', () async {
      final ref = await spend(a, 5000);

      expect(await a.engine.run(), isFalse);
      expect(await b.engine.run(), isTrue);

      expect(await amount(b, ref), 5000);
      expect(await b.engine.run(), isFalse);
      await settle();
    });

    test('different records changed offline both survive', () async {
      final one = await spend(a, 5000);
      await settle();
      pass();
      await a.moves.replace(one, expense(6000));
      final two = await spend(b, 700);
      final gone = await spend(b, 800);
      await b.moves.remove(gone);

      await settle();

      expect((await amount(b, one), await amount(a, two)), (6000, 700));
      expect((await move(a, gone.id))!.deletedAt, isNotNull);
      expect(await a.session.overwritten(), isEmpty);
    });

    test('the same record: the later change wins and the other is in the '
        'overwritten list', () async {
      final ref = await spend(a, 5000);
      await settle();
      for (final (first, later, early, late) in [
        (a, b, 6000, 7000),
        (b, a, 8000, 9000),
      ]) {
        pass();
        await first.moves.replace(ref, expense(early));
        pass();
        await later.moves.replace(ref, expense(late));

        await settle();

        expect(await amount(first, ref), late);
        final lost = (await a.session.overwritten()).last;
        expect(lost.recordId, ref.id);
        expect(lost.data['amount_kurus'], early);
        expect(lost.winner['amount_kurus'], late);
      }
      expect(await a.session.overwritten(), hasLength(2));
    });

    test('a purchase travels whole, and shorter', () async {
      final card = await a.cards.add(
        name: 'Maximum',
        bankName: 'Banka',
        theme: 0,
        limitKurus: 5000000,
        debtKurus: 0,
        statementDay: 25,
        dueDay: 5,
      );
      EntryDraft inParts(int count) => EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 60000,
        date: a.now,
        categoryId: market,
        payment: PaymentRef(PaymentKind.card, card),
        installments: count,
      );
      final ref = await a.moves.add(inParts(6));
      await settle();
      expect(await b.moves.watchInstallments().first, hasLength(6));

      pass();
      await b.moves.replace(ref, inParts(3));
      await settle();
      expect(await a.moves.watchInstallments().first, hasLength(3));
    });

    test('a setting travels, and so does its removal', () async {
      await a.db.setSetting(cardOrderKey, 'x,y');
      await a.db.setSetting('theme', 'dark');
      await settle();
      expect((await b.db.readSettings())[cardOrderKey], 'x,y');
      expect((await b.db.readSettings())['theme'], isNull);

      await (a.db.delete(
        a.db.settings,
      )..where((s) => s.key.equals(cardOrderKey))).go();
      await settle();
      expect((await b.db.readSettings())[cardOrderKey], isNull);
    });

    test('more than one push and page holds', () async {
      await a.db.transaction(() async {
        for (var i = 1; i <= 620; i++) {
          await spend(a, i);
        }
      });
      await a.engine.run();
      expect(calls.where((c) => c == 'push'), hasLength(4));
      await settle();
      expect(await b.moves.watchAll().first, hasLength(620));
    });

    test('a push ends at half a megabyte, for slow lines', () async {
      await a.db.transaction(() async {
        // 10 KB each, in letters of two bytes.
        for (var i = 1; i <= 120; i++) {
          await a.moves.add(expense(i, note: 'ş' * 5000));
        }
      });
      await a.engine.run();
      expect(calls.where((c) => c == 'push'), hasLength(3));
      await settle();
      expect(await b.moves.watchAll().first, hasLength(120));
    });

    test(
      'a record above that is not held back: the server refuses it',
      () async {
        await a.moves.add(expense(1, note: 'a' * 600000));
        await expectLater(a.engine.run(), throwsA(isA<SyncAccountFull>()));
        expect(calls, contains('push'));
      },
    );

    test('screens are told of what came in', () async {
      await spend(a, 5000);
      await a.engine.run();
      final amounts = b.moves.watchAll().map((all) => all.length);
      final seen = expectLater(amounts, emitsInOrder([0, 1]));
      await b.engine.run();
      await seen;
    });
  });

  group('changes made meanwhile', () {
    test('an edit during the push stays waiting and goes next time', () async {
      final ref = await spend(a, 5000);
      final first = (await entry(a, ref.id))!;
      (bool, int?)? after;
      final edit = once('push', () async {
        pass();
        await a.moves.replace(ref, expense(6000));
      });
      final look = once('pull', () async {
        final e = (await entry(a, ref.id))!;
        after = (e.waiting, e.serverNo);
      });
      server.before = (call) async {
        await edit(call);
        await look(call);
      };

      await a.engine.run();

      expect(first.serverNo, isNull);
      expect(after!.$1, isTrue);
      expect(after!.$2, isNotNull);
      await settle();
      expect(await amount(b, ref), 6000);
      expect(await a.session.overwritten(), isEmpty);
    });

    test("an edit between the pull's pages and its apply survives", () async {
      final ref = await spend(a, 5000);
      await settle();
      pass();
      await a.moves.replace(ref, expense(6000));
      await a.engine.run();
      server.after = once('pull', () async {
        pass();
        await b.moves.replace(ref, expense(7000));
      });

      await b.engine.pull();
      expect(await amount(b, ref), 7000);
      expect(await waiting(b), {ref.id});

      await settle();
      expect(await amount(a, ref), 7000);
    });

    test('a losing record changed again keeps the change', () async {
      final ref = await spend(a, 5000);
      await settle();
      pass();
      await b.moves.replace(ref, expense(6000));
      pass();
      await a.moves.replace(ref, expense(7000));
      await a.engine.run();
      server.after = once('push', () async {
        pass();
        await b.moves.replace(ref, expense(8000));
        // The reply to the lost push comes only now.
        expect((await entry(b, ref.id))!.version, greaterThan(1));
      });

      await b.engine.run();
      expect(await amount(b, ref), 8000);
      await settle();
      expect(await amount(a, ref), 8000);
    });

    test('a parent made during the push goes before its child', () async {
      await a.accounts.add(name: 'Banka', balanceKurus: 1);
      final ref = await spend(a, 5000);
      late String kitap;
      server.before = once('push', () async {
        kitap = await a.categories.add(
          kind: 'expense',
          name: 'Kitap',
          icon: 'book',
        );
        await a.moves.replace(ref, expense(5000, category: kitap));
      });
      // The push after the one that carries the child does not arrive.
      server.after = (call) async {
        if (call != 'push' || !await _has(server, ref.id)) return;
        a.offline = true;
      };

      await expectLater(a.engine.run(), throwsA(isA<SyncOffline>()));
      server.after = null;

      await b.engine.run();
      expect((await move(b, ref.id))!.categoryId, kitap);
    });
  });

  group('failures', () {
    test('a lost reply changes nothing', () async {
      final ref = await spend(a, 5000);
      server.after = once('push', () async => throw const SyncOffline());

      await expectLater(a.engine.run(), throwsA(isA<SyncOffline>()));
      expect(await waiting(a), {ref.id});
      expect(await stored(ref.id), isTrue);
      final before = (await account()).length;

      await settle();
      expect((await account()).length, before);
      expect(await amount(b, ref), 5000);
      expect(await a.session.overwritten(), isEmpty);
    });

    test('offline: run throws SyncOffline and nothing local changed', () async {
      await spend(a, 5000);
      final before = await everything(a);

      a.offline = true;
      await expectLater(a.engine.run(), throwsA(isA<SyncOffline>()));
      await expectLater(a.engine.pull(), throwsA(isA<SyncOffline>()));
      a.offline = false;
      server.offline = true;
      await expectLater(a.engine.run(), throwsA(isA<SyncOffline>()));
      expect(await everything(a), before);

      server.offline = false;
      await settle();
    });

    test('a break between two pages applies neither', () async {
      await a.db.transaction(() async {
        for (var i = 1; i <= 600; i++) {
          await spend(a, i);
        }
      });
      await a.engine.run();
      final before = await everything(b);
      var pulls = 0;
      server.before = (call) async {
        if (call == 'pull' && ++pulls == 2) throw const SyncOffline();
      };

      await expectLater(b.engine.run(), throwsA(isA<SyncOffline>()));
      expect(await everything(b), before);
      await settle();
    });

    test('what a failed run brought in is told by the next one', () async {
      await spend(a, 5000);
      await a.engine.run();
      await spend(b, 700);
      // Goes out before the pull; this one after it.
      server.after = once('pull', () async {
        await spend(b, 800);
        b.offline = true;
      });
      await expectLater(b.engine.run(), throwsA(isA<SyncOffline>()));
      expect(await b.moves.watchAll().first, hasLength(3));

      b.offline = false;
      expect(await b.engine.run(), isTrue);
      expect(await b.engine.run(), isFalse);
    });

    test('a stopped push leaves no child without a parent', () async {
      final old = await spend(a, 100);
      await settle();
      final fromB = await spend(b, 900);
      await b.engine.run();
      pass();
      final big = await a.categories.add(
        kind: 'expense',
        name: 'Kitap',
        icon: 'book',
        keywords: ['x' * 40000],
      );
      final account = await a.accounts.add(name: 'Banka', balanceKurus: 1);
      final child = await spend(a, 5000, category: big);
      // The server would take this one: it has the record already.
      await a.moves.replace(old, expense(100, category: big));

      await expectLater(a.engine.run(), throwsA(isA<SyncAccountFull>()));

      expect(await stored(account), isTrue);
      expect(await stored(big), isFalse);
      expect(await stored(child.id), isFalse);
      expect(await waiting(a), {big, child.id, old.id});
      // It still pulled, and the other device is fine.
      expect(await amount(a, fromB), 900);
      await b.engine.run();
      expect((await move(b, old.id))!.categoryId, market);

      await a.categories.update(
        big,
        name: 'Kitap',
        icon: 'book',
        keywords: const [],
        monthlyLimitKurus: null,
      );
      await settle();
      expect((await move(b, old.id))!.categoryId, big);
    });

    test('a full account takes changes but nothing new', () async {
      final ref = await spend(a, 5000);
      await settle();
      final records = [for (final r in await account()) outgoing(r)];
      await replaceAccount([
        ...records,
        for (var i = records.length; i < 20000; i++)
          OutgoingRecord(
            kind: 'settings',
            id: 'filler-$i',
            data: const {},
            changedAt: 0,
            version: 0,
          ),
      ]);
      await a.engine.run();
      pass();
      await a.moves.replace(ref, expense(6000));
      final extra = await spend(a, 700);

      await expectLater(a.engine.run(), throwsA(isA<SyncAccountFull>()));

      expect(await waiting(a), {extra.id});
      await b.engine.run();
      expect(await amount(b, ref), 6000);
    });

    test('an entry without its record is dropped', () async {
      final ref = await spend(a, 5000);
      await (a.db.delete(
        a.db.movements,
      )..where((m) => m.id.equals(ref.id))).go();

      await a.engine.run();

      expect(await entry(a, ref.id), isNull);
      expect(calls, isNot(contains('push')));
    });
  });

  group('one at a time', () {
    test('two runs at once are one', () async {
      await spend(a, 5000);
      final both = [a.engine.run(), a.engine.run(), a.engine.pull()];
      await Future.wait(both);
      expect(calls, ['push', 'pull']);

      a.offline = true;
      final failing = [a.engine.run(), a.engine.run()];
      await Future.wait([
        for (final run in failing)
          expectLater(run, throwsA(isA<SyncOffline>())),
      ]);
      a.offline = false;
      await a.engine.run();
    });

    test('a run asked for during a pull still sends', () async {
      final ref = await spend(a, 5000);
      final pull = a.engine.pull();
      final run = a.engine.run();
      await Future.wait([pull, run]);
      expect(await stored(ref.id), isTrue);
    });

    test('a pull sends nothing', () async {
      final ref = await spend(a, 5000);
      final theirs = await spend(b, 700);
      await b.engine.run();

      expect(await a.engine.pull(), isTrue);

      expect(await amount(a, theirs), 700);
      expect(await waiting(a), {ref.id});
      expect(await stored(ref.id), isFalse);
    });

    test('two engines on one database', () async {
      final tab = a.newEngine();
      final mine = [for (var i = 1; i <= 5; i++) await spend(a, i)];
      final theirs = [for (var i = 1; i <= 5; i++) await spend(b, i * 10)];
      await b.engine.run();

      await Future.wait([a.engine.run(), tab.run()]);

      await settle();
      for (final ref in [...mine, ...theirs]) {
        expect(await amount(b, ref), await amount(a, ref));
      }
      expect(await a.moves.watchAll().first, hasLength(10));
      expect(await a.session.overwritten(), isEmpty);
    });

    test('another tab reads past a change while the reply to it is on its '
        'way', () async {
      final ref = await spend(a, 5000);
      await settle();
      pass();
      await a.moves.replace(ref, expense(6000));
      pass();
      await b.moves.replace(ref, expense(7000));
      final tab = a.newEngine();
      server.after = once('push', () async {
        await b.engine.run();
        // It leaves the record alone, which still waits here.
        await tab.pull();
        expect(await amount(a, ref), 6000);
      });

      await a.engine.run();

      expect(await amount(a, ref), 7000);
      expect((await a.store.whereAt()).again, isNull);
      calls.clear();
      await a.engine.run();
      expect(calls, ['pull']);
    });

    test('another tab reads past a second change while the reply that the push '
        'lost to the first is on its way', () async {
      final ref = await spend(a, 5000);
      await settle();
      pass();
      await a.moves.replace(ref, expense(6000));
      pass();
      await b.moves.replace(ref, expense(7000));
      await b.engine.run();
      final tab = a.newEngine();
      server.after = once('push', () async {
        pass();
        await b.moves.replace(ref, expense(8000));
        await b.engine.run();
        await tab.pull();
      });

      await a.engine.run();

      expect(await amount(a, ref), 8000);
      expect((await a.store.whereAt()).again, isNull);
    });

    /// Whether [run] reads the whole account.
    Future<bool> readsAll(Future<Object?> Function() run) async {
      var all = false;
      server.before = (call) async {
        if (call != 'pull') return;
        all |= (await a.store.whereAt()).again != null;
      };
      await run();
      return all;
    }

    test(
      'two tabs that send one change do not read the whole account',
      () async {
        final ref = await spend(a, 5000);
        await settle();
        pass();
        await a.moves.replace(ref, expense(6000));
        final tab = a.newEngine();
        server.after = once('push', tab.run);

        expect(await readsAll(a.engine.run), isFalse);
        expect((await a.store.whereAt()).again, isNull);
        expect(await waiting(a), isEmpty);
      },
    );

    test('nor does one that had read past the winner before', () async {
      final ref = await spend(a, 5000);
      await settle();
      pass();
      await a.moves.replace(ref, expense(6000));
      pass();
      await b.moves.replace(ref, expense(7000));
      await b.engine.run();
      await spend(b, 100);
      await b.engine.run();
      await a.engine.pull();

      expect(await readsAll(a.engine.run), isFalse);
      expect(await amount(a, ref), 7000);
    });

    test('a page read before another tab sent a change', () async {
      final tab = a.newEngine();
      final ref = await spend(a, 5000);
      await settle();
      await a.store.readAgain(true);
      server.after = once('pull', () async {
        pass();
        await a.moves.replace(ref, expense(6000));
        // Sends it; its own pull does not come through.
        server.after = once('push', () async => server.offline = true);
        await expectLater(tab.run(), throwsA(isA<SyncOffline>()));
        server.offline = false;
      });

      await a.engine.pull();

      expect(await waiting(a), isEmpty);
      expect(await amount(a, ref), 6000);
      await settle();
      expect(await amount(b, ref), 6000);
    });

    test('pages of a set another tab has left revive nothing', () async {
      final tab = a.newEngine();
      final set = [for (final r in await account()) outgoing(r)];
      final old = await spend(b, 700);
      await b.engine.run();
      server.after = once('pull', () async {
        await replaceAccount(set);
        await tab.pull();
      });

      await a.engine.pull();

      expect(await amount(a, old), isNull);
      expect(a.replaced, 1);
      await settle();
    });

    test('a push whose reply comes after another tab took over', () async {
      final tab = a.newEngine();
      final ref = await spend(a, 5000);
      await settle();
      pass();
      await a.moves.replace(ref, expense(6000));
      final set = [for (final r in await account()) outgoing(r)];
      server.after = once('push', () async {
        await replaceAccount(set);
        await tab.pull();
      });

      await a.engine.run();

      final numbers = {for (final r in await account()) r.id: r.no};
      expect((await entry(a, ref.id))!.serverNo, numbers[ref.id]);
      pass();
      await b.engine.run();
      await b.moves.replace(ref, expense(7000));
      await settle();
      expect(await amount(a, ref), 7000);
    });
  });

  group('no account', () {
    test('nothing happens', () async {
      final alone = Device(server);
      expect(await alone.engine.run(), isFalse);
      expect(await alone.engine.pull(), isFalse);
      expect(calls, isEmpty);
      expect(await alone.db.select(alone.db.syncState).get(), isEmpty);
    });

    test('one that ends during a run gets nothing written', () async {
      await spend(b, 700);
      await b.engine.run();
      await spend(a, 5000);
      for (final call in ['push', 'pull']) {
        server.after = once(call, a.store.unlink);
        expect(await a.engine.run(), isFalse);
        expect(await a.db.select(a.db.syncState).get(), isEmpty);
        expect(await a.moves.watchAll().first, hasLength(1));
        await a.store.link(syncUser);
      }
    });
  });

  group('a new set', () {
    test('a new epoch saves a backup and takes the new records', () async {
      final shared = await spend(a, 5000);
      await settle();
      final mine = await spend(b, 700);
      await b.db.setSetting('theme', 'dark');
      await b.db.setSetting('budget_notices_sent', 'x');
      await b.db.setSetting(dueWarnDaysKey, '3');
      final third = Device(server);
      final theirs = await spend(third, 900);
      await uploadAll(third);
      pass();

      expect(await b.engine.run(), isTrue);

      expect(b.replaced, 1);
      expect(await waiting(b), isEmpty);
      expect(await move(b, mine.id), isNull);
      expect(await move(b, shared.id), isNull);
      expect(await amount(b, theirs), 900);
      final settings = await b.db.readSettings();
      expect(settings['theme'], 'dark');
      expect(settings['budget_notices_sent'], isNull);
      expect(settings[dueWarnDaysKey], isNull);

      final newest = (await b.backups.watchAll().first).first;
      expect((newest.reason, newest.createdAt), ('account_replaced', b.now));
      final copy = utf8.decode(await b.backups.read(newest.id));
      expect(copy, contains(mine.id));
      expect(copy, contains(shared.id));

      await expectSame([b, third]);
      await settle();
      expect(b.replaced, 1);
    });

    test('one that comes between two pages is taken whole', () async {
      final set = [for (final r in await account()) outgoing(r)];
      await a.db.transaction(() async {
        for (var i = 1; i <= 600; i++) {
          await spend(a, i);
        }
      });
      await a.engine.run();
      server.after = once('pull', () => replaceAccount(set));

      await b.engine.run();

      expect(b.replaced, 1);
      expect(await b.moves.watchAll().first, isEmpty);
      await settle();
    });

    test('one the app cannot work with is refused', () async {
      await spend(b, 700);
      final before = await everything(b);
      final all = await account();
      for (final missing in [cashAccountId, other, seedId('cat-inc-3')]) {
        expect(all.map((r) => r.id), contains(missing));
        await replaceAccount([
          for (final r in all)
            if (r.id != missing) outgoing(r),
        ]);
        await expectLater(b.engine.run(), throwsA(isA<SyncServerFailure>()));
        expect(await everything(b), before);
      }
      expect(b.replaced, 0);
    });

    test('an account without a set does not empty the device', () async {
      final empty = FakeSyncServer(clock: () => time);
      final device = Device(empty);
      final ref = await spend(device, 5000);
      await device.store.link(syncUser);
      await device.store.place(epoch: 3, cursor: 40);
      await device.moves.replace(ref, expense(6000));
      final device0 = await device.store.device();

      await expectLater(device.engine.run(), throwsA(isA<SyncServerFailure>()));

      expect(await amount(device, ref), 6000);
      expect(await waiting(device), {ref.id});
      expect(await device.store.whereAt(), (
        device: device0,
        epoch: 3,
        cursor: 40,
        again: null,
      ));
    });
  });

  group('rules', () {
    Future<String> rent({bool auto = true}) => a.rules.add(
      RuleDraft(
        kind: 'expense',
        name: 'Kira',
        amountKurus: 900000,
        isVariable: false,
        schedule: Schedule(
          frequency: Frequency.monthly,
          dayOfMonth: 1,
          startDate: a.now,
        ),
        autoPost: auto,
        payment: cash,
        categoryId: market,
      ),
    );
    final first = DateTime(2026, 12, 1);

    test('both devices write the same date once', () async {
      final id = await rent();
      await settle();
      pass(const Duration(days: 1));
      await a.rules.generate(a.now);
      await b.rules.generate(b.now);

      await settle();

      final record = (await move(a, ruleRecordId(id, first)))!;
      expect(record.generated, isTrue);
      expect(await a.moves.watchAll().first, hasLength(1));
      expect(await a.session.overwritten(), isEmpty);
    });

    test('a record of a rule deleted elsewhere is never sent', () async {
      final id = await rent();
      await settle();
      pass();
      await a.rules.delete(id);
      await a.engine.run();
      pass(const Duration(days: 1));
      await b.rules.generate(b.now);
      final record = ruleRecordId(id, first);
      expect(await waiting(b), {record});

      await b.engine.run();

      expect(await move(b, record), isNull);
      expect(await stored(record), isFalse);
      await settle();
    });

    test('a generated record waits for a pull that saw it', () async {
      final id = await rent();
      await settle();
      pass(const Duration(days: 1));
      final record = ruleRecordId(id, first);
      // Something to send after the pull, and the rule writes meanwhile.
      late EntryRef spent;
      server.after = once('pull', () async => spent = await spend(a, 700));
      server.before = once('push', () => a.rules.generate(a.now));

      await a.engine.run();

      expect(await stored(spent.id), isTrue);
      expect(await stored(record), isFalse);
      expect(await waiting(a), {record});
      await a.engine.run();
      expect(await stored(record), isTrue);
    });

    test('a confirmed record goes first and wins', () async {
      final id = await rent(auto: false);
      await settle();
      pass(const Duration(days: 1));
      await a.rules.generate(a.now);
      await b.rules.generate(b.now);
      final record = ruleRecordId(id, first);
      await a.engine.run();
      pass();
      await b.rules.approve(record, 950000);

      await settle();

      final row = (await move(a, record))!;
      expect((row.status, row.amountKurus), ('posted', 950000));
      expect(await a.session.overwritten(), isEmpty);
    });
  });

  group('parents', () {
    Future<String> kitap(Device on) =>
        on.categories.add(kind: 'expense', name: 'Kitap', icon: 'book');

    test('a winner whose parent is not here yet', () async {
      final ref = await spend(a, 5000);
      await settle();
      pass();
      await b.moves.replace(ref, expense(6000));
      pass();
      final category = await kitap(a);
      await a.moves.replace(ref, expense(7000, category: category));
      await a.engine.run();

      await b.engine.run();

      final row = (await move(b, ref.id))!;
      expect((row.amountKurus, row.categoryId), (7000, category));
      await settle();
    });

    /// [a] deletes a category, and [b], which did not know, edits it later.
    Future<(EntryRef, String)> returned() async {
      final category = await kitap(a);
      final ref = await spend(a, 5000, category: category);
      await settle();
      pass();
      await a.categories.delete(category);
      await a.engine.run();
      expect((await move(a, ref.id))!.categoryId, other);
      pass();
      await b.categories.update(
        category,
        name: 'Roman',
        icon: 'book',
        keywords: const [],
        monthlyLimitKurus: null,
      );
      await b.engine.run();
      return (ref, category);
    }

    test('a category that comes back brings its records along', () async {
      final (ref, category) = await returned();
      await a.engine.run();
      expect((await move(a, ref.id))!.categoryId, category);
      expect((await a.store.whereAt()).again, isNull);
      await settle();
    });

    test('a break before the second read does not forget it', () async {
      final (ref, category) = await returned();
      server.after = once('pull', () async {
        server.before = (call) async => throw const SyncOffline();
      });
      await expectLater(a.engine.pull(), throwsA(isA<SyncOffline>()));
      expect((await a.store.whereAt()).again, isNotNull);
      server.before = null;

      await a.newEngine().pull();

      expect((await move(a, ref.id))!.categoryId, category);
      expect((await a.store.whereAt()).again, isNull);
      await settle();
    });

    test('records that never fit are refused after one full read', () async {
      final ref = await spend(b, 700);
      await b.engine.run();
      final place = await a.store.whereAt();
      final epoch = place.epoch;
      final row = (await account()).singleWhere((r) => r.id == ref.id).data;
      await server
          .as(syncUser)
          .push(
            epoch: epoch,
            device: 'broken',
            schema: 4,
            now: time,
            records: [
              OutgoingRecord(
                kind: 'movements',
                id: 'm',
                data: {...row, 'id': 'm', 'category_id': 'nowhere'},
                changedAt: 0,
                version: 1,
              ),
            ],
          );
      calls.clear();

      await expectLater(a.engine.pull(), throwsA(isA<SyncServerFailure>()));

      expect(calls, ['pull', 'pull']);
      expect(await amount(a, ref), isNull);
      expect(await a.store.cursor(), place.cursor);
    });
  });

  test('a complete run notes its time', () async {
    pass();
    await a.engine.pull();
    expect(await a.store.lastSync(), isNull);
    await a.engine.run();
    expect(await a.store.lastSync(), a.now);
  });
}

Future<bool> _has(FakeSyncServer server, String id) async {
  final hook = server.after;
  server.after = null;
  final page = await server
      .as(syncUser)
      .pull(schema: 4, after: 0, limit: 30000);
  server.after = hook;
  return page.records.any((r) => r.id == id);
}
