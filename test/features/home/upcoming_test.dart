import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';
import 'package:melfi/features/home/upcoming.dart';

void main() {
  final today = DateTime(2026, 11, 27);
  final stamp = DateTime(2026, 11, 1);

  RecurringRule rule({
    required String id,
    required String title,
    String type = 'expense',
    required int amountKurus,
    required int dayOfMonth,
    bool isActive = true,
    DateTime? deletedAt,
  }) {
    return RecurringRule(
      id: id,
      title: title,
      type: type,
      kind: type == 'income' ? 'income' : 'bill',
      accountId: 'acc_checking',
      amountKurus: amountKurus,
      dayOfMonth: dayOfMonth,
      isFixed: true,
      isActive: isActive,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  (Account, CreditCardProfile) cardPair({
    String id = 'card_is',
    String name = 'İş Bankası',
    required int balanceKurus,
    int closingDay = 25,
    int dueDay = 5,
    double minPaymentRate = 0.40,
    bool isArchived = false,
    DateTime? deletedAt,
  }) {
    final account = Account(
      id: id,
      name: name,
      type: 'credit_card',
      bankName: name,
      currency: 'TRY',
      balanceKurus: balanceKurus,
      colorHex: 0xFF1E3A8A,
      isArchived: isArchived,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
    final profile = CreditCardProfile(
      accountId: id,
      creditLimitKurus: 31210000,
      closingDay: closingDay,
      dueDay: dueDay,
      minPaymentRate: minPaymentRate,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
      kkdfRate: 0.15,
      bsmvRate: 0.15,
      updatedAt: stamp,
    );
    return (account, profile);
  }

  Loan loan({
    String id = 'loan_1',
    String name = 'İhtiyaç Kredisi',
    required DateTime firstDueDate,
    int termMonths = 12,
    int monthlyInstallmentKurus = 250000,
    bool isClosed = false,
    DateTime? deletedAt,
  }) {
    return Loan(
      id: id,
      name: name,
      loanType: 'consumer',
      principalKurus: monthlyInstallmentKurus * termMonths,
      remainingPrincipalKurus: monthlyInstallmentKurus * termMonths,
      monthlyInterestRate: 0.0399,
      kkdfRate: 0.15,
      bsmvRate: 0.15,
      termMonths: termMonths,
      paidInstallments: 0,
      monthlyInstallmentKurus: monthlyInstallmentKurus,
      firstDueDate: firstDueDate,
      isClosed: isClosed,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  group('buildUpcoming', () {
    test('includes card on 2026-12-05, bill on 2026-11-28, excludes day 15, sorted', () {
      final inputs = CashFlowInputs(
        today: today,
        cards: [
          cardPair(
            name: 'İş Bankası',
            balanceKurus: -1000000,
            dueDay: 5,
            minPaymentRate: 0.40,
          ),
        ],
        rules: [
          rule(
            id: 'r_bill_28',
            title: 'Claude',
            amountKurus: 100000,
            dayOfMonth: 28,
          ),
          rule(
            id: 'r_bill_15',
            title: 'HBO Max',
            amountKurus: 11500,
            dayOfMonth: 15,
          ),
          rule(
            id: 'r_income_30',
            title: 'Maaş',
            type: 'income',
            amountKurus: 1200000,
            dayOfMonth: 30,
          ),
        ],
      );

      final items = buildUpcoming(inputs);

      expect(items.length, 2);

      expect(items[0].date, DateTime(2026, 11, 28));
      expect(items[0].title, 'Claude');
      expect(items[0].amountKurus, 100000);
      expect(items[0].kind, UpcomingKind.bill);
      expect(items[0].route, '/money');

      expect(items[1].date, DateTime(2026, 12, 5));
      expect(items[1].title, 'İş Bankası · Asgari ödeme');
      expect(items[1].amountKurus, 400000);
      expect(items[1].kind, UpcomingKind.card);
      expect(items[1].route, '/debt/card/card_is');
    });

    test('skips card with zero minimum amount', () {
      final inputs = CashFlowInputs(
        today: today,
        cards: [
          cardPair(
            name: 'Boş Kart',
            balanceKurus: 0,
            dueDay: 5,
          ),
        ],
      );

      expect(buildUpcoming(inputs), isEmpty);
    });

    test('includes loan in window and clamps day 31 in February', () {
      final inputs = CashFlowInputs(
        today: DateTime(2027, 2, 20),
        loans: [
          loan(
            name: 'Taşıt Kredisi',
            firstDueDate: DateTime(2027, 1, 31),
            termMonths: 6,
            monthlyInstallmentKurus: 450000,
          ),
          loan(
            id: 'loan_closed',
            name: 'Kapalı Kredi',
            firstDueDate: DateTime(2027, 1, 25),
            termMonths: 6,
            monthlyInstallmentKurus: 100000,
            isClosed: true,
          ),
        ],
      );

      final items = buildUpcoming(inputs);

      expect(items.length, 1);
      expect(items.first.date, DateTime(2027, 2, 28));
      expect(items.first.title, 'Taşıt Kredisi');
      expect(items.first.amountKurus, 450000);
      expect(items.first.kind, UpcomingKind.loan);
      expect(items.first.route, '/debt');
    });

    test('respects inclusive start and today + days - 1 end bounds', () {
      // Window for 2026-11-27 with days=14 is 2026-11-27 .. 2026-12-10 inclusive.
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(id: 'r_today', title: 'Bugün', amountKurus: 1000, dayOfMonth: 27),
          rule(id: 'r_last', title: 'Son Gün', amountKurus: 2000, dayOfMonth: 10),
          rule(id: 'r_after', title: 'Dışarı', amountKurus: 3000, dayOfMonth: 11),
          rule(
            id: 'r_inactive',
            title: 'Pasif',
            amountKurus: 4000,
            dayOfMonth: 28,
            isActive: false,
          ),
        ],
      );

      final items = buildUpcoming(inputs);

      expect(items.map((e) => e.title).toList(), ['Bugün', 'Son Gün']);
      expect(items.map((e) => e.date).toList(), [
        DateTime(2026, 11, 27),
        DateTime(2026, 12, 10),
      ]);
    });
  });
}
