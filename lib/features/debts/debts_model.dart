import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/repos/debts_repo.dart';
import '../../domain/debts.dart';
import '../../domain/ledger.dart';
import '../../domain/recurrence.dart';
import '../ledger/ledger_model.dart';
import '../recurring/recurring_model.dart';
import '../wallet/wallet_model.dart';

/// A loan with what the screens need to know about it.
class LoanView {
  const LoanView({
    required this.loan,
    required this.rule,
    required this.state,
    required this.writtenCount,
    required this.dates,
    required this.payment,
    required this.payable,
    required this.next,
  });

  final Loan loan;
  final RecurringRule rule;
  final LoanState state;

  /// Installments written and still there: paid cannot go below it.
  final int writtenCount;

  /// The dates written, deleted records included.
  final List<DateTime> dates;

  /// The account's or card's name.
  final String payment;

  /// Whether that account or card is still in use.
  final bool payable;

  /// The next installment, or null once nothing is left.
  final DateTime? next;
}

class DebtView {
  const DebtView(this.debt, this.leftKurus, {this.payments = const []});

  final PersonalDebt debt;
  final int leftKurus;

  /// Payments made through Melfi, newest first.
  final List<Movement> payments;

  bool get closed => leftKurus == 0;
}

/// [debt] with its payments among [moves].
DebtView buildDebtView(PersonalDebt debt, Iterable<Movement> moves) {
  final payments = [
    for (final m in moves)
      if (m.personalDebtId == debt.id &&
          m.deletedAt == null &&
          m.status == 'posted')
        m,
  ]..sort(compareMoves);
  return DebtView(debt, debtLeft(debt, payments), payments: payments);
}

/// The Borçlar part: open entries first, then the closed ones.
class DebtsView {
  const DebtsView({required this.loans, required this.debts});

  final List<LoanView> loans;
  final List<DebtView> debts;

  int get totalLeft =>
      loans.fold(0, (s, l) => s + l.state.leftKurus) +
      debts.fold(0, (s, d) => s + d.leftKurus);

  bool get isEmpty => loans.isEmpty && debts.isEmpty;
}

/// [loans] and [debts] in creation order, as the screens show them.
DebtsView buildDebts({
  required List<Loan> loans,
  required List<PersonalDebt> debts,
  required List<RecurringRule> rules,
  required List<Movement> moves,
  required Map<String, List<DateTime>> dates,
  required Wallet wallet,
  required Map<String, String> names,
  required DateTime today,
}) {
  final live = {
    ...wallet.accounts.map((a) => a.account.id),
    ...wallet.cards.map((c) => c.card.id),
  };
  final byLoan = {
    for (final r in rules)
      if (r.loanId != null) r.loanId!: r,
  };

  final loanViews = <LoanView>[];
  for (final loan in loans) {
    final rule = byLoan[loan.id];
    if (rule == null) continue;
    final written = moves
        .where((m) => m.loanId == loan.id && m.status == 'posted')
        .length;
    final state = loanState(loan, moves);
    final payment = loan.cardId ?? loan.accountId;
    loanViews.add(
      LoanView(
        loan: loan,
        rule: rule,
        state: state,
        writtenCount: written,
        dates: dates[loan.id] ?? const [],
        payment: names[payment] ?? '—',
        payable: live.contains(payment),
        next: state.closed
            ? null
            : nextDates(
                rule,
                today: today,
                written: written,
                count: 1,
              ).firstOrNull,
      ),
    );
  }
  final debtViews = [for (final d in debts) buildDebtView(d, moves)];

  List<T> openFirst<T>(List<T> all, bool Function(T) closed) => [
    ...all.where((v) => !closed(v)),
    ...all.where(closed),
  ];
  return DebtsView(
    loans: openFirst(loanViews, (l) => l.state.closed),
    debts: openFirst(debtViews, (d) => d.closed),
  );
}

final _loansStream = StreamProvider<List<Loan>>(
  (ref) => ref.watch(debtsRepoProvider).watchLoans(),
);

final _debtsStream = StreamProvider<List<PersonalDebt>>(
  (ref) => ref.watch(debtsRepoProvider).watchDebts(),
);

final _debtMovesStream = StreamProvider<List<Movement>>(
  (ref) => ref.watch(debtsRepoProvider).watchMoves(),
);

final _writtenDatesStream = StreamProvider<Map<String, List<DateTime>>>(
  (ref) => ref.watch(debtsRepoProvider).watchWrittenDates(),
);

/// Loans and personal debts, kept up to date.
final debtsProvider = Provider<AsyncValue<DebtsView>>((ref) {
  final loans = ref.watch(_loansStream);
  final debts = ref.watch(_debtsStream);
  final moves = ref.watch(_debtMovesStream);
  final dates = ref.watch(_writtenDatesStream);
  final rules = ref.watch(rulesProvider);
  final names = ref.watch(namesProvider);
  final wallet = ref.watch(walletProvider);
  for (final AsyncValue<Object?> p in [
    loans,
    debts,
    moves,
    dates,
    rules,
    names,
    wallet,
  ]) {
    if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
  }
  final l = loans.value;
  final d = debts.value;
  final m = moves.value;
  final w = dates.value;
  final r = rules.value;
  final n = names.value;
  final v = wallet.value;
  if (l == null ||
      d == null ||
      m == null ||
      w == null ||
      r == null ||
      n == null ||
      v == null) {
    return const AsyncLoading();
  }
  return AsyncData(
    buildDebts(
      loans: l,
      debts: d,
      rules: r,
      moves: m,
      dates: w,
      wallet: v,
      names: n,
      today: ref.watch(todayProvider),
    ),
  );
});
