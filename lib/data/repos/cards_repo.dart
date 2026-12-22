import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import 'wallet_settings.dart';

/// Credit cards.
class CardsRepo {
  CardsRepo(this.db);

  final AppDatabase db;

  Future<void> _write(String id, CardsCompanion values) =>
      (db.update(db.cards)..where((c) => c.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  SimpleSelectStatement<$CardsTable, CardRow> _active() =>
      db.select(db.cards)
        ..where((c) => c.deletedAt.isNull() & c.archivedAt.isNull());

  /// Cards that are neither archived nor deleted.
  Stream<List<CardRow>> watchActive() => _active().watch();

  /// A new card, placed last, whose debt is [debtKurus] right now.
  Future<String> add({
    required String name,
    required String bankName,
    String? last4,
    required int theme,
    int? pattern,
    required int limitKurus,
    required int debtKurus,
    required int statementDay,
    required int dueDay,
  }) => db.transaction(() async {
    final id = newId();
    final now = db.now();
    final max = db.cards.sortOrder.max();
    final last =
        await (db.selectOnly(db.cards)
              ..addColumns([max])
              ..where(db.cards.deletedAt.isNull()))
            .map((r) => r.read(max))
            .getSingle();
    await db
        .into(db.cards)
        .insert(
          CardsCompanion.insert(
            id: Value(id),
            name: name,
            bankName: bankName,
            last4: Value(last4),
            theme: theme,
            pattern: Value(pattern),
            limitKurus: limitKurus,
            openingDebtKurus: debtKurus,
            openingAt: now,
            statementDay: statementDay,
            dueDay: dueDay,
            sortOrder: Value(last == null ? 0 : last + 1),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  });

  Future<void> update(
    String id, {
    required String name,
    required String bankName,
    String? last4,
    required int theme,
    int? pattern,
    required int limitKurus,
    required int statementDay,
    required int dueDay,
  }) => _write(
    id,
    CardsCompanion(
      name: Value(name),
      bankName: Value(bankName),
      last4: Value(last4),
      theme: Value(theme),
      pattern: Value(pattern),
      limitKurus: Value(limitKurus),
      statementDay: Value(statementDay),
      dueDay: Value(dueDay),
    ),
  );

  /// "Borcu düzelt": the debt is [debtKurus] as of now.
  Future<void> correctDebt(String id, int debtKurus) => _write(
    id,
    CardsCompanion(
      openingDebtKurus: Value(debtKurus),
      openingAt: Value(db.now()),
    ),
  );

  /// Archives the card. If it was the default payment, cash becomes the
  /// default and the old stored value is returned for [restore].
  Future<String?> archive(String id) => db.transaction(() async {
    await _write(id, CardsCompanion(archivedAt: Value(db.now())));
    return releaseDefault(db, PaymentRef(PaymentKind.card, id));
  });

  /// Puts back [snapshot] as it was (undo), and the default payment if given.
  Future<void> restore(CardRow snapshot, {String? defaultPayment}) =>
      db.transaction(() async {
        await db
            .update(db.cards)
            .replace(snapshot.copyWith(updatedAt: db.now()));
        if (defaultPayment != null) {
          await db.setSetting(defaultPaymentKey, defaultPayment);
        }
      });

  /// Soft delete; used to undo an add.
  Future<void> remove(String id) =>
      _write(id, CardsCompanion(deletedAt: Value(db.now())));

  /// Hand order: [ids] top to bottom. Switches the sort to manual.
  Future<void> reorder(List<String> ids) => db.transaction(() async {
    await db.setSetting(cardOrderKey, ids.join(','));
    await setCardSort(db, CardSort.manual);
  });

  /// Puts back what [reorder] changed: the stored [order], none when it is
  /// null, and the sort kind [sort].
  Future<void> restoreOrder(String? order, CardSort sort) =>
      db.transaction(() async {
        if (order == null) {
          await (db.delete(
            db.settings,
          )..where((s) => s.key.equals(cardOrderKey))).go();
        } else {
          await db.setSetting(cardOrderKey, order);
        }
        await setCardSort(db, sort);
      });

  /// "Eklenme sırasına dön".
  Future<void> resetOrder() => db.transaction(() async {
    final rows =
        await (_active()..orderBy([
              (c) => OrderingTerm(expression: c.createdAt),
              (c) => OrderingTerm(expression: c.id),
            ]))
            .get();
    await reorder([for (final r in rows) r.id]);
  });
}

final cardsRepoProvider = Provider<CardsRepo>(
  (ref) => CardsRepo(ref.watch(databaseProvider)),
);
