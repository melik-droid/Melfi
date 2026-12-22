import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/savings.dart';
import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import 'moves_repo.dart';

/// What the wish item form saves.
class WishDraft {
  const WishDraft({
    required this.name,
    required this.priceKurus,
    required this.need,
    this.link,
    this.note,
    required this.isGoal,
  });

  final String name;
  final int priceKurus;
  final bool need;
  final String? link;
  final String? note;
  final bool isGoal;
}

/// Savings goals, the wish list and the money set aside for them
/// (spec: docs/superpowers/specs/2026-12-18-savings-wishlist-design.md).
/// Set-asides never write a balance; only "Başka hesaba aktar" writes a
/// transfer, and buying writes an expense.
class SavingsRepo {
  SavingsRepo(this.db);

  final AppDatabase db;

  late final _moves = MovesRepo(db);

  Stream<List<SavingsGoal>> watchGoals() =>
      (db.select(db.savingsGoals)
            ..where((g) => g.deletedAt.isNull())
            ..orderBy([
              (g) => OrderingTerm(expression: g.createdAt),
              (g) => OrderingTerm(expression: g.id),
            ]))
          .watch();

  Stream<List<WishItem>> watchItems() =>
      (db.select(db.wishItems)
            ..where((w) => w.deletedAt.isNull())
            ..orderBy([
              (w) => OrderingTerm(expression: w.createdAt),
              (w) => OrderingTerm(expression: w.id),
            ]))
          .watch();

  Stream<List<SetAside>> watchSetAsides() =>
      (db.select(db.setAsides)
            ..where((s) => s.deletedAt.isNull())
            ..orderBy([
              (s) => OrderingTerm(expression: s.date),
              (s) => OrderingTerm(expression: s.createdAt),
              (s) => OrderingTerm(expression: s.id),
            ]))
          .watch();

  Future<String> addGoal({required String name, required int targetKurus}) =>
      db.transaction(() async {
        _positive(targetKurus, 'targetKurus');
        final id = newId();
        final now = db.now();
        await db
            .into(db.savingsGoals)
            .insert(
              SavingsGoalsCompanion.insert(
                id: Value(id),
                name: name,
                targetKurus: targetKurus,
                createdAt: now,
                updatedAt: now,
              ),
            );
        return id;
      });

  Future<void> updateGoal(
    String id, {
    required String name,
    required int targetKurus,
  }) {
    _positive(targetKurus, 'targetKurus');
    return _goal(
      id,
      SavingsGoalsCompanion(name: Value(name), targetKurus: Value(targetKurus)),
    );
  }

  /// Soft delete; its set-asides stop counting with it.
  Future<void> deleteGoal(String id) =>
      _goal(id, SavingsGoalsCompanion(deletedAt: Value(db.now())));

  /// Undo of [deleteGoal].
  Future<void> restoreGoal(String id) =>
      _goal(id, const SavingsGoalsCompanion(deletedAt: Value(null)));

  /// Soft delete; used to undo an add.
  Future<void> deleteItem(String id) =>
      _item(id, WishItemsCompanion(deletedAt: Value(db.now())));

  Future<void> restoreItem(String id) =>
      _item(id, const WishItemsCompanion(deletedAt: Value(null)));

