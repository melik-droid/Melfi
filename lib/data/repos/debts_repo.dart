import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../domain/debts.dart';
import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import 'recurring_repo.dart';
import 'wallet_settings.dart';

/// What the loan form saves.
class LoanDraft {
  const LoanDraft({
    required this.name,
    this.bankName,
    required this.installmentKurus,
    required this.totalCount,
    required this.paidCount,
    required this.paymentDay,
    required this.payment,
    this.todayCounted = true,
    this.writtenSeen,
  });

  final String name;
  final String? bankName;
  final int installmentKurus;
  final int totalCount;

  /// Installments paid as of now.
  final int paidCount;

  /// 1–31; short months use their last day.
  final int paymentDay;
  final PaymentRef payment;

  /// On the payment day: today's installment is among [paidCount].
  final bool todayCounted;

  /// How many written installments [paidCount] includes: those the form saw.
  /// One written while it was open then adds to the paid count. Null means all
  /// there are now.
  final int? writtenSeen;
}

/// Loans, each with the recurring rule that writes its installments, and
/// personal debts (spec 8.8).
class DebtsRepo {
  DebtsRepo(this.db);

  final AppDatabase db;

  late final _rules = RecurringRepo(db);

  Stream<List<Loan>> watchLoans() =>
      (db.select(db.loans)
            ..where((l) => l.deletedAt.isNull())
            ..orderBy([
              (l) => OrderingTerm(expression: l.createdAt),
              (l) => OrderingTerm(expression: l.id),
            ]))
          .watch();

  Stream<List<PersonalDebt>> watchDebts() =>
      (db.select(db.personalDebts)
            ..where((d) => d.deletedAt.isNull())
            ..orderBy([
              (d) => OrderingTerm(expression: d.createdAt),
              (d) => OrderingTerm(expression: d.id),
            ]))
          .watch();

  /// Written installments and debt payments that count.
  Stream<List<Movement>> watchMoves() =>
      (db.select(db.movements)..where(
            (m) =>
                m.deletedAt.isNull() &
                m.status.equals('posted') &
                (m.loanId.isNotNull() | m.personalDebtId.isNotNull()),
          ))
          .watch();

  /// The dates each loan has written, deleted records included.
  Stream<Map<String, List<DateTime>>> watchWrittenDates() =>
      (db.select(db.movements)
            ..where((m) => m.loanId.isNotNull() & m.ruleId.isNotNull())
            ..orderBy([(m) => OrderingTerm(expression: m.ruleDate)]))
          .watch()
          .map((rows) {
            final dates = <String, List<DateTime>>{};
            for (final m in rows) {
              (dates[m.loanId!] ??= []).add(m.ruleDate!);
            }
            return dates;
          });

