import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/features/debts/debts_model.dart';

import '../../support/debts.dart';
import '../../support/wallet.dart';

void main() {
  DebtsView build({
    List<Loan> loans = const [],
    List<PersonalDebt> debts = const [],
    List<RecurringRule> rules = const [],
    List<Movement> moves = const [],
    Map<String, List<DateTime>> dates = const {},
  }) => buildDebts(
    loans: loans,
    debts: debts,
    rules: rules,
    moves: moves,
    dates: dates,
    wallet: testWallet(accounts: [cashAcc(), acc('is')]),
    names: const {'is': 'Maaş hesabı', 'old': 'Eski'},
    today: DateTime(2026, 11, 30),
  );

  test('a loan carries its state, payment and next installment', () {
    final v = build(
      loans: [loanRow('k', total: 24, paid: 8)],
      rules: [loanRule('k', count: 16, day: 25)],
      moves: [loanMove('k', DateTime(2026, 11, 25))],
      dates: {
        'k': [DateTime(2026, 11, 25)],
      },
    ).loans.single;
    expect((v.state.paid, v.writtenCount), (9, 1));
    expect(v.payment, 'Maaş hesabı');
    expect(v.payable, isTrue);
    expect(v.next, DateTime(2026, 12, 25));
    expect(v.dates, [DateTime(2026, 11, 25)]);
  });

  test('open ones come first, and the total adds what is left', () {
    final v = build(
      loans: [
        loanRow('done', total: 2, paid: 2),
        loanRow('open', total: 10, paid: 5, amount: 100, account: 'old'),
      ],
      rules: [
        loanRule('done', count: 0),
        loanRule('open', count: 5, account: 'old'),
      ],
      debts: [
        debtRow('paid', total: 100, paid: 100),
        debtRow('ali', total: 3000, paid: 1000),
      ],
      moves: [debtMove('ali', 500)],
    );
    expect(v.loans.map((l) => l.loan.id), ['open', 'done']);
    expect(v.loans.first.payable, isFalse);
    expect(v.loans.last.next, isNull);
    expect(v.debts.map((d) => d.debt.id), ['ali', 'paid']);
    expect(v.debts.first.leftKurus, 1500);
    expect(v.totalLeft, 500 + 1500);
  });
}
