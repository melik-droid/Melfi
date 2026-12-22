import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/domain/debts.dart';
import 'package:melfi/features/debts/debts_model.dart';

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
      generated: false,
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
    generated: false,
  );
}

LoanView loanView(
  String id, {
  String? name,
  String? bank = 'Ziraat',
  int amount = 345000,
  int total = 24,
  int paid = 8,
  int day = 25,
  int written = 0,
  List<DateTime> dates = const [],
  String payment = 'Maaş hesabı',
  String account = 'is',
  bool payable = true,
  DateTime? through,
}) {
  final left = total - paid;
  return LoanView(
    loan: loanRow(
      id,
      name: name,
      bank: bank,
      amount: amount,
      total: total,
      paid: paid - written,
      day: day,
      account: account,
    ),
    rule: loanRule(
      id,
      name: name,
      amount: amount,
      count: total - paid + written,
      day: day,
      account: account,
      through: through,
    ),
    state: LoanState(paid: paid, leftCount: left, leftKurus: left * amount),
    writtenCount: written,
    dates: dates,
    payment: payment,
    payable: payable,
    next: left == 0 ? null : DateTime(2026, 12, day),
  );
}

/// Records what the screens ask the debts repository to do.
class FakeDebts implements DebtsRepo {
  final calls = <String>[];
  Future<void> Function()? delay;

  final drafts = <LoanDraft>[];

  /// The ids [updateLoan] says it wrote.
  List<String> written = const [];

  Future<void> _log(String call) async {
    calls.add(call);
    await delay?.call();
  }

  String _draft(LoanDraft d) =>
      '${d.name}|${d.bankName}|${d.installmentKurus}|${d.totalCount}|'
      '${d.paidCount}|${d.paymentDay}|${d.payment.encode()}|${d.todayCounted}';

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Stream<List<Loan>> watchLoans() => const Stream.empty();

  @override
  Stream<List<PersonalDebt>> watchDebts() => const Stream.empty();

  @override
  Stream<List<Movement>> watchMoves() => const Stream.empty();

  @override
  Stream<Map<String, List<DateTime>>> watchWrittenDates() =>
      const Stream.empty();

  @override
  Future<String> addLoan(LoanDraft d) async {
    await _log('addLoan ${_draft(d)}');
    return 'new';
  }

  @override
  Future<List<String>> updateLoan(String id, LoanDraft d) async {
    drafts.add(d);
    await _log('updateLoan $id ${_draft(d)}');
    return written;
  }

  @override
  Future<void> restoreLoan(
    Loan loan,
    RecurringRule rule, {
    List<String> remove = const [],
  }) => _log('restoreLoan ${loan.id} ${rule.id} ${remove.join(',')}');

  @override
  Future<void> removeLoan(String id) => _log('removeLoan $id');

  @override
  Future<void> undoRemoveLoan(String id) => _log('undoRemoveLoan $id');

  @override
  Future<void> undoAddLoan(String id) => _log('undoAddLoan $id');

  @override
  Future<String> addDebt({
    required String personName,
    required int totalKurus,
    int paidKurus = 0,
  }) async {
    await _log('addDebt $personName|$totalKurus|$paidKurus');
    return 'new';
  }

  @override
  Future<void> updateDebt(
    String id, {
    required String personName,
    required int totalKurus,
    int paidKurus = 0,
  }) => _log('updateDebt $id $personName|$totalKurus|$paidKurus');

  @override
  Future<void> restoreDebt(PersonalDebt snapshot) =>
      _log('restoreDebt ${snapshot.id}');

  @override
  Future<void> removeDebt(String id) => _log('removeDebt $id');
}