  /// Saves a new loan with its rule and writes what is already due.
  Future<String> addLoan(LoanDraft d) async {
    _check(d, written: 0, adding: true);
    return db.transaction(() async {
      final id = newId();
      final ruleId = newId();
      final now = db.now();
      final today = dateOnly(now);
      await db
          .into(db.loans)
          .insert(
            _loan(d).copyWith(
              id: Value(id),
              paidAtStart: Value(d.paidCount),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      final from = installmentFrom(
        today,
        day: d.paymentDay,
        settled: false,
        todayCounted: d.todayCounted,
      );
      final category =
          await (db.select(db.categories)..where(
                (c) => c.kind.equals('expense') & c.isFallback.equals(true),
              ))
              .getSingle();
      await db
          .into(db.recurringRules)
          .insert(
            _rule(d, endCount: d.totalCount - d.paidCount).copyWith(
              id: Value(ruleId),
              categoryId: Value(category.id),
              loanId: Value(id),
              startDate: Value(today),
              generatedThrough: Value(_dayBefore(from)),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _rules.generateRule(ruleId, today);
      return id;
    });
  }

  /// Saves the form's changes. Returns the ids of records the new version wrote
  /// at once, for the undo; what was overdue before stays.
  Future<List<String>> updateLoan(
    String id,
    LoanDraft d,
  ) => db.transaction(() async {
    final ruleId = (await _ruleOf(id)).id;
    Future<List<Movement>> records() =>
        (db.select(db.movements)..where((m) => m.ruleId.equals(ruleId))).get();
    int posted(List<Movement> rows) =>
        rows.where((m) => m.deletedAt == null && m.status == 'posted').length;
    // The user's count of what is paid does not have the overdue ones.
    final seen = d.writtenSeen ?? posted(await records());
    await _rules.writeOverdue(ruleId);
    final rule = await _ruleOf(id);
    final rows = await records();
    final written = posted(rows);
    _check(d, written: seen, adding: false);
    final paidAtStart = d.paidCount - seen;
    if (paidAtStart + written > d.totalCount) {
      throw ArgumentError.value(d.paidCount, 'paidCount', 'is out of date');
    }
    final today = dateOnly(db.now());
    final settled = monthSettled(
      today,
      day: d.paymentDay,
      oldDay: rule.dayOfMonth,
      through: rule.generatedThrough,
      written: rows.map((m) => m.ruleDate!),
    );
    final from = installmentFrom(
      today,
      day: d.paymentDay,
      settled: settled,
      todayCounted: d.todayCounted,
    );
    final todayAsked =
        !settled && clampDay(today.year, today.month, d.paymentDay) == today;
    var through = _dayBefore(from);
    // Dates already generated stay so, unless the user just said whether
    // today's installment is still to come.
    final old = rule.generatedThrough;
    if (!todayAsked && old != null && old.isAfter(through)) through = old;

    await _writeLoan(id, _loan(d).copyWith(paidAtStart: Value(paidAtStart)));
    await _writeRule(
      rule.id,
      _rule(
        d,
        endCount: d.totalCount - paidAtStart,
      ).copyWith(generatedThrough: Value(through)),
    );
    return _rules.generateRule(rule.id, today);
  });

  /// Undo of [updateLoan]; [remove] are the records it wrote.
  Future<void> restoreLoan(
    Loan loan,
    RecurringRule rule, {
    List<String> remove = const [],
  }) => db.transaction(() async {
    await db.update(db.loans).replace(loan.copyWith(updatedAt: db.now()));
    await _rules.restore(rule, remove: remove);
  });

  /// Removes the loan and its rule; written records stay.
  Future<void> removeLoan(String id) => _setLoanDeleted(id, db.now());

  Future<void> undoRemoveLoan(String id) => _setLoanDeleted(id, null);

  /// Undo of [addLoan]: the loan, its rule and what it wrote.
  Future<void> undoAddLoan(String id) => db.transaction(() async {
    final rule = await _ruleOf(id);
    await _rules.undoAdd(rule.id);
    await _writeLoan(id, LoansCompanion(deletedAt: Value(db.now())));
  });

  Future<void> _setLoanDeleted(String id, DateTime? at) => db.transaction(
    () async {
      final rule = await _ruleOf(id);
      if (at != null) await _rules.writeOverdue(rule.id);
      await _writeRule(rule.id, RecurringRulesCompanion(deletedAt: Value(at)));
      await _writeLoan(id, LoansCompanion(deletedAt: Value(at)));
    },
  );

  /// A debt of [totalKurus] to [personName], of which [paidKurus] was paid
  /// before it was entered.
  Future<String> addDebt({
    required String personName,
    required int totalKurus,
    int paidKurus = 0,
  }) async {
    _checkDebt(personName, totalKurus, paidKurus);
    final id = newId();
    final now = db.now();
    await db
        .into(db.personalDebts)
        .insert(
          PersonalDebtsCompanion.insert(
            id: Value(id),
            personName: personName.trim(),
            totalKurus: totalKurus,
            paidAtStartKurus: Value(paidKurus),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  /// [paidKurus] is what was paid outside the app; with the payments recorded
  /// here it cannot pass [totalKurus].
  Future<void> updateDebt(
    String id, {
    required String personName,
    required int totalKurus,
    int paidKurus = 0,
  }) async {
    _checkDebt(personName, totalKurus, paidKurus);
    await db.transaction(() async {
      final payments =
          await (db.select(db.movements)..where(
                (m) =>
                    m.personalDebtId.equals(id) &
                    m.deletedAt.isNull() &
                    m.status.equals('posted'),
              ))
              .get();
      final recorded = payments.fold(0, (sum, m) => sum + m.amountKurus);
      if (paidKurus + recorded > totalKurus) {
        throw ArgumentError.value(totalKurus, 'totalKurus', 'is paid past');
      }
      await _writeDebt(
        id,
        PersonalDebtsCompanion(
          personName: Value(personName.trim()),
          totalKurus: Value(totalKurus),
          paidAtStartKurus: Value(paidKurus),
        ),
      );
    });
  }

  /// Puts back [snapshot] as it was (undo).
  Future<void> restoreDebt(PersonalDebt snapshot) => db
      .update(db.personalDebts)
      .replace(snapshot.copyWith(updatedAt: db.now()));

  /// Soft delete; its payments stay.
  Future<void> removeDebt(String id) =>
      _writeDebt(id, PersonalDebtsCompanion(deletedAt: Value(db.now())));

  /// Throws [ArgumentError] for a loan the app must never save.
  void _check(LoanDraft d, {required int written, required bool adding}) {
    void need(bool ok, String name, Object value) {
      if (!ok) throw ArgumentError.value(value, name);
    }

    need(d.name.trim().isNotEmpty, 'name', d.name);
    need(d.installmentKurus > 0, 'installmentKurus', d.installmentKurus);
    need(d.totalCount >= 1 && d.totalCount <= 360, 'totalCount', d.totalCount);
    need(d.paymentDay >= 1 && d.paymentDay <= 31, 'paymentDay', d.paymentDay);
    // A new loan still has something to pay; an edit may mark it paid off.
    final most = adding ? d.totalCount - 1 : d.totalCount;
    need(
      d.paidCount >= written && d.paidCount <= most,
      'paidCount',
      d.paidCount,
    );
  }

  void _checkDebt(String name, int total, int paid) {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'personName');
    if (total <= 0) throw ArgumentError.value(total, 'totalKurus');
    if (paid < 0 || paid > total) {
      throw ArgumentError.value(paid, 'paidKurus');
    }
  }

  LoansCompanion _loan(LoanDraft d) {
    final onCard = d.payment.kind == PaymentKind.card;
    final bank = d.bankName?.trim();
    return LoansCompanion(
      name: Value(d.name.trim()),
      bankName: Value(bank == null || bank.isEmpty ? null : bank),
      installmentKurus: Value(d.installmentKurus),
      totalCount: Value(d.totalCount),
      paymentDay: Value(d.paymentDay),
      accountId: Value(onCard ? null : d.payment.id),
      cardId: Value(onCard ? d.payment.id : null),
    );
  }

  /// The parts of the rule that follow the loan.
  RecurringRulesCompanion _rule(LoanDraft d, {required int endCount}) {
    final onCard = d.payment.kind == PaymentKind.card;
    return RecurringRulesCompanion(
      kind: const Value('expense'),
      name: Value(d.name.trim()),
      amountKurus: Value(d.installmentKurus),
      isVariable: const Value(false),
      frequency: const Value('monthly'),
      dayOfMonth: Value(d.paymentDay),
      endKind: const Value('count'),
      endCount: Value(endCount),
      autoPost: const Value(true),
      remind: const Value(false),
      accountId: Value(onCard ? null : d.payment.id),
      cardId: Value(onCard ? d.payment.id : null),
    );
  }

  Future<RecurringRule> _ruleOf(String loanId) => (db.select(
    db.recurringRules,
  )..where((r) => r.loanId.equals(loanId))).getSingle();

  Future<void> _writeLoan(String id, LoansCompanion values) =>
      (db.update(db.loans)..where((l) => l.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  Future<void> _writeRule(String id, RecurringRulesCompanion values) =>
      (db.update(db.recurringRules)..where((r) => r.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  Future<void> _writeDebt(String id, PersonalDebtsCompanion values) =>
      (db.update(db.personalDebts)..where((d) => d.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );
}

DateTime _dayBefore(DateTime d) => DateTime(d.year, d.month, d.day - 1);

final debtsRepoProvider = Provider<DebtsRepo>(
  (ref) => DebtsRepo(ref.watch(databaseProvider)),
);
