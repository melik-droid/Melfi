import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';

import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';

/// Days in the life of an account, told from the rules for conflicts in the
/// sync design. Each says which record a person expects to find, on every
/// device.
void main() {
  late DateTime time;
  late FakeSyncServer server;
  late List<Device> all;
  late Device phone, web;

  setUp(() async {
    time = DateTime(2026, 11, 30, 10);
    server = FakeSyncServer(clock: () => time);
    all = await linkedDevices(server, 3);
    [phone, web, _] = all;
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

  EntryDraft expense(int amount, {String? category}) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: time,
    categoryId: category ?? market,
    payment: cash,
  );

  Future<EntryRef> spend(Device on, int amount, {String? category}) =>
      on.moves.add(expense(amount, category: category));

  Future<Movement?> move(Device on, String id) => (on.db.select(
    on.db.movements,
  )..where((m) => m.id.equals(id))).getSingleOrNull();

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
  });
}