  Future<String> addItem(WishDraft d) => db.transaction(() async {
    _positive(d.priceKurus, 'priceKurus');
    final id = newId();
    final now = db.now();
    await db
        .into(db.wishItems)
        .insert(
          WishItemsCompanion.insert(
            id: Value(id),
            name: d.name,
            priceKurus: d.priceKurus,
            need: d.need,
            link: Value(d.link),
            note: Value(d.note),
            isGoal: d.isGoal,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  });

  /// Throws [StateError] when it would turn [WishDraft.isGoal] off while
  /// money is set aside for the item.
  Future<void> updateItem(String id, WishDraft d) => db.transaction(() async {
    _positive(d.priceKurus, 'priceKurus');
    if (!d.isGoal && savedFor(ItemRef(id), await _rows()) != 0) {
      throw StateError('Money is set aside for $id.');
    }
    await _item(
      id,
      WishItemsCompanion(
        name: Value(d.name),
        priceKurus: Value(d.priceKurus),
        need: Value(d.need),
        link: Value(d.link),
        note: Value(d.note),
        isGoal: Value(d.isGoal),
      ),
    );
  });

  /// Holds [amountKurus] for [t] in [accountId]. With [moveToAccountId] a
  /// real transfer moves it there first, and it is held there.
  ///
  /// Two devices can each take the same money back, leaving the holding below
  /// zero. A second record closes that first, so the new money counts in full.
  Future<String> setAside(
    TargetRef t, {
    required String accountId,
    required int amountKurus,
    required DateTime date,
    String? moveToAccountId,
  }) => db.transaction(() async {
    _positive(amountKurus, 'amountKurus');
    String? transferId;
    if (moveToAccountId != null) {
      final ref = await _moves.add(
        TransferDraft(
          fromId: accountId,
          toId: moveToAccountId,
          amountKurus: amountKurus,
          date: date,
        ),
      );
      transferId = (ref as MoveRef).id;
    }
    final holder = moveToAccountId ?? accountId;
    final sum = await _sum(t, holder);
    if (sum < 0) {
      await _insert(t, accountId: holder, amountKurus: -sum, date: date);
    }
    return _insert(
      t,
      accountId: holder,
      amountKurus: amountKurus,
      date: date,
      transferId: transferId,
    );
  });

  /// Takes money back from [t] in [accountId]; it stays in the account.
  /// Throws [ArgumentError] above what the account holds for [t].
  Future<String> takeBack(
    TargetRef t, {
    required String accountId,
    required int amountKurus,
    required DateTime date,
  }) => db.transaction(() async {
    _positive(amountKurus, 'amountKurus');
    final held = heldIn(t, accountId, await _rows());
    if (amountKurus > held) {
      throw ArgumentError.value(amountKurus, 'amountKurus', 'above $held');
    }
    return _insert(
      t,
      accountId: accountId,
      amountKurus: -amountKurus,
      date: date,
    );
  });

  /// Removes one record (never its transfer). Throws [StateError] when the
  /// account's holding for its goal or item would go below zero.
  Future<void> removeRecord(String id) => db.transaction(() async {
    final row = await (db.select(
      db.setAsides,
    )..where((s) => s.id.equals(id))).getSingle();
    final t = row.goalId != null
        ? GoalRef(row.goalId!) as TargetRef
        : ItemRef(row.wishItemId!);
    final left = await _sum(t, row.accountId) - row.amountKurus;
    if (left < 0) throw StateError('A later take-back depends on $id.');
    await _record(id, SetAsidesCompanion(deletedAt: Value(db.now())));
  });

  /// Undo of a fresh [setAside]: the record goes, and so does the transfer
  /// it made. Unlike [removeRecord] it never refuses: it only takes back what
  /// was just put in, even when another device's take-backs have already left
  /// the holding below zero.
  Future<void> undoSetAside(String id) => db.transaction(() async {
    final row = await (db.select(
      db.setAsides,
    )..where((s) => s.id.equals(id))).getSingle();
    await _record(id, SetAsidesCompanion(deletedAt: Value(db.now())));
    final transfer = row.transferId;
    if (transfer != null) await _moves.remove(MoveRef(transfer));
  });

  /// Undo of [removeRecord] and of a fresh set-aside or take-back.
  Future<void> restoreRecord(String id) =>
      _record(id, const SetAsidesCompanion(deletedAt: Value(null)));

  /// Writes the purchase and moves the item to Alındı, in one transaction.
  Future<EntryRef> buy(String itemId, EntryDraft draft) =>
      db.transaction(() async {
        final added = await _moves.add(draft);
        await _item(
          itemId,
          WishItemsCompanion(
            status: const Value('bought'),
            closedAt: Value(db.now()),
            boughtKurus: Value(draft.amountKurus),
            movementId: Value(added is MoveRef ? added.id : null),
            purchaseId: Value(added is PurchaseRef ? added.id : null),
          ),
        );
        return added;
      });

  Future<void> undoBuy(String itemId, EntryRef added) =>
      db.transaction(() async {
        await _moves.remove(added);
        await _reopen(itemId);
      });

  Future<void> drop(String itemId) => _item(
    itemId,
    WishItemsCompanion(
      status: const Value('dropped'),
      closedAt: Value(db.now()),
    ),
  );

  Future<void> undoDrop(String itemId) => _reopen(itemId);

  Future<void> useGoal(String goalId) => _goal(
    goalId,
    SavingsGoalsCompanion(
      status: const Value('used'),
      closedAt: Value(db.now()),
    ),
  );

  Future<void> undoUse(String goalId) => _goal(
    goalId,
    const SavingsGoalsCompanion(status: Value('active'), closedAt: Value(null)),
  );

  Future<void> _reopen(String itemId) => _item(
    itemId,
    const WishItemsCompanion(
      status: Value('active'),
      closedAt: Value(null),
      boughtKurus: Value(null),
      movementId: Value(null),
      purchaseId: Value(null),
    ),
  );

  Future<List<SetAside>> _rows() =>
      (db.select(db.setAsides)..where((s) => s.deletedAt.isNull())).get();

  /// [heldIn] without its floor: a removal and a set-aside have to see how far
  /// below zero the rows already are.
  Future<int> _sum(TargetRef t, String accountId) async => (await _rows())
      .where((s) => t.matches(s) && s.accountId == accountId)
      .fold<int>(0, (sum, s) => sum + s.amountKurus);

  Future<String> _insert(
    TargetRef t, {
    required String accountId,
    required int amountKurus,
    required DateTime date,
    String? transferId,
  }) async {
    final id = newId();
    final now = db.now();
    await db
        .into(db.setAsides)
        .insert(
          SetAsidesCompanion.insert(
            id: Value(id),
            goalId: Value(t is GoalRef ? t.id : null),
            wishItemId: Value(t is ItemRef ? t.id : null),
            accountId: accountId,
            amountKurus: amountKurus,
            date: date,
            transferId: Value(transferId),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> _goal(String id, SavingsGoalsCompanion values) =>
      (db.update(db.savingsGoals)..where((g) => g.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  Future<void> _item(String id, WishItemsCompanion values) =>
      (db.update(db.wishItems)..where((w) => w.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  Future<void> _record(String id, SetAsidesCompanion values) =>
      (db.update(db.setAsides)..where((s) => s.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  static void _positive(int value, String name) {
    if (value <= 0) throw ArgumentError.value(value, name, 'must be positive');
  }
}

final savingsRepoProvider = Provider<SavingsRepo>(
  (ref) => SavingsRepo(ref.watch(databaseProvider)),
);
