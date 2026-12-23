import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/account_switch.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/data/sync/sync_store.dart';

import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';

/// Two accounts, and the amounts that tell whose a record is: 1xx is [_a]'s,
/// 2xx is [_b]'s, 3xx was typed on a device without an account.
const _a = syncUser, _b = 'other';

/// A device that tells when someone asks who is signed in.
class _Watched extends Device {
  _Watched(super.server);

  void Function()? onLook;

  @override
  String? get user {
    final user = super.user;
    onLook?.call();
    return user;
  }
}

void main() {
  late DateTime time;
  late FakeSyncServer server;

  /// The calls that reached the server, or tried to.
  late List<String> calls;

  void restart() {
    time = DateTime(2026, 11, 30, 10);
    server = FakeSyncServer(clock: () => time);
    calls = [];
    server.before = (call) async => calls.add(call);
  }

  setUp(restart);

  EntryDraft expense(int amount) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: DateTime(2026, 11, 30),
    categoryId: seedId('cat-exp-0'),
    payment: PaymentRef(PaymentKind.account, cashAccountId),
  );

  void pass(List<Device> devices) {
    const minute = Duration(minutes: 1);
    time = time.add(minute);
    for (final device in devices) {
      device.now = device.now.add(minute);
    }
  }

  Future<List<int>> amounts(Device on) async => [
    for (final m in await on.db.select(on.db.movements).get())
      if (m.deletedAt == null) m.amountKurus,
  ]..sort();

  /// What the account of [user] holds, asked behind everybody's back.
  Future<List<int>> held(String user) async {
    final before = server.before;
    server.before = null;
    final page = await server.as(user).pull(schema: 4, after: 0);
    server.before = before;
    return [
      for (final r in page.records)
        if (r.kind == 'movements') r.data['amount_kurus']! as int,
    ]..sort();
  }

  /// The amounts in each automatic backup, the latest first.
  Future<List<List<int>>> backups(Device on) async => [
    for (final backup in await on.backups.watchAll().first)
      [
        for (final row
            in ((jsonDecode(utf8.decode(await on.backups.read(backup.id)))
                        as Map)['tables']
                    as Map)['movements']
                as List)
          (row as Map)['amount_kurus'] as int,
      ]..sort(),
  ];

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

  /// A device signed in as [user] that filled that account with [amount].
  Future<Device> owner(String user, int amount) async {
    final device = Device(server)..user = user;
    await device.moves.add(expense(amount));
    await device.switcher.link(user, keepDevice: true);
    return device;
  }

  /// Another tab of [on] signs in to [_b], takes its records, and the user goes
  /// on there.
  Future<void> otherTab(Device on) async {
    on.user = _b;
    final tab = AccountSwitch(
      db: on.db,
      store: SyncStore(on.db),
      server: server.as(_b),
      backups: on.backups,
      engine: on.newEngine(),
      onReplaced: () async {},
      language: () => 'tr',
    );
    await tab.link(_b, keepDevice: false);
    await on.moves.add(expense(220));
  }

  final signedOut = throwsA(isA<SyncSignedOut>());

  group('linked to one account with the session of another', () {
    late Device phone;

    setUp(() async {
      phone = await owner(_a, 110);
      await owner(_b, 210);
      await phone.moves.add(expense(120));
      calls.clear();
    });

    for (final user in [_b, null]) {
      test('or of ${user ?? 'nobody'}, nothing is asked or sent', () async {
        phone.user = user;
        final before = await everything(phone);
        var changed = false;

        await expectLater(phone.engine.run(), signedOut);
        await expectLater(phone.engine.pull(), signedOut);
        await expectLater(
          phone.switcher.replaceEverything(() async => changed = true),
          signedOut,
        );
        await expectLater(phone.switcher.overwritten(), signedOut);

        expect(calls, isEmpty);
        expect(changed, isFalse);
        expect(await everything(phone), before);

        // What waited goes when the right user is back.
        phone.user = _a;
        await phone.engine.run();
        expect(await held(_a), [110, 120]);
        expect(await held(_b), [210]);
      });
    }

    test('neither side is linked or compared', () async {
      final fresh = Device(server)..user = _b;
      final before = await everything(fresh);
      for (final keepDevice in [true, false]) {
        await expectLater(
          fresh.switcher.link(_a, keepDevice: keepDevice),
          signedOut,
        );
      }
      fresh.user = null;
      await expectLater(fresh.switcher.compare(), signedOut);
      expect(calls, isEmpty);
      expect(await everything(fresh), before);
    });

    test('a comparison with one account links no other', () async {
      final fresh = Device(server)..user = _b;
      final comparison = await fresh.switcher.compare();
      fresh.user = _a;
      await expectLater(
        fresh.switcher.link(_a, keepDevice: false, comparison: comparison),
        signedOut,
      );
      expect(await fresh.store.account(), isNull);
      expect(await amounts(fresh), isEmpty);
    });

    test('an old version is not brought back into another account', () async {
      final web = Device(server);
      await web.switcher.link(_a, keepDevice: false);
      await phone.engine.run();
      await web.engine.run();
      final ref = MoveRef(
        (await web.db.select(web.db.movements).get())
            .firstWhere((m) => m.amountKurus == 110)
            .id,
      );
      pass([phone, web]);
      await phone.moves.replace(ref, expense(111));
      pass([phone, web]);
      await web.moves.replace(ref, expense(112));
      await web.engine.run();
      await phone.engine.run();
      final lost = (await phone.switcher.overwritten()).single;

      await otherTab(phone);

      await expectLater(phone.switcher.bringBack(lost), throwsStateError);
      expect(await amounts(phone), [210, 220]);
    });
  });

  group('while a run is under way', () {
    late Device phone;

    setUp(() async {
      phone = await owner(_a, 110);
      await owner(_b, 210);
      final web = Device(server);
      await web.switcher.link(_a, keepDevice: false);
      await web.moves.add(expense(130));
      await web.engine.run();
      calls.clear();
    });

    test(
      'another tab links another account during a pull: nothing of the first '
      'is written',
      () async {
        server.after = (call) async {
          if (call != 'pull') return;
          server.after = null;
          await otherTab(phone);
        };

        await phone.engine.pull();

        expect(await phone.store.account(), _b);
        expect(await amounts(phone), [210, 220]);
        await phone.engine.run();
        expect(await held(_b), [210, 220]);
        expect(await held(_a), [110, 130]);
      },
    );

    test(
      'and between reading and sending: nothing goes to the wrong one',
      () async {
        await phone.moves.add(expense(120));
        server.before = (call) async {
          calls.add(call);
          if (call != 'push') return;
          server.before = null;
          await otherTab(phone);
        };

        await phone.engine.run();
        expect(calls, ['push']);

        // This tab did not hear of the other's session yet.
        phone.user = _a;
        await expectLater(phone.engine.run(), signedOut);
        expect(await held(_a), [110, 120, 130]);
        expect(await held(_b), [210]);
        phone.user = _b;
        await phone.engine.run();
        expect(await held(_b), [210, 220]);
        expect(await held(_a), [110, 120, 130]);
      },
    );
  });

  group('the session becomes another one', () {
    late Device phone, browser;

    /// Right after the first [call], which was answered.
    void after(String call, Device on, {String? user = _b}) {
      server.after = (name) async {
        if (name != call) return;
        server.after = null;
        on.user = user;
      };
    }

    setUp(() async {
      phone = await owner(_a, 110);
      await owner(_b, 210);
      browser = Device(server);
      calls.clear();
    });

    test('during a pull: what came is not written', () async {
      await browser.switcher.link(_a, keepDevice: false);
      await phone.moves.add(expense(120));
      await phone.engine.run();
      final before = await everything(browser);
      after('pull', browser);

      await expectLater(browser.engine.pull(), signedOut);

      expect(await everything(browser), before);
      browser.user = _a;
      await settle([phone, browser]);
      expect(await amounts(browser), [110, 120]);
    });

    test(
      'during a push: the record goes on waiting, and is stored once',
      () async {
        await phone.moves.add(expense(120));
        after('push', phone);

        await expectLater(phone.engine.run(), signedOut);

        expect(await phone.store.waiting(), hasLength(1));
        phone.user = _a;
        await phone.engine.run();
        expect(await phone.store.waiting(), isEmpty);
        expect(await held(_a), [110, 120]);
        expect(await phone.switcher.overwritten(), isEmpty);
      },
    );

    test('between two pages: they are not one set', () async {
      await phone.db.transaction(() async {
        for (var i = 0; i < 600; i++) {
          await phone.moves.add(expense(120));
        }
      });
      await phone.engine.run();
      // Both accounts are at the same epoch, so the pages do not tell.
      expect(
        (await server.as(_a).pull(schema: 4, after: 0)).epoch,
        (await server.as(_b).pull(schema: 4, after: 0)).epoch,
      );
      final before = await everything(browser);

      after('pull', browser);
      await expectLater(browser.switcher.compare(), signedOut);
      browser.user = _a;
      after('pull', browser);
      await expectLater(
        browser.switcher.link(_a, keepDevice: false),
        signedOut,
      );
      expect(await everything(browser), before);
    });

    for (final user in [_b, null]) {
      test('or ${user ?? 'nobody'}\'s while linking: the device is not linked, '
          'and keeps its records', () async {
        await browser.moves.add(expense(310));
        final before = await everything(browser);

        final comparison = await browser.switcher.compare();
        browser.user = user;
        await expectLater(
          browser.switcher.link(_a, keepDevice: false, comparison: comparison),
          signedOut,
        );
        expect(await everything(browser), before);

        browser.user = _a;
        after('addToReplacement', browser, user: user);
        await expectLater(
          browser.switcher.link(_a, keepDevice: true),
          signedOut,
        );
        // Nothing was replaced, so there is no backup of it either.
        expect(await everything(browser), before);
        expect(await held(_a), [110]);

        browser.user = _a;
        after('commitReplacement', browser, user: user);
        await expectLater(
          browser.switcher.link(_a, keepDevice: true),
          signedOut,
        );
        expect(await browser.store.account(), isNull);
        expect(await amounts(browser), [310]);
        expect(await held(_a), [310]);
        // The account has the new set, so what it had must be kept.
        expect(await backups(browser), [
          [110],
        ]);
      });
    }

    test('after everything was replaced: this device is, too', () async {
      after('commitReplacement', phone, user: null);

      await phone.switcher.replaceEverything(
        () => phone.moves.add(expense(150)),
      );

      expect(await held(_a), [110, 150]);
      expect(await amounts(phone), [110, 150]);
      phone.user = _a;
      await phone.engine.run();
      expect(phone.replaced, 1);
    });
  });

  /// The session, or session and link, change at every moment there is, one
  /// after the other. Never may a record be where it does not belong.
  group('at any moment of', () {
    /// Everything the engine and the switch do with a server.
    final operations =
        <String, ({bool linked, Future<void> Function(Device on) run})>{
          'a run': (linked: true, run: (on) => on.engine.run()),
          'a pull': (linked: true, run: (on) => on.engine.pull()),
          'replacing everything': (
            linked: true,
            run: (on) =>
                on.switcher.replaceEverything(() => on.moves.add(expense(150))),
          ),
          for (final keepDevice in [true, false]) ...{
            'linking, ${keepDevice ? 'the device' : 'the account'} stays': (
              linked: false,
              run: (on) => on.switcher.link(_a, keepDevice: keepDevice),
            ),
            'comparing and linking, '
                '${keepDevice ? 'the device' : 'the account'} stays': (
              linked: false,
              run: (on) async => on.switcher.link(
                _a,
                keepDevice: keepDevice,
                comparison: await on.switcher.compare(),
              ),
            ),
          },
        };

    /// All [amounts] are of one kind, which is among [kinds].
    void expectOnly(List<int> amounts, Set<int> kinds, String reason) {
      final found = {for (final amount in amounts) amount ~/ 100};
      expect(found.length, lessThan(2), reason: '$reason: $amounts');
      expect(kinds, containsAll(found), reason: '$reason: $amounts');
    }

    /// Runs [run] with something happening at the moment [at], counted from 0.
    /// Returns whether it came that far.
    Future<bool> attempt(
      ({bool linked, Future<void> Function(Device on) run}) operation,
      int at, {
      required bool byCall,
      required bool relinks,
      required bool returns,
    }) async {
      restart();
      final phone = await owner(_a, 110);
      final others = await owner(_b, 210);
      final device = _Watched(server);
      if (operation.linked) {
        await device.switcher.link(_a, keepDevice: false);
        await device.moves.add(expense(120));
        // More than one kind, so more than one push.
        await device.accounts.add(name: 'Banka', balanceKurus: 0);
      } else {
        await device.moves.add(expense(310));
      }
      await phone.moves.add(expense(130));
      await phone.engine.run();

      var moments = 0;
      var came = false;
      if (byCall) {
        Future<void> moment(String _) async {
          if (came || moments++ != at) return;
          came = true;
          if (relinks) {
            await otherTab(device);
          } else {
            device.user = _b;
          }
          if (returns) device.user = _a;
        }

        server
          ..before = moment
          ..after = moment;
      } else {
        device.onLook = () {
          if (came || moments++ != at) return;
          came = true;
          // Nothing can come sooner: what follows without waiting is one step.
          scheduleMicrotask(() => device.user = _b);
        };
      }

      try {
        await operation.run(device);
      } on SyncException {
        // Given up.
      } on StateError {
        // The link ended.
      }
      server
        ..before = null
        ..after = null;
      device.onLook = null;

      final linked = await device.store.account();
      final reason = 'moment $at';
      Future<void> check() async {
        expectOnly(await held(_a), {1, 3}, '$reason, first account');
        expectOnly(await held(_b), {2}, '$reason, second account');
        expectOnly(await amounts(device), switch (linked) {
          _a => {1, 3},
          _b => {2},
          _ => {3},
        }, '$reason, device');
        for (final backup in await backups(device)) {
          expectOnly(backup, {1, 3}, '$reason, backup');
        }
      }

      await check();
      // And later, with the session the link is for, nothing is missing.
      if (linked != null) {
        device.user = linked;
        await device.engine.run();
        await check();
        expect(await amounts(device), await held(linked), reason: reason);
      }
      if (operation.linked && linked == _a) {
        expect(await amounts(device), containsAll([110, 120, 130]));
      }
      await others.engine.run();
      expect(await amounts(others), containsAll([210]));
      return came;
    }

    for (final MapEntry(key: name, value: operation) in operations.entries) {
      for (final (what, byCall, relinks, returns) in [
        ('another session', false, false, false),
        ('another session, around a call', true, false, false),
        ('another link', true, true, false),
        ('another link, but this session', true, true, true),
      ]) {
        test('$name: $what', () async {
          var moments = 0;
          while (await attempt(
            operation,
            moments,
            byCall: byCall,
            relinks: relinks,
            returns: returns,
          )) {
            moments++;
          }
          expect(moments, greaterThan(0));
        });
      }
    }
  });

  group('linking with a comparison', () {
    late Device phone, browser;

    setUp(() async {
      phone = await owner(_a, 110);
      browser = Device(server);
      await browser.moves.add(expense(310));
      calls.clear();
    });

    test('reads nothing twice', () async {
      final comparison = await browser.switcher.compare();
      expect(calls, ['pull']);

      await browser.switcher.link(
        _a,
        keepDevice: false,
        comparison: comparison,
      );

      expect(calls, ['pull']);
      expect(await amounts(browser), [110]);
      expect(await backups(browser), [
        [310],
      ]);
      expect(browser.replaced, 1);
      await settle([phone, browser]);
      expect(browser.replaced, 1);
    });

    test('what the account got meanwhile comes with the next run', () async {
      final comparison = await browser.switcher.compare();
      await phone.moves.add(expense(120));
      await phone.engine.run();

      await browser.switcher.link(
        _a,
        keepDevice: false,
        comparison: comparison,
      );
      await browser.engine.run();

      expect(await amounts(browser), [110, 120]);
      expect(browser.replaced, 1);
      await settle([phone, browser]);
    });

    test('an account replaced meanwhile ends with its new set', () async {
      final comparison = await browser.switcher.compare();
      await phone.switcher.replaceEverything(() async {
        await phone.backups.backup.wipe(language: 'tr');
        await phone.moves.add(expense(140));
      });

      await browser.switcher.link(
        _a,
        keepDevice: false,
        comparison: comparison,
      );
      await browser.engine.run();

      expect(await amounts(browser), [140]);
      expect(await backups(browser), contains(equals([310])));
      await settle([phone, browser]);
    });

    test('a record typed meanwhile is in the backup', () async {
      final comparison = await browser.switcher.compare();
      await browser.moves.add(expense(320));

      await browser.switcher.link(
        _a,
        keepDevice: false,
        comparison: comparison,
      );

      expect(await amounts(browser), [110]);
      expect(await backups(browser), [
        [310, 320],
      ]);
    });

    test('the device stays: both sides are read again', () async {
      final comparison = await browser.switcher.compare();
      await browser.moves.add(expense(320));
      await phone.moves.add(expense(120));
      await phone.engine.run();

      await browser.switcher.link(_a, keepDevice: true, comparison: comparison);

      expect(await held(_a), [310, 320]);
      expect(await backups(browser), [
        [110, 120],
      ]);
      await settle([phone, browser]);
    });

    test('an account that was empty then is read again', () async {
      final fresh = Device(server)..user = 'new';
      final comparison = await fresh.switcher.compare();
      await owner('new', 410);

      await fresh.switcher.link(
        'new',
        keepDevice: false,
        comparison: comparison,
      );

      expect(await amounts(fresh), [410]);
    });

    test(
      'another tab linked it meanwhile: its changes go on waiting',
      () async {
        final comparison = await browser.switcher.compare();
        final tab = AccountSwitch(
          db: browser.db,
          store: SyncStore(browser.db),
          server: browser.session,
          backups: browser.backups,
          engine: browser.newEngine(),
          onReplaced: () async {},
          language: () => 'tr',
        );
        await tab.link(_a, keepDevice: false);
        await browser.moves.add(expense(120));

        await browser.switcher.link(
          _a,
          keepDevice: false,
          comparison: comparison,
        );

        expect(await amounts(browser), [110, 120]);
        expect(await browser.store.waiting(), hasLength(1));
        await settle([phone, browser]);
        expect(await held(_a), [110, 120]);
      },
    );

    test('progress says how many there will be', () async {
      await phone.db.transaction(() async {
        for (var i = 0; i < 600; i++) {
          await phone.moves.add(expense(120));
        }
      });
      await phone.engine.run();
      final all = (await server.as(_a).pull(schema: 4, after: 0)).total;
      final seen = <(int, int?)>[];

      await browser.switcher.compare(
        onProgress: (count, total) => seen.add((count, total)),
      );

      expect(all, greaterThan(600));
      expect(seen, [(500, all), (all, all)]);
    });
  });

  group('a new name for the device', () {
    late Device phone, web;

    setUp(() async => [phone, web] = await linkedDevices(server, 2));

    test('what waited still arrives, and so does what comes after', () async {
      final ref = await phone.moves.add(expense(110));
      await phone.engine.run();
      await phone.moves.replace(ref, expense(120));
      final device = await phone.store.device();
      final place = await phone.store.whereAt();
      final entries = await phone.store.waiting();

      await phone.store.renewDevice();

      expect(await phone.store.device(), isNot(device));
      final now = await phone.store.whereAt();
      expect(
        (now.epoch, now.cursor, now.again),
        (place.epoch, place.cursor, place.again),
      );
      expect(await phone.store.waiting(), entries);
      await phone.engine.run();
      expect(await held(_a), [120]);
      await phone.moves.replace(ref, expense(130));
      await settle([phone, web]);
      expect(await amounts(web), [130]);
      expect(await phone.switcher.overwritten(), isEmpty);
    });

    test('changes go on being counted from where they were', () async {
      final ref = await phone.moves.add(expense(110));
      await phone.moves.replace(ref, expense(120));
      final before = (await phone.store.waiting()).single.version;

      await phone.store.renewDevice();
      await phone.moves.replace(ref, expense(130));

      expect((await phone.store.waiting()).single.version, before + 1);
    });

    test('a device without an account gets none', () async {
      final alone = Device(server);
      await alone.store.renewDevice();
      expect(await alone.db.select(alone.db.syncState).get(), isEmpty);
    });

    test('an older change of a copied database loses, and is listed', () async {
      final ref = await phone.moves.add(expense(110));
      await settle([phone, web]);
      final copy = await phone.copy(server);
      // By its count alone, the copy's change would be the later one.
      for (var i = 0; i < 5; i++) {
        await copy.moves.add(expense(101 + i));
      }
      await copy.moves.replace(ref, expense(120));
      pass([phone, web, copy]);
      await phone.moves.replace(ref, expense(130));
      await phone.engine.run();

      await copy.store.renewDevice();
      await settle([copy, phone, web]);

      expect(await amounts(web), [101, 102, 103, 104, 105, 130]);
      final lost = (await phone.switcher.overwritten()).single;
      expect(lost.data['amount_kurus'], 120);
    });

    for (final call in ['push', 'pull']) {
      test('given during a $call: the run is done with the new one', () async {
        await phone.moves.add(expense(110));
        await web.moves.add(expense(120));
        await web.engine.run();
        server.after = (name) async {
          if (name != call) return;
          server.after = null;
          await phone.store.renewDevice();
        };

        expect(await phone.engine.run(), isTrue);

        expect(await phone.store.waiting(), isEmpty);
        expect(await amounts(phone), [110, 120]);
        expect(await phone.switcher.overwritten(), isEmpty);
        await settle([phone, web]);
      });
    }

    test(
      'given while everything is replaced: it is done all the same',
      () async {
        await phone.moves.add(expense(110));
        server.after = (name) async {
          if (name != 'commitReplacement') return;
          server.after = null;
          await phone.store.renewDevice();
        };

        await phone.switcher.replaceEverything(
          () => phone.backups.backup.wipe(language: 'tr'),
        );

        expect(await amounts(phone), isEmpty);
        await settle([phone, web]);
      },
    );
  });
}
