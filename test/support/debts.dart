import 'package:melfi/data/db/database.dart';

final _t0 = DateTime(2026, 11, 1, 9);

Loan loanRow(
  String id, {
  String? name,
  String? bank = 'Ziraat',
  int amount = 345000,
  int total = 24,
  int paid = 8,
  int day = 25,
  String account = 'is',
}) => Loan(
  id: id,
  createdAt: _t0,
  updatedAt: _t0,
  name: name ?? id,
  bankName: bank,
  installmentKurus: amount,
  totalCount: total,
  paidAtStart: paid,
  paymentDay: day,
  accountId: account,
);

/// The rule that writes [loanId]'s installments.
RecurringRule loanRule(
  String loanId, {
  String? name,
  int amount = 345000,
  int count = 16,
  int day = 25,
  String account = 'is',
  DateTime? through,
}) => RecurringRule(
  id: 'rule-$loanId',
  createdAt: _t0,
  updatedAt: _t0,
  kind: 'expense',
  name: name ?? loanId,
  amountKurus: amount,
  isVariable: false,
  frequency: 'monthly',
  dayOfMonth: day,
  startDate: DateTime(2026, 11, 1),
  generatedThrough: through ?? DateTime(2026, 11, 30),
  endKind: 'count',
  endCount: count,
  autoPost: true,
  remind: false,
  accountId: account,
  categoryId: 'diger',
  loanId: loanId,
);

PersonalDebt debtRow(
  String id, {
  String? person,
  int total = 300000,
  int paid = 0,
}) => PersonalDebt(
  id: id,
  createdAt: _t0,
  updatedAt: _t0,
  personName: person ?? id,
  totalKurus: total,
  paidAtStartKurus: paid,
);

/// A written installment of [loanId].
Movement loanMove(String loanId, DateTime date, {int amount = 345000}) =>
    Movement(
      id: '$loanId-$date',
      createdAt: date,
      updatedAt: date,
      kind: 'expense',
      amountKurus: amount,
      date: date,
      note: loanId,
      categoryId: 'diger',
      accountId: 'is',
      loanId: loanId,
      ruleId: 'rule-$loanId',
      ruleDate: date,
      status: 'posted',
    );

/// A payment of [debtId] from the account `is`.
Movement debtMove(String debtId, int amount, {String? id, DateTime? date}) {
  final day = date ?? DateTime(2026, 11, 20);
  return Movement(
    id: id ?? '$debtId-$amount-$day',
    createdAt: day,
    updatedAt: day,
    kind: 'debt_payment',
    amountKurus: amount,
    date: day,
    accountId: 'is',
    personalDebtId: debtId,
    status: 'posted',
  );
}
