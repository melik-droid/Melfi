import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/savings.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late SavingsRepo repo;
  late String garanti;
  late String enpara;
  var now = DateTime(2026, 12, 18, 10);
  final day = DateTime(2026, 12, 18);
  final electronics = seedId('cat-exp-6');

  setUp(() async {
    now = DateTime(2026, 12, 18, 10);
    db = testDb(clock: () => now);
    repo = SavingsRepo(db);
    final accounts = AccountsRepo(db);
    garanti = await accounts.add(name: 'Garanti', balanceKurus: 4230000);
    enpara = await accounts.add(name: 'Enpara', balanceKurus: 2000000);
  });
  tearDown(() => db.close());

  Future<List<SetAside>> rows() =>
      (db.select(db.setAsides)..where((s) => s.deletedAt.isNull())).get();

  Future<String> washer({bool isGoal = true}) => repo.addItem(
    WishDraft(
      name: 'Çamaşır makinesi',
      priceKurus: 1899900,
      need: true,
      isGoal: isGoal,
    ),
  );

  /// A row as another device would leave it: no check against the holding.
  Future<void> arrived(TargetRef t, int amount) => db
      .into(db.setAsides)
      .insert(
        SetAsidesCompanion.insert(
          goalId: Value(t is GoalRef ? t.id : null),
          wishItemId: Value(t is ItemRef ? t.id : null),
          accountId: garanti,
          amountKurus: amount,
          date: day,
          createdAt: now,
          updatedAt: now,
        ),
      );

  EntryDraft expense(int amount, {PaymentRef? payment, int installments = 1}) =>
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: amount,
        date: day,
        note: 'Çamaşır makinesi',
        categoryId: electronics,
        payment: payment ?? PaymentRef(PaymentKind.account, garanti),
        installments: installments,
      );

  test('setAside without move holds money in the chosen account', () async {
    final item = await washer();
    await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 200000,
      date: day,
    );
    final all = await rows();
    expect(heldIn(ItemRef(item), garanti, all), 200000);
    expect(await db.select(db.movements).get(), isEmpty);
  });

  test('setAside with move writes one transfer and holds money in the target account', () async {
    final item = await washer();
    final id = await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 150000,
      date: day,
      moveToAccountId: enpara,
    );
    final moves = await db.select(db.movements).get();
    expect(moves, hasLength(1));
    expect(moves.single.kind, 'transfer');
    expect(moves.single.accountId, garanti);
    expect(moves.single.toAccountId, enpara);
    final row = (await rows()).singleWhere((s) => s.id == id);
    expect(row.accountId, enpara);
    expect(row.transferId, moves.single.id);
  });

  test('setAside refuses a non-positive amount', () async {
    final item = await washer();
    expect(
      () => repo.setAside(
        ItemRef(item),
        accountId: garanti,
        amountKurus: 0,
        date: day,
      ),
      throwsArgumentError,
    );
  });

  test('takeBack writes a negative row', () async {
    final goal = await repo.addGoal(name: 'Tatil', targetKurus: 3000000);
    await repo.setAside(
      GoalRef(goal),
      accountId: enpara,
      amountKurus: 1200000,
      date: day,
    );
    await repo.takeBack(
      GoalRef(goal),
      accountId: enpara,
      amountKurus: 200000,
      date: day,
    );
    expect(savedFor(GoalRef(goal), await rows()), 1000000);
    expect(await db.select(db.movements).get(), isEmpty);
  });

  test('takeBack above held throws and writes nothing', () async {
    final goal = await repo.addGoal(name: 'Tatil', targetKurus: 3000000);
    await repo.setAside(
      GoalRef(goal),
      accountId: enpara,
      amountKurus: 100000,
      date: day,
    );
    await expectLater(
      repo.takeBack(
        GoalRef(goal),
        accountId: enpara,
        amountKurus: 100001,
        date: day,
      ),
      throwsArgumentError,
    );
    await expectLater(
      repo.takeBack(
        GoalRef(goal),
        accountId: garanti,
        amountKurus: 1,
        date: day,
      ),
      throwsArgumentError,
    );
    expect(await rows(), hasLength(1));
  });

  test('removeRecord that would leave a negative holding throws', () async {
    final item = await washer();
    final first = await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 200000,
      date: day,
    );
    await repo.takeBack(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 150000,
      date: day,
    );
    await expectLater(repo.removeRecord(first), throwsStateError);
    expect(await rows(), hasLength(2));
  });

  test('a set-aside after a double take-back counts in full', () async {
    final item = ItemRef(await washer());
    for (final amount in [500, -500, -500]) {
      await arrived(item, amount);
    }
    final id = await repo.setAside(
      item,
      accountId: garanti,
      amountKurus: 300,
      date: day,
    );
    expect(heldIn(item, garanti, await rows()), 300);
    await repo.undoSetAside(id);
    expect(heldIn(item, garanti, await rows()), 0);
  });

  test('a moved set-aside closes the hole in the target account', () async {
    final item = ItemRef(await washer());
    for (final amount in [500, -500, -500]) {
      await arrived(item, amount);
    }
    await repo.setAside(
      item,
      accountId: enpara,
      amountKurus: 300,
      date: day,
      moveToAccountId: garanti,
    );
    expect(heldIn(item, garanti, await rows()), 300);
    expect(heldIn(item, enpara, await rows()), 0);
    expect(savedFor(item, await rows()), 300);
  });

  test('undoing a set-aside below zero does not throw', () async {
    final item = ItemRef(await washer());
    final first = await repo.setAside(
      item,
      accountId: garanti,
      amountKurus: 300,
      date: day,
    );
    await arrived(item, -300);
    await arrived(item, -300);
    await repo.undoSetAside(first);
    expect((await rows()).map((s) => s.amountKurus), [-300, -300]);
  });

  test('removeRecord and restoreRecord', () async {
    final item = await washer();
    final id = await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 200000,
      date: day,
    );
    await repo.removeRecord(id);
    expect(await rows(), isEmpty);
    await repo.restoreRecord(id);
    expect(await rows(), hasLength(1));
  });

  test('removeRecord of a moved set-aside keeps the transfer', () async {
    final item = await washer();
    final id = await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 150000,
      date: day,
      moveToAccountId: enpara,
    );
    await repo.removeRecord(id);
    final moves = await (db.select(
      db.movements,
    )..where((m) => m.deletedAt.isNull())).get();
    expect(moves.single.kind, 'transfer');
  });

  test(
    'buy writes the expense and marks the item bought in one transaction',
    () async {
      final item = await washer();
      await repo.setAside(
        ItemRef(item),
        accountId: garanti,
        amountKurus: 600000,
        date: day,
      );
      final added = await repo.buy(item, expense(1850000));
      expect(added, isA<MoveRef>());
      final row = await (db.select(
        db.wishItems,
      )..where((w) => w.id.equals(item))).getSingle();
      expect(row.status, 'bought');
      expect(row.boughtKurus, 1850000);
      expect(row.movementId, (added as MoveRef).id);
      expect(row.purchaseId, isNull);
      expect(row.closedAt, now);
      final move = await db.select(db.movements).getSingle();
      expect(move.kind, 'expense');
      expect(move.amountKurus, 1850000);
    },
  );

  test('buy with installments on a card links the purchase', () async {
    final card = await CardsRepo(db).add(
      name: 'Kart',
      bankName: 'Banka',
      last4: '4821',
      theme: 0,
      limitKurus: 5000000,
      debtKurus: 0,
      statementDay: 24,
      dueDay: 4,
    );
    final item = await washer();
    final added = await repo.buy(
      item,
      expense(
        1899900,
        payment: PaymentRef(PaymentKind.card, card),
        installments: 6,
      ),
    );
    final row = await (db.select(
      db.wishItems,
    )..where((w) => w.id.equals(item))).getSingle();
    expect(row.purchaseId, (added as PurchaseRef).id);
    expect(row.movementId, isNull);
  });

  test('undoBuy removes the expense and makes the item active again', () async {
    final item = await washer();
    final added = await repo.buy(item, expense(1899900));
    await repo.undoBuy(item, added);
    final row = await (db.select(
      db.wishItems,
    )..where((w) => w.id.equals(item))).getSingle();
    expect(row.status, 'active');
    expect(row.boughtKurus, isNull);
    expect(row.movementId, isNull);
    expect(row.closedAt, isNull);
    final live = await (db.select(
      db.movements,
    )..where((m) => m.deletedAt.isNull())).get();
    expect(live, isEmpty);
  });

  test('drop and useGoal release set-asides', () async {
    final item = await washer();
    final goal = await repo.addGoal(name: 'Tatil', targetKurus: 3000000);
    await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 340000,
      date: day,
    );
    await repo.setAside(
      GoalRef(goal),
      accountId: enpara,
      amountKurus: 1200000,
      date: day,
    );
    await repo.drop(item);
    await repo.useGoal(goal);
    final items = await db.select(db.wishItems).get();
    final goals = await db.select(db.savingsGoals).get();
    expect(items.single.status, 'dropped');
    expect(goals.single.status, 'used');
    final active = {
      for (final i in items)
        if (i.status == 'active') i.id,
      for (final g in goals)
        if (g.status == 'active') g.id,
    };
    expect(reservedByAccount(await rows(), active), isEmpty);
    await repo.undoDrop(item);
    await repo.undoUse(goal);
    expect((await db.select(db.wishItems).getSingle()).status, 'active');
    expect((await db.select(db.savingsGoals).getSingle()).status, 'active');
  });

  test('updateItem refuses turning isGoal off while money is held', () async {
    final item = await washer();
    await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 100,
      date: day,
    );
    const off = WishDraft(
      name: 'Çamaşır makinesi',
      priceKurus: 1899900,
      need: true,
      isGoal: false,
    );
    await expectLater(repo.updateItem(item, off), throwsStateError);
  });

  test('updateGoal and deleteGoal', () async {
    final goal = await repo.addGoal(name: 'Tatil', targetKurus: 3000000);
    await repo.updateGoal(goal, name: 'Yaz tatili', targetKurus: 3500000);
    var row = await db.select(db.savingsGoals).getSingle();
    expect(row.name, 'Yaz tatili');
    expect(row.targetKurus, 3500000);
    await repo.deleteGoal(goal);
    row = await db.select(db.savingsGoals).getSingle();
    expect(row.deletedAt, now);
  });

  test('deleteItem soft deletes and restoreItem brings it back', () async {
    final item = await washer();
    await repo.deleteItem(item);
    expect((await db.select(db.wishItems).getSingle()).deletedAt, now);
    await repo.restoreItem(item);
    expect((await db.select(db.wishItems).getSingle()).deletedAt, isNull);
  });

  test('restoreGoal undoes deleteGoal', () async {
    final goal = await repo.addGoal(name: 'Tatil', targetKurus: 3000000);
    await repo.deleteGoal(goal);
    await repo.restoreGoal(goal);
    expect((await db.select(db.savingsGoals).getSingle()).deletedAt, isNull);
  });

  test('undoSetAside also removes the transfer it made', () async {
    final item = await washer();
    final id = await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 150000,
      date: day,
      moveToAccountId: enpara,
    );
    await repo.undoSetAside(id);
    expect(await rows(), isEmpty);
    final live = await (db.select(
      db.movements,
    )..where((m) => m.deletedAt.isNull())).get();
    expect(live, isEmpty);
  });

  test('a set-aside keeps its transfer after an edit', () async {
    final item = await washer();
    final id = await repo.setAside(
      ItemRef(item),
      accountId: garanti,
      amountKurus: 150000,
      date: day,
      moveToAccountId: enpara,
    );
    final record = (await rows()).singleWhere((s) => s.id == id);
    final transferId = record.transferId!;
    await MovesRepo(db).replace(
      MoveRef(transferId),
      TransferDraft(
        fromId: garanti,
        toId: enpara,
        amountKurus: 200000,
        date: day,
      ),
    );
    final transfer = await (db.select(
      db.movements,
    )..where((m) => m.id.equals(transferId))).getSingle();
    expect(transfer.deletedAt, isNull);
    expect(transfer.amountKurus, 200000);
  });

  test('a bought item keeps its expense after an edit', () async {
    final item = await washer();
    await repo.buy(item, expense(1850000));
    final wish = await (db.select(
      db.wishItems,
    )..where((w) => w.id.equals(item))).getSingle();
    final movementId = wish.movementId!;
    await MovesRepo(db).replace(MoveRef(movementId), expense(1900000));
    final move = await (db.select(
      db.movements,
    )..where((m) => m.id.equals(movementId))).getSingle();
    expect(move.deletedAt, isNull);
    expect(move.amountKurus, 1900000);
  });
}
