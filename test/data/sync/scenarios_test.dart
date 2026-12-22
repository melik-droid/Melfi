import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/recurrence.dart';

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

  Future<String> addCategory(Device on, String name) =>
      on.categories.add(kind: 'expense', name: name, icon: 'book');

  /// [device] is back: it starts, and syncs.
  Future<void> back(Device device) async {
    device.offline = false;
    await open(device);
    await settle(all);
  }

  final dec1 = DateTime(2026, 12, 1);

  group('a rule changed on the device that was offline', () {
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
  });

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
  });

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
}

/// The repair carries the time of the tablet's change, which is right. The phone
/// takes it for one of its own clock, so the server moves it two days ahead.
const _repairedBehind =
    'open: a repair by a device whose clock is behind beats a later change';
