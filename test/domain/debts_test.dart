import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/debts.dart';

final _t = DateTime(2026, 11, 1);

Loan loan({int total = 24, int paid = 8, int amount = 345000}) => Loan(
  id: 'kredi',
  createdAt: _t,
  updatedAt: _t,
  name: 'Kredi',
  installmentKurus: amount,
  totalCount: total,
  paidAtStart: paid,
  paymentDay: 25,
  accountId: 'banka',
);

PersonalDebt debt({int total = 300000, int paid = 0}) => PersonalDebt(
  id: 'ali',
  createdAt: _t,
  updatedAt: _t,
  personName: 'Ali',
  totalKurus: total,
  paidAtStartKurus: paid,
);

var _n = 0;

Movement move({
  String? loanId,
  String? debtId,
  int amount = 100,
  String status = 'posted',
  DateTime? deletedAt,
}) => Movement(
  id: 'm${_n++}',
  createdAt: _t,
  updatedAt: _t,
  deletedAt: deletedAt,
  kind: debtId != null ? 'debt_payment' : 'expense',
  amountKurus: amount,
  date: _t,
  accountId: 'banka',
  loanId: loanId,
  personalDebtId: debtId,
  status: status,
  generated: false,
);

void main() {
  group('loan', () {
    test('counts live written installments on top of the entered ones', () {
      final s = loanState(loan(), [
        move(loanId: 'kredi'),
        move(loanId: 'kredi', amount: 1),
        move(loanId: 'kredi', deletedAt: _t),
        move(loanId: 'kredi', status: 'skipped'),
        move(loanId: 'other'),
      ]);
      expect(s.paid, 10);
      expect(s.leftCount, 14);
      expect(s.leftKurus, 14 * 345000);
      expect(s.closed, isFalse);
    });

    test('never counts past the total', () {
      final s = loanState(loan(total: 2, paid: 2), [move(loanId: 'kredi')]);
      expect((s.paid, s.leftCount, s.leftKurus), (2, 0, 0));
      expect(s.closed, isTrue);
    });
  });

  group('personal debt', () {
    test('subtracts what was paid before and live payments', () {
      expect(
        debtLeft(debt(paid: 50000), [
          move(debtId: 'ali', amount: 100000),
          move(debtId: 'ali', amount: 7, deletedAt: _t),
          move(debtId: 'veli', amount: 7),
        ]),
        150000,
      );
    });

    test('is never negative', () {
      expect(debtLeft(debt(total: 100), [move(debtId: 'ali', amount: 500)]), 0);
    });
  });

  group('the first installment to come', () {
    final today = DateTime(2026, 11, 30);

    test('on the payment day depends on whether today is counted', () {
      expect(
        installmentFrom(today, day: 30, settled: false, todayCounted: true),
        DateTime(2026, 12, 1),
      );
      expect(
        installmentFrom(today, day: 30, settled: false, todayCounted: false),
        today,
      );
      expect(
        installmentFrom(today, day: 25, settled: false, todayCounted: true),
        today,
      );
    });

    test('this month is settled while the rule has already moved past it', () {
      final nov12 = DateTime(2026, 11, 12);
      bool settled(DateTime through) => monthSettled(
        nov12,
        day: 20,
        oldDay: 20,
        through: through,
        written: const [],
      );
      expect(settled(DateTime(2026, 11, 30)), isTrue);
      expect(settled(nov12), isFalse);
      expect(settled(DateTime(2026, 10, 31)), isFalse);
    });

    test('waits for next month once this month is settled', () {
      expect(
        installmentFrom(today, day: 30, settled: true, todayCounted: false),
        DateTime(2026, 12, 1),
      );
    });

    test(
      'this month is settled by a written record, or by a passed old day',
      () {
        final nov10 = DateTime(2026, 11, 10);
        bool settled({
          int? oldDay,
          int day = 20,
          List<DateTime> written = const [],
        }) => monthSettled(nov10, day: day, oldDay: oldDay, written: written);
        expect(settled(), isFalse);
        expect(settled(written: [DateTime(2026, 11, 5)]), isTrue);
        expect(settled(written: [DateTime(2026, 10, 5)]), isFalse);
        expect(settled(oldDay: 5), isTrue);
        expect(settled(oldDay: 5, day: 5), isFalse);
        expect(settled(oldDay: 15), isFalse);
      },
    );
  });
}
