import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../domain/installments.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../db/converters.dart';
import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import 'wallet_settings.dart';

enum EntryKind { expense, income }

/// What the add sheet saves.
sealed class Draft {
  const Draft();
}

/// An expense or an income. An expense on a card with [installments] of 2 or
/// more is an installment purchase.
class EntryDraft extends Draft {
  const EntryDraft({
    required this.kind,
    required this.amountKurus,
    required this.date,
    this.note,
    required this.categoryId,
    required this.payment,
    this.installments = 1,
  });

  final EntryKind kind;
  final int amountKurus;
  final DateTime date;
  final String? note;
  final String categoryId;
  final PaymentRef payment;
  final int installments;
}

/// Money moved from one account to another.
class TransferDraft extends Draft {
  const TransferDraft({
    required this.fromId,
    required this.toId,
    required this.amountKurus,
    required this.date,
  });

  final String fromId;
  final String toId;
  final int amountKurus;
  final DateTime date;
}

/// A payment to a card from an account. It is not an expense.
class CardPaymentDraft extends Draft {
  const CardPaymentDraft({
    required this.accountId,
    required this.cardId,
    required this.amountKurus,
    required this.date,
  });

  final String accountId;
  final String cardId;
  final int amountKurus;
  final DateTime date;
}

/// A payment of a personal debt from an account. It is not an expense.
class DebtPaymentDraft extends Draft {
  const DebtPaymentDraft({
    required this.accountId,
    required this.debtId,
    required this.amountKurus,
    required this.date,
  });

  final String accountId;
  final String debtId;
  final int amountKurus;
  final DateTime date;
}

/// A saved entry: one movement, or an installment purchase with its
/// movements.
@immutable
sealed class EntryRef {
  const EntryRef(this.id);

  final String id;

  String get _prefix;

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType && other is EntryRef && other.id == id;

  @override
  int get hashCode => Object.hash(runtimeType, id);

  @override
  String toString() => '$_prefix:$id';
}

class MoveRef extends EntryRef {
  const MoveRef(super.id);

  @override
  String get _prefix => 'move';
}

class PurchaseRef extends EntryRef {
  const PurchaseRef(super.id);

  @override
  String get _prefix => 'purchase';
}

/// Income, expenses, installment purchases, transfers and payments. An edit replaces
/// the old record with a new one that keeps the old `createdAt`.
class MovesRepo {
  MovesRepo(this.db);

  final AppDatabase db;

  static const _day = DateOnlyConverter();

  Future<EntryRef> add(Draft d) async {
    _check(d);
    return db.transaction(() => _insert(d, db.now()));
  }

  /// Soft deletes [old] and saves [d] in its place, keeping [old]'s
  /// `createdAt` so the opening rule judges it the same way. Throws
  /// [StateError] if [old] is already gone (an undo while it was open), and
  /// [ArgumentError] if a loan installment would stop being a single expense.
  Future<EntryRef> replace(EntryRef old, Draft d) async {
    _check(d);
    return db.transaction(() async {
      final DateTime createdAt;
      final DateTime? deletedAt;
      switch (old) {
        case MoveRef(:final id):
          final row = await (db.select(
            db.movements,
          )..where((m) => m.id.equals(id))).getSingle();
          (createdAt, deletedAt) = (row.createdAt, row.deletedAt);
          final singleExpense =
              d is EntryDraft &&
              d.kind == EntryKind.expense &&
              d.installments == 1;
          if (row.loanId != null && !singleExpense) {
            throw ArgumentError.value(d, 'd', 'a loan installment stays one');
          }
        case PurchaseRef(:final id):
          final row = await (db.select(
            db.installmentPurchases,
          )..where((p) => p.id.equals(id))).getSingle();
          (createdAt, deletedAt) = (row.createdAt, row.deletedAt);
      }
      if (deletedAt != null) throw StateError('$old is already deleted');
      await _setDeleted(old, db.now());
      final added = await _insert(d, createdAt);
      await _moveRuleLink(old, added);
      return added;
    });
  }

  /// Soft deletes the entry; a purchase goes with its installments.
  Future<void> remove(EntryRef r) =>
      db.transaction(() => _setDeleted(r, db.now()));

  /// Undo of [remove].
  Future<void> restore(EntryRef r) =>
      db.transaction(() => _setDeleted(r, null));

  /// Undo of [replace].
  Future<void> undoReplace(EntryRef added, EntryRef old) =>
      db.transaction(() async {
        await _setDeleted(added, db.now());
        await _moveRuleLink(added, old);
        await _setDeleted(old, null);
      });

  /// Hands a recurring record's rule link (and loan) to the row that replaces
  /// it, so the rule keeps one record per date (the unique index covers deleted
  /// rows) and a loan keeps its installment.
  /// Purchases are never written by rules.
  Future<void> _moveRuleLink(EntryRef from, EntryRef to) async {
    if (from is! MoveRef || to is! MoveRef) return;
    final source = await (db.select(
      db.movements,
    )..where((m) => m.id.equals(from.id))).getSingle();
    if (source.ruleId == null) return;
    await (db.update(db.movements)..where((m) => m.id.equals(from.id))).write(
      MovementsCompanion(
        ruleId: const Value(null),
        ruleDate: const Value(null),
        loanId: const Value(null),
        updatedAt: Value(db.now()),
      ),
    );
    await (db.update(db.movements)..where((m) => m.id.equals(to.id))).write(
      MovementsCompanion(
        ruleId: Value(source.ruleId),
        ruleDate: Value(source.ruleDate),
        loanId: Value(source.loanId),
        updatedAt: Value(db.now()),
      ),
    );
  }

