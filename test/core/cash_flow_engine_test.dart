import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';

void main() {
  final today = DateTime(2026, 11, 27);
  final stamp = DateTime(2026, 11, 1);

  RecurringRule rule({
    required String id,
    required String title,
    required String type,
    String? kind,
    required int amountKurus,
    int dayOfMonth = 15,
    bool isFixed = true,
    bool isActive = true,
    DateTime? cancelledAt,
    DateTime? deletedAt,
  }) {
    return RecurringRule(
      id: id,
      title: title,
      type: type,
      kind: kind ?? (type == 'income' ? 'income' : 'bill'),
      accountId: 'acc_checking',
      amountKurus: amountKurus,
      dayOfMonth: dayOfMonth,
      isFixed: isFixed,
      isActive: isActive,
      cancelledAt: cancelledAt,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  (Account, CreditCardProfile) cardPair({
    String id = 'card_is',
    String name = 'İş Bankası',
    required int balanceKurus,
    int creditLimitKurus = 31210000,
    int closingDay = 10,
    int dueDay = 20,
    double minPaymentRate = 0.40,
  }) {
    final account = Account(
      id: id,
      name: name,
      type: 'credit_card',
      bankName: name,
      currency: 'TRY',
      balanceKurus: balanceKurus,
      colorHex: 0xFF1E3A8A,
      isArchived: false,
      createdAt: stamp,
      updatedAt: stamp,
    );
    final profile = CreditCardProfile(
      accountId: id,
      creditLimitKurus: creditLimitKurus,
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

  Transaction tx({
    required String id,
    String accountId = 'acc_cash',
    String? counterpartyAccountId,
    required String type,
    required int amountKurus,
    required DateTime occurredAt,
    String description = 'İşlem',
    bool isFixed = false,
    String? installmentPlanId,
    DateTime? deletedAt,
  }) {
    return Transaction(
      id: id,
      accountId: accountId,
      counterpartyAccountId: counterpartyAccountId,
      type: type,
      amountKurus: amountKurus,
      occurredAt: occurredAt,
      description: description,
      isFixed: isFixed,
      installmentPlanId: installmentPlanId,
      needsReview: false,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  InstallmentItem installmentItem({
    required String id,
    String planId = 'plan_1',
    String accountId = 'card_is',
    required int number,
    required int total,
    required int amountKurus,
    required DateTime statementMonth,
    bool isPaid = false,
    DateTime? deletedAt,
  }) {
    return InstallmentItem(
      id: id,
      planId: planId,
      accountId: accountId,
      installmentNumber: number,
      totalInstallments: total,
      amountKurus: amountKurus,
      statementMonth: statementMonth,
      isPaid: isPaid,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  Loan loan({
    String id = 'loan_1',
    String name = 'İhtiyaç Kredisi',
    required DateTime firstDueDate,
    required int termMonths,
    required int monthlyInstallmentKurus,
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

  group('CashFlowEngine', () {
    test('user case is negative', () {
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_inc',
            title: 'Maaş',
            type: 'income',
            amountKurus: 1200000,
          ),
          rule(
            id: 'r_claude',
            title: 'Claude',
            type: 'expense',
            amountKurus: 100000,
          ),
          rule(
            id: 'r_hbo',
            title: 'HBO Max',
            type: 'expense',
            amountKurus: 11500,
          ),
        ],
        cards: [
          cardPair(
            balanceKurus: -4252528,
            creditLimitKurus: 31210000,
            closingDay: 10,
            dueDay: 20,
            minPaymentRate: 0.40,
          ),
        ],
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);

      expect(nov.month, DateTime(2026, 11, 1));
      expect(nov.incomeKurus, 1200000);
      expect(nov.billsKurus, 111500);
      expect(nov.installmentsKurus, 0);
      expect(nov.loansKurus, 0);
      expect(nov.cardMinimumKurus, 1701011);
      expect(nov.spentKurus, 0);
      expect(nov.outflowKurus, 1812511);
      expect(nov.freeKurus, -612511);
      expect(nov.isEstimate, isFalse);
      expect(nov.isFuture, isFalse);
    });

    test('installment counts only its month', () {
      final card = cardPair(
        id: 'card_1',
        balanceKurus: -90000,
        closingDay: 10,
        dueDay: 20,
        minPaymentRate: 0.40,
      );
      final inputs = CashFlowInputs(
        today: today,
        cards: [card],
        installmentItems: [
          installmentItem(
            id: 'i1',
            accountId: 'card_1',
            number: 1,
            total: 3,
            amountKurus: 30000,
            statementMonth: DateTime(2026, 12, 1),
          ),
          installmentItem(
            id: 'i2',
            accountId: 'card_1',
            number: 2,
            total: 3,
            amountKurus: 30000,
            statementMonth: DateTime(2027, 1, 1),
          ),
          installmentItem(
            id: 'i3',
            accountId: 'card_1',
            number: 3,
            total: 3,
            amountKurus: 30000,
            statementMonth: DateTime(2027, 2, 1),
          ),
        ],
        transactions: [
          tx(
            id: 'tx_inst',
            accountId: 'card_1',
            type: 'expense',
            amountKurus: 90000,
            occurredAt: DateTime(2026, 11, 12),
            installmentPlanId: 'plan_1',
          ),
        ],
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      final dec = CashFlowEngine.monthFlow(DateTime(2026, 12, 1), inputs);

      expect(nov.installmentsKurus, 0);
      expect(nov.spentKurus, 0);
      expect(nov.cardMinimumKurus, 0);
      expect(dec.installmentsKurus, 30000);
    });

    test('due day not after closing pays next month', () {
      final (_, profile) = cardPair(balanceKurus: 0, closingDay: 20, dueDay: 5);

      expect(
        CashFlowEngine.paymentMonth(DateTime(2026, 12, 1), profile),
        DateTime(2027, 1, 1),
      );
    });

    test('card payment does not raise free', () {
      final card = cardPair(
        id: 'card_1',
        balanceKurus: -2500000,
        minPaymentRate: 0.40,
      );
      final inputs = CashFlowInputs(
        today: today,
        cards: [card],
        transactions: [
          tx(
            id: 'tx_pay',
            accountId: 'acc_checking',
            counterpartyAccountId: 'card_1',
            type: 'card_payment',
            amountKurus: 1700000,
            occurredAt: DateTime(2026, 11, 18),
          ),
        ],
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      expect(nov.cardMinimumKurus, 1700000);
    });

    test('fixed and installment transactions are not spent', () {
      final inputs = CashFlowInputs(
        today: today,
        transactions: [
          tx(
            id: 'tx_fixed',
            type: 'expense',
            amountKurus: 5000,
            occurredAt: DateTime(2026, 11, 5),
            isFixed: true,
          ),
          tx(
            id: 'tx_inst',
            type: 'expense',
            amountKurus: 9000,
            occurredAt: DateTime(2026, 11, 8),
            installmentPlanId: 'plan_1',
          ),
        ],
      );

      final withoutPlain = CashFlowEngine.monthFlow(
        DateTime(2026, 11, 1),
        inputs,
      );
      expect(withoutPlain.spentKurus, 0);

      final withPlain = CashFlowEngine.monthFlow(
        DateTime(2026, 11, 1),
        CashFlowInputs(
          today: today,
          transactions: [
            ...inputs.transactions,
            tx(
              id: 'tx_plain',
              type: 'expense',
              amountKurus: 4500,
              occurredAt: DateTime(2026, 11, 10),
            ),
          ],
        ),
      );
      expect(withPlain.spentKurus, 4500);
    });

    test('loan schedule', () {
      final inputs = CashFlowInputs(
        today: today,
        loans: [
          loan(
            firstDueDate: DateTime(2026, 10, 5),
            termMonths: 3,
            monthlyInstallmentKurus: 250000,
          ),
        ],
      );

      expect(
        CashFlowEngine.monthFlow(DateTime(2026, 10, 1), inputs).loansKurus,
        250000,
      );
      expect(
        CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs).loansKurus,
        250000,
      );
      expect(
        CashFlowEngine.monthFlow(DateTime(2026, 12, 1), inputs).loansKurus,
        250000,
      );
      expect(
        CashFlowEngine.monthFlow(DateTime(2027, 1, 1), inputs).loansKurus,
        0,
      );
    });

    test('projection has 12 entries', () {
      final inputs = CashFlowInputs(today: today, livingBudgetKurus: 350000);

      final list = CashFlowEngine.projection(inputs);

      expect(list.length, 12);
      expect(list.first.month, DateTime(2026, 11, 1));
      expect(list.first.isFuture, isFalse);
      expect(list.first.spentKurus, 0);
      for (var i = 1; i < list.length; i++) {
        expect(list[i].month, DateTime(2026, 11 + i, 1));
        expect(list[i].isFuture, isTrue);
        expect(list[i].spentKurus, 350000);
      }
    });

    test('no income rule is estimate', () {
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_exp',
            title: 'Kira',
            type: 'expense',
            amountKurus: 500000,
          ),
        ],
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      expect(nov.isEstimate, isTrue);
    });

    test('preview', () {
      final (_, profile) = cardPair(
        id: 'card_1',
        balanceKurus: 0,
        closingDay: 10,
        dueDay: 20,
      );

      final lowIncomeInputs = CashFlowInputs(
        today: today,
        rules: [
          rule(id: 'r_inc', title: 'Maaş', type: 'income', amountKurus: 100000),
        ],
      );
      final lowPreview = CashFlowEngine.installmentPreview(
        totalKurus: 100000,
        count: 3,
        purchaseDate: DateTime(2026, 11, 12),
        card: profile,
        inputs: lowIncomeInputs,
      );
      expect(lowPreview.count, 3);
      expect(lowPreview.monthlyKurus, 33333);
      expect(lowPreview.firstPaymentDate, DateTime(2026, 12, 20));
      expect(lowPreview.exceedsIncomeShare, isTrue);

      final highIncomeInputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_inc',
            title: 'Maaş',
            type: 'income',
            amountKurus: 1200000,
          ),
        ],
      );
      final highPreview = CashFlowEngine.installmentPreview(
        totalKurus: 100000,
        count: 3,
        purchaseDate: DateTime(2026, 11, 12),
        card: profile,
        inputs: highIncomeInputs,
      );
      expect(highPreview.exceedsIncomeShare, isFalse);

      final zeroIncomePreview = CashFlowEngine.installmentPreview(
        totalKurus: 100000,
        count: 3,
        purchaseDate: DateTime(2026, 11, 12),
        card: profile,
        inputs: CashFlowInputs(today: today),
      );
      expect(zeroIncomePreview.exceedsIncomeShare, isFalse);
    });

    test('preview clamps day 31', () {
      final (_, profile) = cardPair(
        id: 'card_1',
        balanceKurus: 0,
        closingDay: 25,
        dueDay: 31,
      );

      final preview = CashFlowEngine.installmentPreview(
        totalKurus: 90000,
        count: 3,
        purchaseDate: DateTime(2027, 1, 30),
        card: profile,
        inputs: CashFlowInputs(today: today),
      );
      expect(preview.firstPaymentDate, DateTime(2027, 2, 28));
    });

    test(
      'non-fixed income transaction counts only for current or past month',
      () {
        final inputs = CashFlowInputs(
          today: today,
          rules: [
            rule(
              id: 'r_inc',
              title: 'Maaş',
              type: 'income',
              amountKurus: 1000000,
            ),
            rule(
              id: 'r_inactive',
              title: 'Eski Maaş',
              type: 'income',
              amountKurus: 500000,
              isActive: false,
            ),
          ],
          transactions: [
            tx(
              id: 'tx_fixed_inc',
              type: 'income',
              amountKurus: 1000000,
              occurredAt: DateTime(2026, 11, 15),
              isFixed: true,
            ),
            tx(
              id: 'tx_bonus',
              type: 'income',
              amountKurus: 250000,
              occurredAt: DateTime(2026, 11, 20),
              isFixed: false,
            ),
            tx(
              id: 'tx_future_bonus',
              type: 'income',
              amountKurus: 300000,
              occurredAt: DateTime(2026, 12, 5),
              isFixed: false,
            ),
          ],
        );

        expect(
          CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs).incomeKurus,
          1250000,
        );
        expect(
          CashFlowEngine.monthFlow(DateTime(2026, 12, 1), inputs).incomeKurus,
          1000000,
        );
      },
    );

    test(
      'current month plain card expense is not double-counted in minimum',
      () {
        final card = cardPair(
          id: 'card_1',
          balanceKurus: -100000,
          minPaymentRate: 0.40,
        );
        final inputs = CashFlowInputs(
          today: today,
          cards: [card],
          transactions: [
            tx(
              id: 'tx_card_exp',
              accountId: 'card_1',
              type: 'expense',
              amountKurus: 40000,
              occurredAt: DateTime(2026, 11, 10),
            ),
          ],
        );

        final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
        expect(nov.spentKurus, 40000);
        // Revolving = 100000 - 40000 = 60000; 40% = 24000.
        expect(nov.cardMinimumKurus, 24000);
      },
    );

    test('cancelled subscription not in bills', () {
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_claude',
            title: 'Claude',
            type: 'expense',
            kind: 'subscription',
            amountKurus: 100000,
            dayOfMonth: 5,
            isActive: true,
          ),
          rule(
            id: 'r_hbo',
            title: 'HBO Max',
            type: 'expense',
            kind: 'subscription',
            amountKurus: 11500,
            dayOfMonth: 28,
            isActive: false,
            cancelledAt: today,
          ),
        ],
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      expect(nov.billsKurus, 100000);
    });

    test('extra lowers current free', () {
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_inc',
            title: 'Maaş',
            type: 'income',
            amountKurus: 1200000,
          ),
          rule(
            id: 'r_claude',
            title: 'Claude',
            type: 'expense',
            amountKurus: 100000,
          ),
          rule(
            id: 'r_hbo',
            title: 'HBO Max',
            type: 'expense',
            amountKurus: 11500,
          ),
        ],
        cards: [
          cardPair(
            balanceKurus: -4252528,
            creditLimitKurus: 31210000,
            closingDay: 10,
            dueDay: 20,
            minPaymentRate: 0.40,
          ),
        ],
        debtExtraKurus: 200000,
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      expect(nov.debtExtraKurus, 200000);
      expect(nov.outflowKurus, 2012511);
      expect(nov.freeKurus, -812511);

      // Past months do not include debtExtraKurus.
      final oct = CashFlowEngine.monthFlow(DateTime(2026, 10, 1), inputs);
      expect(oct.debtExtraKurus, 0);
    });

    test(
      'future months with a debt series do not count installments twice',
      () {
        final card = cardPair(
          balanceKurus: -90000,
          creditLimitKurus: 31210000,
          closingDay: 10,
          dueDay: 20,
          minPaymentRate: 0.40,
        );
        final items = [
          for (var i = 0; i < 3; i++)
            InstallmentItem(
              id: 'it$i',
              planId: 'p',
              accountId: card.$1.id,
              installmentNumber: i + 1,
              totalInstallments: 3,
              amountKurus: 30000,
              statementMonth: DateTime(2026, 12 + i, 1),
              isPaid: false,
              updatedAt: today,
            ),
        ];
        final withSeries = CashFlowInputs(
          today: today,
          cards: [card],
          installmentItems: items,
          debtPaymentByMonth: const [90000],
        );
        final dec = CashFlowEngine.monthFlow(DateTime(2026, 12, 1), withSeries);
        expect(dec.installmentsKurus, 0);
        expect(dec.cardMinimumKurus, 90000);

        final withoutSeries = CashFlowInputs(
          today: today,
          cards: [card],
          installmentItems: items,
        );
        expect(
          CashFlowEngine.monthFlow(
            DateTime(2026, 12, 1),
            withoutSeries,
          ).installmentsKurus,
          30000,
        );
      },
    );

    test('future months use simulated payments', () {
      final inputs = CashFlowInputs(
        today: today,
        cards: [
          cardPair(
            balanceKurus: -4252528,
            creditLimitKurus: 31210000,
            closingDay: 10,
            dueDay: 20,
            minPaymentRate: 0.40,
          ),
        ],
        loans: [
          loan(
            firstDueDate: DateTime(2026, 11, 15),
            termMonths: 12,
            monthlyInstallmentKurus: 250000,
          ),
        ],
        debtExtraKurus: 200000,
        debtPaymentByMonth: const [1701011, 1701011, 1336987],
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      expect(nov.cardMinimumKurus, 1701011);
      expect(nov.loansKurus, 250000);
      expect(nov.debtExtraKurus, 200000);

      final dec = CashFlowEngine.monthFlow(DateTime(2026, 12, 1), inputs);
      expect(dec.cardMinimumKurus, 1701011);
      expect(dec.loansKurus, 0);
      expect(dec.debtExtraKurus, 0);

      final jan = CashFlowEngine.monthFlow(DateTime(2027, 1, 1), inputs);
      expect(jan.cardMinimumKurus, 1701011);
      expect(jan.loansKurus, 0);
      expect(jan.debtExtraKurus, 0);

      final feb = CashFlowEngine.monthFlow(DateTime(2027, 2, 1), inputs);
      expect(feb.cardMinimumKurus, 1336987);
      expect(feb.loansKurus, 0);
      expect(feb.debtExtraKurus, 0);

      final mar = CashFlowEngine.monthFlow(DateTime(2027, 3, 1), inputs);
      expect(mar.cardMinimumKurus, 0);
      expect(mar.loansKurus, 0);
      expect(mar.debtExtraKurus, 0);
    });

    test('savings moves count in current and past months but are 0 in future', () {
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_inc',
            title: 'Maaş',
            type: 'income',
            amountKurus: 1200000,
          ),
          rule(
            id: 'r_claude',
            title: 'Claude',
            type: 'expense',
            amountKurus: 100000,
          ),
          rule(
            id: 'r_hbo',
            title: 'HBO Max',
            type: 'expense',
            amountKurus: 11500,
          ),
        ],
        cards: [
          cardPair(
            balanceKurus: -4252528,
            creditLimitKurus: 31210000,
            closingDay: 10,
            dueDay: 20,
            minPaymentRate: 0.40,
          ),
        ],
        savingsMoves: [
          SavingsMove(
            id: 'sm_nov',
            goalId: 'goal_emergency',
            amountKurus: 50000,
            at: DateTime(2026, 11, 20),
            createdAt: stamp,
            updatedAt: stamp,
          ),
          SavingsMove(
            id: 'sm_nov_deleted',
            goalId: 'goal_emergency',
            amountKurus: 25000,
            at: DateTime(2026, 11, 21),
            createdAt: stamp,
            updatedAt: stamp,
            deletedAt: stamp,
          ),
          SavingsMove(
            id: 'sm_oct',
            goalId: 'goal_emergency',
            amountKurus: 30000,
            at: DateTime(2026, 10, 15),
            createdAt: stamp,
            updatedAt: stamp,
          ),
          SavingsMove(
            id: 'sm_dec',
            goalId: 'goal_emergency',
            amountKurus: 40000,
            at: DateTime(2026, 12, 5),
            createdAt: stamp,
            updatedAt: stamp,
          ),
        ],
      );

      final nov = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      expect(nov.savedKurus, 50000);
      expect(nov.outflowKurus, 1862511);
      expect(nov.freeKurus, -662511);

      final oct = CashFlowEngine.monthFlow(DateTime(2026, 10, 1), inputs);
      expect(oct.savedKurus, 30000);

      final dec = CashFlowEngine.monthFlow(DateTime(2026, 12, 1), inputs);
      expect(dec.savedKurus, 0);
    });
  });
}
