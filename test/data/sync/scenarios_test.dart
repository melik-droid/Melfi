import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/domain/savings.dart';

import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';

/// Days in the life of an account, told from the rules for conflicts in the
/// sync design. Each says which record a person expects to find, on every
/// device.
void main() {
  late DateTime time;
  late FakeSyncServer server;
  late List<Device> all;
  late Device phone, web, tablet;

  setUp(() async {
    time = DateTime(2026, 11, 30, 10);
    server = FakeSyncServer(clock: () => time);
    all = await linkedDevices(server, 3);
    [phone, web, tablet] = all;
  });

  final market = seedId('cat-exp-0');
  final other = seedId('cat-exp-10');
  final cash = PaymentRef(PaymentKind.account, cashAccountId);

  /// Time goes by for everyone.
  void pass([Duration by = const Duration(minutes: 5)]) {
    time = time.add(by);
    for (final device in all) {
      device.now = device.now.add(by);
    }
  }

  /// The morning of [month]/[day]; January and later are in 2027.
  void goTo(int month, int day) =>
      pass(DateTime(month < 11 ? 2027 : 2026, month, day, 10).difference(time));

  /// The app starts, or comes back: pull if possible, then generate.
  Future<void> open(Device on) async {
    if (!on.offline) await on.engine.pull();
    await on.rules.generate(on.now);
  }

  EntryDraft expense(int amount, {String? category}) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: time,
    categoryId: category ?? market,
    payment: cash,
  );

  Future<EntryRef> spend(Device on, int amount, {String? category}) =>
      on.moves.add(expense(amount, category: category));

  RuleDraft rent(int day, {int amount = 900000, bool auto = true}) => RuleDraft(
    kind: 'expense',
    name: 'Kira',
    amountKurus: amount,
    isVariable: false,
    schedule: Schedule(
      frequency: Frequency.monthly,
      dayOfMonth: day,
      startDate: time,
    ),
    autoPost: auto,
    payment: cash,
    categoryId: market,
  );

  Future<Movement?> move(Device on, String id) => (on.db.select(
    on.db.movements,
  )..where((m) => m.id.equals(id))).getSingleOrNull();

  Future<RecurringRule> rule(Device on, String id) => (on.db.select(
    on.db.recurringRules,
  )..where((r) => r.id.equals(id))).getSingle();

  Future<Category> category(Device on, String id) => (on.db.select(
    on.db.categories,
  )..where((c) => c.id.equals(id))).getSingle();

  /// What every device lists: day, amount and state of each live movement.
  Future<void> expectLedger(List<String> lines) async {
    for (final (i, device) in all.indexed) {
      final rows =
          await (device.db.select(device.db.movements)
                ..where((m) => m.deletedAt.isNull())
                ..orderBy([
                  (m) => OrderingTerm(expression: m.date),
                  (m) => OrderingTerm(expression: m.amountKurus),
                ]))
              .get();
      expect(
        [
          for (final m in rows)
            '${m.date.day}.${m.date.month} ${m.amountKurus}'
                '${m.status == 'posted' ? '' : ' ${m.status}'}',
        ],
        lines,
        reason: 'device $i',
      );
    }
  }

  /// The amounts of the versions that lost, oldest first.
  Future<List<Object?>> overwritten() async => [
    for (final lost in await phone.session.overwritten())
      lost.data['amount_kurus'] ?? lost.data['total_kurus'],
  ];

  Future<String> card() => phone.cards.add(
    name: 'Maximum',
    bankName: 'Banka',
    theme: 0,
    limitKurus: 5000000,
    debtKurus: 0,
    statementDay: 25,
    dueDay: 5,
  );

  EntryDraft inParts(String card, int count, int amount) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: DateTime(2026, 11, 30),
    categoryId: market,
    payment: PaymentRef(PaymentKind.card, card),
    installments: count,
  );

  Future<String> addCategory(Device on, String name) =>
      on.categories.add(kind: 'expense', name: name, icon: 'book');

  /// [device] is back: it starts, and syncs.
  Future<void> back(Device device) async {
    device.offline = false;
    await open(device);
    await settle(all);
  }

  final dec1 = DateTime(2026, 12, 1);

  group('one rule, several devices', () {
    test('all offline on the day: one rent', () async {
      final id = await phone.rules.add(rent(1));
      await settle(all);
      goTo(12, 1);
      for (final device in all) {
        await device.rules.generate(device.now);
      }

      await settle(all);

      await expectLedger(['1.12 900000']);
      expect((await move(web, ruleRecordId(id, dec1)))!.generated, isTrue);
      expect(await overwritten(), isEmpty);
    });

    test('confirmed on one with another amount: that one lives', () async {
      final id = await phone.rules.add(rent(1, auto: false));
      await settle(all);
      goTo(12, 1);
      for (final device in all) {
        await device.rules.generate(device.now);
      }
      pass();
      await web.rules.approve(ruleRecordId(id, dec1), 950000);
      pass();
      // Written last, but by the app.
      await phone.engine.run();

      await settle(all);

      await expectLedger(['1.12 950000']);
      expect(await overwritten(), isEmpty);
    });

    test('a rent the user deleted is not written again by a device that was '
        'offline', () async {
      final id = await phone.rules.add(rent(1));
      await settle(all);
      tablet.offline = true;
      goTo(12, 1);
      await open(phone);
      pass();
      await phone.moves.remove(MoveRef(ruleRecordId(id, dec1)));
      await phone.engine.run();
      pass();
      await tablet.rules.generate(tablet.now);

      await back(tablet);

      await expectLedger([]);
    });
  });

  group('a rule changed while another device was offline for 40 days and wrote '
      'its records', () {
    /// A rent on the 5th; [change] is made on the phone on 10 December, or on
    /// [day]. The tablet comes back on 9 January.
    Future<String> forty(
      Future<Object?> Function(String id) change, {
      int day = 10,
    }) async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      tablet.offline = true;
      while (time.isBefore(DateTime(2027, 1, 9))) {
        pass(const Duration(days: 1));
        for (final device in all) {
          await open(device);
        }
        if (time.month == 12 && time.day == day) await change(id);
        await phone.engine.run();
      }
      final wrote = await tablet.moves.watchAll().first;
      expect(wrote.map((m) => m.date.month), [12, 1]);
      await back(tablet);
      return id;
    }

    test('deleted: what was due before stays, nothing after', () async {
      await forty((id) => phone.rules.delete(id));
      await expectLedger(['5.12 900000']);
    });

    test('paused: what was due before stays, nothing after', () async {
      final id = await forty((id) => phone.rules.pause(id));
      await expectLedger(['5.12 900000']);

      // Resumed, it does not make up for January.
      goTo(1, 20);
      await tablet.rules.resume(id);
      goTo(2, 5);
      for (final device in all) {
        await open(device);
      }
      await settle(all);
      await expectLedger(['5.12 900000', '5.2 900000']);
    });

    test('moved before the day: only the new day', () async {
      await forty((id) => phone.rules.update(id, rent(12)), day: 2);
      await expectLedger(['12.12 900000']);
      goTo(1, 12);
      for (final device in all) {
        await open(device);
      }
      await settle(all);
      await expectLedger(['12.12 900000', '12.1 900000']);
    });

    test('moved after the day: that month keeps its one rent', () async {
      await forty((id) => phone.rules.update(id, rent(20)));
      await expectLedger(['5.12 900000']);
    });
  });

  group('a date written offline by a rule that another device', () {
    test('has raised since: the new amount', () async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      goTo(12, 1);
      await open(phone);
      await phone.rules.update(id, rent(5, amount: 1200000));
      await phone.engine.run();
      goTo(12, 5);
      // The web did not wait for its pull.
      await web.rules.generate(web.now);
      await web.engine.run();
      await web.rules.generate(web.now);
      await open(phone);

      await settle(all);

      await expectLedger(['5.12 1200000']);
    });

    test('has raised after that date: the old amount, as it was due', () async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      tablet.offline = true;
      goTo(12, 5);
      await open(phone);
      await open(tablet);
      await phone.engine.run();
      goTo(12, 10);
      await phone.rules.update(id, rent(5, amount: 1200000));
      await phone.engine.run();

      await back(tablet);

      await expectLedger(['5.12 900000']);
    });

    test('had paused then, and has resumed since: nothing', () async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      goTo(12, 1);
      await phone.rules.pause(id);
      tablet.offline = true;
      goTo(12, 5);
      await open(tablet);
      goTo(12, 10);
      await phone.rules.resume(id);
      await phone.engine.run();

      await back(tablet);

      await expectLedger([]);
    });

    // Its rule says that the date is written, which nobody else can check.
    final edits = <String, Future<Object?> Function(String id)>{
      'raised': (id) => web.rules.update(id, rent(5, amount: 1300000)),
      'paused': (id) => web.rules.pause(id),
    };

    /// The phone's next run ends before or after its first [call].
    Future<void> cutOff({String? before, String? after}) async {
      Future<void> Function(String) at(String? name) => (call) async {
        if (call == name) throw const SyncOffline();
      };
      server
        ..before = at(before)
        ..after = at(after);
      await expectLater(phone.engine.run(), throwsA(isA<SyncOffline>()));
      server.before = server.after = null;
    }

    final cuts = <String, Future<void> Function()>{
      'then cut off': () => cutOff(before: 'pull'),
      'with the reply lost': () => cutOff(after: 'push'),
    };
    for (final MapEntry(key: how, value: cut) in cuts.entries) {
      for (final MapEntry(key: name, value: edit) in edits.entries) {
        test('has sent, $how, before its own record went and the rule was '
            '$name here: the rent is there', () async {
          final id = await phone.rules.add(rent(5));
          await settle(all);
          goTo(12, 5);
          for (final device in [phone, web]) {
            await device.rules.generate(device.now);
          }
          goTo(12, 10);
          await phone.rules.update(id, rent(5, amount: 1200000));
          await cut();
          await web.engine.run();
          pass();
          await edit(id);
          await web.engine.run();

          await settle(all);

          await expectLedger(['5.12 900000']);
        });
      }
    }

    final early = <String, Future<Object?> Function(String id)>{
      'edited': (id) => phone.rules.update(id, rent(5, amount: 1200000)),
      'paused and resumed': (id) async {
        await phone.rules.pause(id);
        return phone.rules.resume(id);
      },
      'deleted': (id) => phone.rules.delete(id),
    };
    for (final MapEntry(key: name, value: change) in early.entries) {
      test('has $name before it wrote that date itself: the rent is there, '
          'once', () async {
        final id = await phone.rules.add(rent(5));
        await settle(all);
        tablet.offline = true;
        goTo(12, 5);
        await open(tablet);
        goTo(12, 10);
        // It waits for the pull before it writes, and the user is faster.
        await change(id);
        await phone.rules.generate(phone.now);
        await phone.engine.run();

        await back(tablet);

        await expectLedger(['5.12 900000']);
      });
    }

    test('has made and sent with the reply lost, and this one corrected: the '
        'rent is there', () async {
      goTo(12, 5);
      final id = await phone.rules.add(rent(5));
      await cutOff(after: 'push');
      await web.engine.run();
      await web.rules.generate(web.now);
      pass();
      await web.rules.update(id, rent(5, amount: 1300000));
      await web.engine.run();

      await settle(all);

      await expectLedger(['5.12 900000']);
    });

    test('could not send, being too large, until this one was raised: the rent '
        'is there', () async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      goTo(12, 5);
      await phone.rules.generate(phone.now);
      goTo(12, 10);
      final draft = rent(5);
      await phone.rules.update(id, draft.named('K' * 40000));
      await expectLater(phone.engine.run(), throwsA(isA<SyncAccountFull>()));
      await open(web);
      pass();
      await web.rules.update(id, rent(5, amount: 1300000));
      await web.engine.run();
      pass();
      await phone.rules.update(id, rent(5, amount: 1200000));

      await settle(all);

      await expectLedger(['5.12 900000']);
      expect((await rule(tablet, id)).amountKurus, 1200000);
    });

    // The price of the ones above: the phone cannot tell a push that never left
    // from one whose reply was lost. A rent too many is seen, one too few not.
    test('has tried to send, and which was resting here: the rent of the pause '
        'is there', () async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      await web.rules.pause(id);
      goTo(12, 5);
      await phone.rules.generate(phone.now);
      goTo(12, 10);
      await phone.rules.update(id, rent(5, amount: 1200000));
      await cutOff(before: 'push');
      pass();
      await web.rules.resume(id);
      await web.engine.run();

      await settle(all);

      await expectLedger(['5.12 900000']);
      expect((await rule(phone, id)).amountKurus, 900000);
    });

    test('has deleted there: it stays deleted', () async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      tablet.offline = true;
      goTo(12, 5);
      await open(phone);
      await open(tablet);
      await phone.moves.remove(
        MoveRef(ruleRecordId(id, DateTime(2026, 12, 5))),
      );
      pass();
      await phone.rules.update(id, rent(5, amount: 1200000));
      await phone.engine.run();

      await back(tablet);

      await expectLedger([]);
    });
  });

  group('a rule changed on the device that was offline', () {
    for (final others in ['asleep', 'awake']) {
      /// The phone, offline, writes the rent of the 1st; on the 10th its user
      /// makes [change].
      Future<String> tenth(Future<Object?> Function(String id) change) async {
        final id = await phone.rules.add(rent(1));
        await settle(all);
        phone.offline = true;
        while (time.isBefore(DateTime(2026, 12, 10))) {
          pass(const Duration(days: 1));
          await open(phone);
          if (others == 'awake') {
            await open(web);
            await web.engine.run();
          }
        }
        await change(id);
        await back(phone);
        return id;
      }

      test('deleted, the others $others: the rent it wrote lives', () async {
        final id = await tenth((id) => phone.rules.delete(id));
        await expectLedger(['1.12 900000']);
        for (final device in all) {
          expect((await rule(device, id)).deletedAt, isNotNull);
        }
      });

      test('moved to the 5th, the others $others: the rent it wrote lives, and '
          'the next is on the 5th', () async {
        await tenth((id) => phone.rules.update(id, rent(5)));
        for (final device in all) {
          await open(device);
        }
        await settle(all);
        await expectLedger(['1.12 900000']);
        goTo(1, 5);
        for (final device in all) {
          await open(device);
        }
        await settle(all);
        await expectLedger(['1.12 900000', '5.1 900000']);
      });
    }

    test('deleted there, then edited elsewhere: rule and rent live', () async {
      final id = await phone.rules.add(rent(1));
      await settle(all);
      phone.offline = true;
      goTo(12, 1);
      await open(phone);
      goTo(12, 10);
      await phone.rules.delete(id);
      goTo(12, 12);
      await web.rules.update(id, rent(1, amount: 950000));

      await back(phone);

      await expectLedger(['1.12 900000']);
      expect((await rule(phone, id)).deletedAt, isNull);
      expect((await rule(phone, id)).amountKurus, 950000);
    });

    test('moved to the 20th there, while the others wrote the 5th: one rent in '
        'December', () async {
      final id = await phone.rules.add(rent(5));
      await settle(all);
      tablet.offline = true;
      goTo(12, 3);
      await open(tablet);
      await tablet.rules.update(id, rent(20));
      goTo(12, 5);
      await open(phone);
      await phone.engine.run();
      goTo(12, 20);
      await open(tablet);

      await back(tablet);

      await expectLedger(['5.12 900000']);
    });
  });

  group('the record waiting for a deleted rule', () {
    for (final first in ['confirmed', 'deleted']) {
      test(
        'confirmed elsewhere, $first first: the confirmed one lives',
        () async {
          final id = await phone.rules.add(rent(1, auto: false));
          goTo(12, 1);
          await open(phone);
          await settle(all);
          await expectLedger(['1.12 900000 pending']);
          Future<void> confirm() =>
              web.rules.approve(ruleRecordId(id, dec1), 950000);
          pass();
          if (first == 'confirmed') await confirm();
          pass();
          await phone.rules.delete(id);
          pass();
          if (first == 'deleted') await confirm();

          await settle(all);

          await expectLedger(['1.12 950000']);
          expect((await rule(web, id)).deletedAt, isNotNull);
          expect(await overwritten(), isEmpty);
        },
      );
    }

    for (final touched in [false, true]) {
      test(
        'comes back with the rule, though it was dropped before it was sent '
        '(${touched ? 'touched by the user' : 'as the rule wrote it'})',
        () async {
          final id = await phone.rules.add(rent(1, auto: false));
          await settle(all);
          for (final device in all) {
            device.offline = true;
          }
          goTo(12, 1);
          for (final device in all) {
            await device.rules.generate(device.now);
          }
          if (touched) {
            final record = ruleRecordId(id, dec1);
            await tablet.rules.approve(record, 950000);
            pass();
            await tablet.rules.reopen(record, 900000);
          }
          pass();
          await phone.rules.delete(id);
          phone.offline = false;
          await phone.engine.run();
          // The tablet hears of it before it sends its record.
          tablet.offline = false;
          await tablet.engine.pull();
          expect(await tablet.rules.watchPending().first, isEmpty);
          await tablet.engine.run();
          // The web, which did not know, edits the rule: the later change.
          pass();
          await web.rules.update(id, rent(1, amount: 950000, auto: false));

          await back(web);

          await expectLedger(['1.12 900000 pending']);
          expect((await rule(phone, id)).deletedAt, isNull);
        },
      );
    }

    for (final sent in [true, false]) {
      for (final pulled in [true, false]) {
        test('the deletion undone after a sync: it waits again, once '
            '(${sent ? 'sent' : 'not sent'} before, '
            '${pulled ? 'pulled' : 'not pulled'} elsewhere)', () async {
          final id = await phone.rules.add(rent(1, auto: false));
          await settle(all);
          goTo(12, 1);
          await open(phone);
          if (sent) await settle(all);
          pass();
          final removal = await phone.rules.delete(id);
          await phone.engine.run();
          if (pulled) {
            await open(web);
            expect(await web.rules.watchPending().first, isEmpty);
          }
          pass();
          await phone.rules.undoDelete(removal);

          for (final device in all) {
            await open(device);
          }
          await settle(all);

          await expectLedger(['1.12 900000 pending']);
          expect((await rule(web, id)).deletedAt, isNull);
        });
      }
    }
  });

  for (final synced in [true, false]) {
    test('an edit of a rule undone, then made again: its record is there once '
        '(${synced ? 'synced' : 'offline'} in between)', () async {
      final id = await phone.rules.add(rent(10));
      await settle(all);
      Future<void> between() async {
        if (synced) await settle(all);
        pass();
      }

      goTo(12, 5);
      final before = await rule(phone, id);
      final wrote = await phone.rules.update(id, rent(5));
      expect(wrote, [ruleRecordId(id, DateTime(2026, 12, 5))]);
      await between();
      await phone.rules.restore(before, remove: wrote);
      await between();
      if (synced) await expectLedger([]);
      expect(await phone.rules.update(id, rent(5)), wrote);

      await settle(all);

      await expectLedger(['5.12 900000']);
      expect((await move(web, wrote.single))!.ruleId, id);
    });
  }

  group('a category deleted on one device', () {
    /// The phone deletes Kitap while the web, offline, spends 700 in it.
    Future<(String, CategoryRemoval, EntryRef mine, EntryRef theirs)>
    deleted() async {
      final book = await addCategory(phone, 'Kitap');
      final mine = await spend(phone, 500, category: book);
      await settle(all);
      web.offline = true;
      pass();
      final removal = await phone.categories.delete(book);
      await phone.engine.run();
      pass();
      final theirs = await spend(web, 700, category: book);
      web.offline = false;
      await settle(all);
      return (book, removal, mine, theirs);
    }

    test('and used on another: the records live, in "Diğer"', () async {
      final (book, _, mine, theirs) = await deleted();
      await expectLedger(['30.11 500', '30.11 700']);
      for (final device in all) {
        expect((await category(device, book)).deletedAt, isNotNull);
        for (final ref in [mine, theirs]) {
          expect((await move(device, ref.id))!.categoryId, other);
        }
      }
    });

    test('and brought back: all its records are in it again', () async {
      final (book, removal, mine, theirs) = await deleted();
      pass();
      await phone.categories.undoDelete(removal);

      await settle(all);

      await expectLedger(['30.11 500', '30.11 700']);
      for (final device in all) {
        expect((await category(device, book)).deletedAt, isNull);
        for (final ref in [mine, theirs]) {
          expect((await move(device, ref.id))!.categoryId, book);
        }
      }
    });

    test('and its name used on another: brought back, both stay with their '
        'records, this one as "(2)"', () async {
      final mine = await addCategory(phone, 'Kitap');
      final spent = await spend(phone, 500, category: mine);
      await settle(all);
      pass();
      final removal = await phone.categories.delete(mine);
      await settle(all);
      final theirs = await addCategory(web, 'Kitap');
      await settle(all);
      pass();
      await phone.categories.undoDelete(removal);

      await settle(all);

      for (final device in all) {
        expect((await category(device, mine)).name, 'Kitap (2)');
        expect((await category(device, mine)).deletedAt, isNull);
        expect((await category(device, theirs)).name, 'Kitap');
        expect((await move(device, spent.id))!.categoryId, mine);
      }
    });

    test('and brought back after another device heard of it before it sent its '
        'record: that one is in it again too', () async {
      final book = await addCategory(phone, 'Kitap');
      await settle(all);
      web.offline = true;
      final ref = await spend(web, 700, category: book);
      pass();
      final removal = await phone.categories.delete(book);
      await phone.engine.run();
      web.offline = false;
      await web.engine.pull();
      await web.engine.run();
      pass();
      await phone.categories.undoDelete(removal);

      await settle(all);

      expect((await move(phone, ref.id))!.categoryId, book);
    }, skip: _movedBeforeSent);

    test('does not undo an edit made elsewhere before it', () async {
      final book = await addCategory(phone, 'Kitap');
      final ref = await spend(phone, 500, category: book);
      final id = await phone.rules.add(rent(5));
      await phone.rules.update(
        id,
        RuleDraft(
          kind: 'expense',
          name: 'Dergi',
          amountKurus: 100,
          isVariable: false,
          schedule: rent(5).schedule,
          autoPost: true,
          payment: cash,
          categoryId: book,
        ),
      );
      await settle(all);
      pass();
      await web.moves.replace(ref, expense(600, category: book));
      await web.rules.pause(id);
      pass();
      await phone.categories.delete(book);

      await settle(all);

      await expectLedger(['30.11 600']);
      expect((await move(phone, ref.id))!.categoryId, other);
      expect((await rule(phone, id)).pausedAt, isNotNull);
      expect((await rule(phone, id)).categoryId, other);
    });
  });

  test('one category name made on two devices: both stay with their records, '
      'the larger id as "(2)"', () async {
    final ids = [
      await addCategory(phone, 'Kitap'),
      await addCategory(web, 'kitap'),
    ];
    final mine = await spend(phone, 500, category: ids.first);
    final theirs = await spend(web, 700, category: ids.last);

    await settle(all);

    await expectLedger(['30.11 500', '30.11 700']);
    for (final device in all) {
      final names = [for (final id in ids) (await category(device, id)).name];
      expect(
        names,
        ids.first.compareTo(ids.last) < 0
            ? ['Kitap', 'kitap (2)']
            : ['Kitap (2)', 'kitap'],
      );
      expect((await move(device, mine.id))!.categoryId, ids.first);
      expect((await move(device, theirs.id))!.categoryId, ids.last);
    }
  });

  group('one statement entered on two devices', () {
    final cut = DateTime(2026, 11, 25);

    Future<void> expectStatement(int amount) async {
      for (final device in all) {
        final live = await device.statements.watchAll().first;
        expect([for (final s in live) s.amountKurus], [amount]);
      }
    }

    test('the later amount stays, the other can be brought back', () async {
      final id = await card();
      await settle(all);
      pass();
      await web.statements.save(id, cut, 40000);
      pass();
      await phone.statements.save(id, cut, 45000);
      await web.engine.run();

      await settle(all);

      await expectStatement(45000);
      expect(await overwritten(), [40000]);
    });

    for (final later in ['phone', 'web']) {
      test('before their ids were derived, the $later later', () async {
        final id = await card();
        await settle(all);
        for (final (device, name, amount) in [
          if (later == 'phone') (web, 'web', 40000),
          (phone, 'phone', 45000),
          if (later == 'web') (web, 'web', 40000),
        ]) {
          pass();
          await device.db
              .into(device.db.cardStatements)
              .insert(
                CardStatementsCompanion.insert(
                  id: Value('old-$name'),
                  cardId: id,
                  cutDate: cut,
                  amountKurus: amount,
                  createdAt: device.now,
                  updatedAt: device.now,
                ),
              );
        }

        await settle(all);

        await expectStatement(later == 'phone' ? 45000 : 40000);
      });
    }
  });

  for (final later in ['shortened', 'edited']) {
    test('a purchase shortened here and edited there, $later later: that '
        'version, whole', () async {
      final id = await card();
      final ref = await phone.moves.add(inParts(id, 6, 60000));
      await settle(all);
      Future<void> shorten() async {
        pass();
        await phone.moves.replace(ref, inParts(id, 3, 60000));
      }

      if (later == 'edited') await shorten();
      pass();
      await web.moves.replace(ref, inParts(id, 6, 90000));
      if (later == 'shortened') await shorten();

      await settle(all);

      for (final device in all) {
        final parts = await device.moves.watchInstallments().first;
        expect([
          for (final m in parts) m.amountKurus,
        ], later == 'edited' ? List.filled(6, 15000) : List.filled(3, 20000));
      }
      expect(await overwritten(), [later == 'edited' ? 60000 : 90000]);
    });
  }

  group('a rent with the random id of an older version', () {
    /// The phone holds it for 1 December, the web writes its own.
    Future<String> two({required bool auto}) async {
      final id = await phone.rules.add(rent(1, auto: auto));
      await settle(all);
      goTo(12, 1);
      await phone.db
          .into(phone.db.movements)
          .insert(
            MovementsCompanion.insert(
              id: const Value('old'),
              kind: 'expense',
              amountKurus: 800000,
              date: dec1,
              categoryId: Value(market),
              accountId: Value(cashAccountId),
              ruleId: Value(id),
              ruleDate: Value(dec1),
              createdAt: phone.now,
              updatedAt: phone.now,
            ),
          );
      await web.rules.generate(web.now);
      return ruleRecordId(id, dec1);
    }

    test('stays against one the app wrote', () async {
      final derived = await two(auto: true);
      await settle(all);
      await expectLedger(['1.12 800000']);
      expect(await move(web, derived), isNull);
    });

    test('goes when the user confirmed the other later', () async {
      final derived = await two(auto: false);
      pass();
      await web.rules.approve(derived, 950000);

      await settle(all);

      await expectLedger(['1.12 950000']);
      expect((await move(phone, derived))!.ruleDate, dec1);
      expect((await move(phone, 'old'))!.deletedAt, isNotNull);
    });
  });

  for (final days in [2, -2]) {
    test('a clock ${days.abs()} days ${days > 0 ? 'ahead' : 'behind'}: still '
        'the later change wins', () async {
      final ref = await spend(phone, 5000);
      await settle(all);
      tablet.now = tablet.now.add(Duration(days: days));
      pass();
      await tablet.moves.replace(ref, expense(6000).on(tablet.now));
      pass();
      await phone.moves.replace(ref, expense(7000));
      await settle(all);
      expect((await move(tablet, ref.id))!.amountKurus, 7000);
      expect(await overwritten(), [6000]);

      pass();
      await phone.moves.replace(ref, expense(8000));
      pass();
      await tablet.moves.replace(ref, expense(9000).on(tablet.now));
      await settle(all);
      expect((await move(phone, ref.id))!.amountKurus, 9000);
      expect(await overwritten(), [6000, 8000]);
    });
  }

  for (final (wrong, days) in [('renames', 2), ('numbers', -2)]) {
    test('the number a name gets elsewhere does not undo the later name, with '
        'the clock of the device that $wrong it ${days.abs()} days '
        '${days > 0 ? 'ahead' : 'behind'}', () async {
      final roman = await addCategory(tablet, 'Roman');
      await settle(all);
      // The smaller id, so that the tablet's gets the number.
      await phone.db
          .into(phone.db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: const Value('0'),
              name: 'Kitap',
              nameKey: 'kitap',
              kind: 'expense',
              icon: 'book',
              createdAt: phone.now,
              updatedAt: phone.now,
            ),
          );
      final device = wrong == 'renames' ? tablet : phone;
      device.now = device.now.add(Duration(days: days));
      Future<void> rename(String name) async {
        pass();
        await tablet.categories.update(
          roman,
          name: name,
          icon: 'book',
          keywords: const [],
          monthlyLimitKurus: null,
        );
        await tablet.engine.run();
      }

      await rename('Kitap');
      await phone.engine.pull();
      expect((await category(phone, roman)).name, 'Kitap (2)');
      await rename('Hikaye');
      pass();

      await settle(all);

      expect((await category(phone, roman)).name, 'Hikaye');
    }, skip: days < 0 ? _repairedBehind : null);
  }

  for (final later in ['deleted', 'edited']) {
    test('a record deleted here and edited there, $later later', () async {
      final ref = await spend(phone, 5000);
      await settle(all);
      Future<void> edit() async {
        pass();
        await web.moves.replace(ref, expense(6000));
      }

      if (later == 'deleted') await edit();
      pass();
      await phone.moves.remove(ref);
      if (later == 'edited') await edit();

      await settle(all);

      await expectLedger(later == 'edited' ? ['30.11 6000'] : []);
      // The edit, or the record as it was deleted.
      expect(await overwritten(), [later == 'edited' ? 5000 : 6000]);
    });
  }

  test('cards reordered here and a debt corrected there: both hold', () async {
    final ids = [await card(), await card()];
    await settle(all);
    pass();
    await web.cards.correctDebt(ids.first, 123400);
    pass();
    await phone.cards.reorder([ids.last, ids.first]);

    await settle(all);

    for (final device in all) {
      final cards = await device.cards.watchActive().first;
      expect(
        cards.singleWhere((c) => c.id == ids.first).openingDebtKurus,
        123400,
      );
      final order = (await device.db.readSettings())[cardOrderKey];
      expect(parseCardOrder(order), [ids.last, ids.first]);
    }
  });

  test('the same set-aside taken back on two devices: both records stay, and '
      'new money counts in full', () async {
    final goal = GoalRef(
      await phone.savings.addGoal(name: 'Tatil', targetKurus: 100000),
    );
    await phone.savings.setAside(
      goal,
      accountId: cashAccountId,
      amountKurus: 1000,
      date: time,
    );
    await settle(all);
    for (final device in [phone, web]) {
      await device.savings.takeBack(
        goal,
        accountId: cashAccountId,
        amountKurus: 1000,
        date: time,
      );
    }
    await settle(all);
    for (final device in all) {
      final rows = await device.savings.watchSetAsides().first;
      expect(
        rows.map((s) => s.amountKurus),
        unorderedEquals([1000, -1000, -1000]),
      );
      expect(savedFor(goal, rows), 0);
    }

    pass();
    await tablet.savings.setAside(
      goal,
      accountId: cashAccountId,
      amountKurus: 500,
      date: time,
    );
    await settle(all);
    final rows = await phone.savings.watchSetAsides().first;
    expect(savedFor(goal, rows), 500);
  });

  test('two tabs of the web while the phone writes: everything once', () async {
    final tab = web.newEngine();
    final shared = await spend(phone, 1);
    await settle(all);
    final expected = <int>[];
    var amount = 100;

    Future<void> write(Device on) async {
      expected.add(++amount);
      await spend(on, amount);
    }

    // Typed while the calls are under way, though not at every one: a run goes
    // on for as long as there is something to send.
    var calls = 0;
    server.before = (call) async {
      if (++calls % 3 == 0) await write(calls.isEven ? web : phone);
    };
    for (var round = 0; round < 5; round++) {
      pass();
      await web.moves.replace(shared, expense(10 + round));
      await write(web);
      await write(phone);
      await Future.wait([web.engine.run(), tab.run(), phone.engine.run()]);
      pass();
      // Seen by the web before its next edit, so not a conflict.
      await phone.moves.replace(shared, expense(20 + round));
      await Future.wait([tab.run(), phone.engine.run(), web.engine.run()]);
      await Future.wait([tab.run(), web.engine.run()]);
    }
    server.before = null;

    await settle(all);
    await tab.run();
    await expectSame(all);

    await expectLedger([
      for (final amount in [24, ...expected]) '30.11 $amount',
    ]);
    expect(await overwritten(), isEmpty);
  });

  group('a push that arrives after the device gave up on it', () {
    /// The phone's first push is held up; what it carried has changed by the
    /// time it gets there.
    Future<void> late(
      Future<void> Function() first,
      Future<void> Function() then,
    ) async {
      await first();
      server.stalls = (_) => true;
      await expectLater(phone.engine.run(), throwsA(isA<SyncOffline>()));
      server.stalls = null;
      pass(const Duration(seconds: 25));
      await then();
      await phone.engine.run();
      pass(const Duration(seconds: 5));
      server.arrive();
    }

    test('does not undo the edit made since, and is listed', () async {
      final ref = await spend(phone, 5000);
      await settle(all);
      pass();
      await late(
        () => phone.moves.replace(ref, expense(10000)),
        () => phone.moves.replace(ref, expense(12000)),
      );

      await settle(all);

      await expectLedger(['30.11 12000']);
      expect(await overwritten(), [10000]);
    });

    test('does not bring back the record deleted since', () async {
      late final EntryRef ref;
      await late(
        () async => ref = await spend(phone, 5000),
        () => phone.moves.remove(ref),
      );

      await settle(all);

      await expectLedger([]);
      expect((await move(web, ref.id))!.deletedAt, isNotNull);
    });

    test('does not undo a change taken back since', () async {
      final ref = await spend(phone, 5000);
      await settle(all);
      pass();
      await late(
        () => phone.moves.replace(ref, expense(10000)),
        () => phone.moves.replace(ref, expense(5000)),
      );

      await settle(all);

      await expectLedger(['30.11 5000']);
    });

    test('also when the device took the account over since', () async {
      final ref = await spend(phone, 5000);
      for (final amount in [6000, 7000, 8000]) {
        pass();
        await phone.moves.replace(ref, expense(amount));
        await phone.engine.run();
      }
      await late(() => phone.moves.replace(ref, expense(9000)), () async {
        // Drops what waits, and all that was noted. It is in a backup.
        await phone.switcher.link(syncUser, keepDevice: false);
        await phone.moves.replace(ref, expense(12000));
      });

      await settle(all);

      await expectLedger(['30.11 12000']);
      expect(await overwritten(), [9000]);
    });
  });

  test('an old copy of the phone, still to send what the phone has changed '
      'since: the later amount stays', () async {
    final ref = await spend(phone, 5000);
    await settle(all);
    pass();
    await phone.moves.replace(ref, expense(10000));
    final copy = await phone.copy(server);
    pass(const Duration(hours: 9));
    await phone.engine.run();
    await phone.moves.replace(ref, expense(12000));
    await settle(all);
    pass(const Duration(days: 1));
    copy.now = time;

    // It calls itself what the phone does.
    expect(await copy.store.device(), await phone.store.device());
    await copy.engine.run();
    await settle([web, tablet, copy]);

    expect((await move(web, ref.id))!.amountKurus, 12000);
    expect(await overwritten(), [10000]);
  });

  test('two devices make one change, before and after another one: it is the '
      'last, so it wins', () async {
    final ref = await spend(phone, 5000);
    await settle(all);
    pass();
    await phone.moves.replace(ref, expense(6000));
    pass();
    await tablet.moves.replace(ref, expense(7000));
    pass();
    await web.moves.replace(ref, expense(6000));
    await phone.engine.run();
    await web.engine.run();

    await settle(all);

    expect((await move(phone, ref.id))!.amountKurus, 6000);
    expect(await overwritten(), [7000]);
  });

  test('a change made again after another device changed it: it is the last, '
      'so it wins', () async {
    final ref = await spend(phone, 5000);
    await settle(all);
    web.offline = true;
    pass();
    await phone.moves.replace(ref, expense(6000));
    await phone.engine.run();
    await tablet.engine.run();
    pass();
    await tablet.moves.replace(ref, expense(7000));
    pass();
    await web.moves.replace(ref, expense(6000));
    web.offline = false;
    await web.engine.run();

    await settle(all);

    expect((await move(phone, ref.id))!.amountKurus, 6000);
  });

  test(
    'a change made and taken back is the last, so it wins over two others',
    () async {
      final ref = await spend(phone, 5000);
      await settle(all);
      pass();
      await web.moves.replace(ref, expense(7000));
      pass();
      await tablet.moves.replace(ref, expense(8000));
      pass();
      await phone.moves.replace(ref, expense(6000));
      pass();
      await phone.moves.replace(ref, expense(5000));
      await phone.engine.run();
      await web.engine.run();

      await settle(all);

      expect((await move(phone, ref.id))!.amountKurus, 5000);
    },
  );
}

/// The web moves the record to "Diğer" when it hears of the deletion, and then
/// sends it so: what the user chose is not kept anywhere.
const _movedBeforeSent =
    'open: a record moved to "Diğer" before it was sent stays there';

/// The repair carries the time of the tablet's change, which is right. The phone
/// takes it for one of its own clock, so the server moves it two days ahead.
const _repairedBehind =
    'open: a repair by a device whose clock is behind beats a later change';

extension on RuleDraft {
  RuleDraft named(String name) => RuleDraft(
    kind: kind,
    name: name,
    amountKurus: amountKurus,
    isVariable: isVariable,
    schedule: schedule,
    autoPost: autoPost,
    payment: payment,
    categoryId: categoryId,
  );
}

extension on EntryDraft {
  EntryDraft on(DateTime date) => EntryDraft(
    kind: kind,
    amountKurus: amountKurus,
    date: date,
    categoryId: categoryId,
    payment: payment,
  );
}