  SimpleSelectStatement<$MovementsTable, Movement> _posted() =>
      db.select(db.movements)
        ..where((m) => m.deletedAt.isNull() & m.status.equals('posted'));

  /// Posted movements dated in [m], future ones included (screens apply
  /// `isShown`).
  Stream<List<Movement>> watchMonth(YearMonth m) =>
      (_posted()..where(
            (r) =>
                r.date.isBetweenValues(_day.toSql(m.first), _day.toSql(m.last)),
          ))
          .watch();

  /// Every posted movement.
  Stream<List<Movement>> watchAll() => _posted().watch();

  /// One movement, or null once it is deleted.
  Stream<Movement?> watchMove(String id) => (db.select(
    db.movements,
  )..where((m) => m.id.equals(id) & m.deletedAt.isNull())).watchSingleOrNull();

  /// Every installment of every live purchase.
  Stream<List<Movement>> watchInstallments() => (db.select(
    db.movements,
  )..where((m) => m.purchaseId.isNotNull() & m.deletedAt.isNull())).watch();

  Stream<List<InstallmentPurchase>> watchPurchases() => (db.select(
    db.installmentPurchases,
  )..where((p) => p.deletedAt.isNull())).watch();

  /// Account and card names by id, archived ones included, and the people of
  /// personal debts, removed ones included: their payments stay listed.
  Stream<Map<String, String>> watchNames() => db
      .customSelect(
        'SELECT id, name FROM accounts WHERE deleted_at IS NULL '
        'UNION ALL SELECT id, name FROM cards WHERE deleted_at IS NULL '
        'UNION ALL SELECT id, person_name AS name FROM personal_debts',
        readsFrom: {db.accounts, db.cards, db.personalDebts},
      )
      .watch()
      .map(
        (rows) => {
          for (final r in rows) r.read<String>('id'): r.read<String>('name'),
        },
      );

  /// Gelen and Giden per month, by the shown rule as of [today].
  Stream<Map<YearMonth, MonthTotals>> watchMonthTotals(DateTime today) => db
      .customSelect(
        'SELECT substr(date, 1, 7) AS ym, kind, SUM(amount_kurus) AS total '
        'FROM movements '
        "WHERE deleted_at IS NULL AND status = 'posted' "
        "AND kind IN ('income', 'expense') "
        'AND (date <= ?1 OR (purchase_id IS NOT NULL AND date <= ?2)) '
        'GROUP BY ym, kind',
        variables: [
          Variable.withString(_day.toSql(today)),
          Variable.withString(_day.toSql(YearMonth.of(today).last)),
        ],
        readsFrom: {db.movements},
      )
      .watch()
      .map((rows) {
        final income = <YearMonth, int>{};
        final expense = <YearMonth, int>{};
        for (final r in rows) {
          final ym = r.read<String>('ym');
          final month = YearMonth(
            int.parse(ym.substring(0, 4)),
            int.parse(ym.substring(5, 7)),
          );
          final total = r.read<int>('total');
          (r.read<String>('kind') == 'income' ? income : expense)[month] =
              total;
        }
        return {
          for (final m in {...income.keys, ...expense.keys})
            m: MonthTotals(income: income[m] ?? 0, expense: expense[m] ?? 0),
        };
      });

  /// Throws [ArgumentError] for a draft the app must never save.
  void _check(Draft d) {
    final (amount, date) = switch (d) {
      EntryDraft() => (d.amountKurus, d.date),
      TransferDraft() => (d.amountKurus, d.date),
      CardPaymentDraft() => (d.amountKurus, d.date),
      DebtPaymentDraft() => (d.amountKurus, d.date),
    };
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amountKurus', 'must be positive');
    }
    if (dateOnly(date).isAfter(dateOnly(db.now()))) {
      throw ArgumentError.value(date, 'date', 'is in the future');
    }
    switch (d) {
      case EntryDraft(:final installments, :final kind, :final payment):
        if (installments < 1 || installments > 36) {
          throw ArgumentError.value(
            installments,
            'installments',
            'must be 1–36',
          );
        }
        final onCard = payment.kind == PaymentKind.card;
        if (kind == EntryKind.income && onCard) {
          throw ArgumentError.value(payment, 'payment', 'income to a card');
        }
        if (installments > 1 && !(kind == EntryKind.expense && onCard)) {
          throw ArgumentError.value(
            installments,
            'installments',
            'only for card expenses',
          );
        }
      case TransferDraft(:final fromId, :final toId):
        if (fromId == toId) {
          throw ArgumentError.value(toId, 'toId', 'is the source account');
        }
      case CardPaymentDraft() || DebtPaymentDraft():
        break;
    }
  }

  /// Inside a transaction: writes [d] with [createdAt].
  Future<EntryRef> _insert(Draft d, DateTime createdAt) async {
    final now = db.now();
    switch (d) {
      case TransferDraft():
        final id = newId();
        await db
            .into(db.movements)
            .insert(
              MovementsCompanion.insert(
                id: Value(id),
                kind: 'transfer',
                amountKurus: d.amountKurus,
                date: dateOnly(d.date),
                accountId: Value(d.fromId),
                toAccountId: Value(d.toId),
                createdAt: createdAt,
                updatedAt: now,
              ),
            );
        return MoveRef(id);
      case CardPaymentDraft():
        return _insertPayment(
          createdAt,
          now,
          kind: 'card_payment',
          amountKurus: d.amountKurus,
          date: d.date,
          accountId: d.accountId,
          cardId: d.cardId,
        );
      case DebtPaymentDraft():
        return _insertPayment(
          createdAt,
          now,
          kind: 'debt_payment',
          amountKurus: d.amountKurus,
          date: d.date,
          accountId: d.accountId,
          debtId: d.debtId,
        );
      case EntryDraft(installments: > 1):
        return _insertPurchase(d, createdAt, now);
      case EntryDraft():
        final id = newId();
        final onCard = d.payment.kind == PaymentKind.card;
        await db
            .into(db.movements)
            .insert(
              MovementsCompanion.insert(
                id: Value(id),
                kind: d.kind.name,
                amountKurus: d.amountKurus,
                date: dateOnly(d.date),
                note: Value(_note(d.note)),
                categoryId: Value(d.categoryId),
                accountId: Value(onCard ? null : d.payment.id),
                cardId: Value(onCard ? d.payment.id : null),
                createdAt: createdAt,
                updatedAt: now,
              ),
            );
        return MoveRef(id);
    }
  }

  Future<EntryRef> _insertPayment(
    DateTime createdAt,
    DateTime now, {
    required String kind,
    required int amountKurus,
    required DateTime date,
    required String accountId,
    String? cardId,
    String? debtId,
  }) async {
    final id = newId();
    await db
        .into(db.movements)
        .insert(
          MovementsCompanion.insert(
            id: Value(id),
            kind: kind,
            amountKurus: amountKurus,
            date: dateOnly(date),
            accountId: Value(accountId),
            cardId: Value(cardId),
            personalDebtId: Value(debtId),
            createdAt: createdAt,
            updatedAt: now,
          ),
        );
    return MoveRef(id);
  }

  /// The purchase and its installments, on the cuts of the card's current
  /// statement day.
  Future<EntryRef> _insertPurchase(
    EntryDraft d,
    DateTime createdAt,
    DateTime now,
  ) async {
    final card = await (db.select(
      db.cards,
    )..where((c) => c.id.equals(d.payment.id))).getSingle();
    final date = dateOnly(d.date);
    final note = _note(d.note);
    final amounts = splitInstallments(d.amountKurus, d.installments);
    final cuts = installmentCuts(card.statementDay, date, d.installments);
    final id = newId();
    await db
        .into(db.installmentPurchases)
        .insert(
          InstallmentPurchasesCompanion.insert(
            id: Value(id),
            cardId: card.id,
            categoryId: d.categoryId,
            note: Value(note),
            totalKurus: d.amountKurus,
            installmentCount: d.installments,
            purchaseDate: date,
            createdAt: createdAt,
            updatedAt: now,
          ),
        );
    for (var i = 0; i < d.installments; i++) {
      await db
          .into(db.movements)
          .insert(
            MovementsCompanion.insert(
              kind: 'expense',
              amountKurus: amounts[i],
              date: cuts[i],
              note: Value(note),
              categoryId: Value(d.categoryId),
              cardId: Value(card.id),
              purchaseId: Value(id),
              installmentNo: Value(i + 1),
              createdAt: createdAt,
              updatedAt: now,
            ),
          );
    }
    return PurchaseRef(id);
  }

  /// Inside a transaction: sets `deletedAt` to [at] (null brings it back)
  /// on the entry and, for a purchase, on its installments.
  Future<void> _setDeleted(EntryRef r, DateTime? at) async {
    final now = db.now();
    switch (r) {
      case MoveRef(:final id):
        await (db.update(db.movements)..where((m) => m.id.equals(id))).write(
          MovementsCompanion(deletedAt: Value(at), updatedAt: Value(now)),
        );
      case PurchaseRef(:final id):
        await (db.update(
          db.installmentPurchases,
        )..where((p) => p.id.equals(id))).write(
          InstallmentPurchasesCompanion(
            deletedAt: Value(at),
            updatedAt: Value(now),
          ),
        );
        await (db.update(
          db.movements,
        )..where((m) => m.purchaseId.equals(id))).write(
          MovementsCompanion(deletedAt: Value(at), updatedAt: Value(now)),
        );
    }
  }
}

/// Trimmed; blank is null.
String? _note(String? note) {
  final trimmed = note?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

final movesRepoProvider = Provider<MovesRepo>(
  (ref) => MovesRepo(ref.watch(databaseProvider)),
);
