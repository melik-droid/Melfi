import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/financial_engine/debt_plan.dart';
import 'package:melfi/core/financial_engine/debt_strategy_engine.dart';

void main() {
  final stamp = DateTime(2026, 11, 1);

  (Account, CreditCardProfile) cardPair({
    String id = 'card_is',
    String name = 'İş Bankası',
    required int balanceKurus,
    int creditLimitKurus = 31210000,
    int closingDay = 10,
    int dueDay = 20,
    double minPaymentRate = 0.40,
    double contractualMonthlyRate = 0.045,
    double kkdfRate = 0.15,
    double bsmvRate = 0.15,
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
      creditLimitKurus: creditLimitKurus,
      closingDay: closingDay,
      dueDay: dueDay,
      minPaymentRate: minPaymentRate,
      contractualMonthlyRate: contractualMonthlyRate,
      overdueMonthlyRate: 0.048,
      kkdfRate: kkdfRate,
      bsmvRate: bsmvRate,
      updatedAt: stamp,
    );
    return (account, profile);
  }

  (Account, KmhProfile) kmhPair({
    String id = 'kmh_1',
    String name = 'Ek Hesap',
    required int balanceKurus,
    double monthlyInterestRate = 0.05,
    double kkdfRate = 0.15,
    double bsmvRate = 0.15,
    bool isArchived = false,
    DateTime? deletedAt,
  }) {
    final account = Account(
      id: id,
      name: name,
      type: 'kmh',
      bankName: 'İş Bankası',
      currency: 'TRY',
      balanceKurus: balanceKurus,
      colorHex: 0xFF0E0E12,
      isArchived: isArchived,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
    final profile = KmhProfile(
      accountId: id,
      limitKurus: 5000000,
      monthlyInterestRate: monthlyInterestRate,
      kkdfRate: kkdfRate,
      bsmvRate: bsmvRate,
      statementDay: 1,
      updatedAt: stamp,
    );
    return (account, profile);
  }

  Loan makeLoan({
    String id = 'loan_1',
    String name = 'İhtiyaç Kredisi',
    int remainingPrincipalKurus = 5000000,
    double monthlyInterestRate = 0.0399,
    double kkdfRate = 0.15,
    double bsmvRate = 0.15,
    int monthlyInstallmentKurus = 520000,
    bool isClosed = false,
    DateTime? deletedAt,
  }) {
    return Loan(
      id: id,
      name: name,
      loanType: 'consumer',
      principalKurus: 10000000,
      remainingPrincipalKurus: remainingPrincipalKurus,
      monthlyInterestRate: monthlyInterestRate,
      kkdfRate: kkdfRate,
      bsmvRate: bsmvRate,
      termMonths: 24,
      paidInstallments: 12,
      monthlyInstallmentKurus: monthlyInstallmentKurus,
      firstDueDate: DateTime(2025, 11, 15),
      isClosed: isClosed,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  PersonalDebt makePersonal({
    required String id,
    required String personName,
    String direction = 'i_owe',
    required int totalAmountKurus,
    int paidAmountKurus = 0,
    bool isSettled = false,
    DateTime? deletedAt,
  }) {
    return PersonalDebt(
      id: id,
      personName: personName,
      direction: direction,
      totalAmountKurus: totalAmountKurus,
      paidAmountKurus: paidAmountKurus,
      isSettled: isSettled,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  Transaction makeTx({
    required String id,
    required String accountId,
    String type = 'expense',
    required int amountKurus,
    required DateTime occurredAt,
    DateTime? deletedAt,
  }) {
    return Transaction(
      id: id,
      accountId: accountId,
      type: type,
      amountKurus: amountKurus,
      occurredAt: occurredAt,
      description: 'Harcama',
      isFixed: false,
      needsReview: false,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  group('debt_plan', () {
    test('user card numbers', () {
      final (account, profile) = cardPair(balanceKurus: -4252528);

      expect(cardEffectiveRate(profile), closeTo(0.0585, 1e-9));
      expect(cardMinimumKurus(account, profile), 1701011);

      final planDebts = planDebtsFrom(
        cards: [(account, profile)],
        loans: const [],
        kmh: const [],
        personal: const [],
      );
      expect(planDebts.length, 1);

      final result = DebtStrategyEngine.simulate(
        debts: [for (final d in planDebts) d.item],
        monthlyExtraBudgetKurus: 0,
        strategy: DebtPayoffStrategy.avalanche,
      );

      expect(result.totalMonths, 3);
      expect(result.totalInterestPaidKurus, 486481);
      expect(result.balanceByMonth.length, 3);
      expect(result.balanceByMonth.last, 0);
      expect(result.paymentByMonth.length, 3);
      expect(result.paymentByMonth, [1701011, 1701011, 1336987]);
    });

    test('extra shortens or keeps months and cuts interest', () {
      final userCard = cardPair(balanceKurus: -4252528);
      final planDebts = planDebtsFrom(
        cards: [userCard],
        loans: const [],
        kmh: const [],
        personal: const [],
      );

      final result = DebtStrategyEngine.simulate(
        debts: [for (final d in planDebts) d.item],
        monthlyExtraBudgetKurus: 200000,
        strategy: DebtPayoffStrategy.avalanche,
      );

      expect(result.totalMonths, 3);
      expect(result.totalInterestPaidKurus, 450697);
      expect(result.balanceByMonth.length, 3);
      expect(result.balanceByMonth.last, 0);
      expect(result.paymentByMonth.length, 3);
    });

    test('minimum trap', () {
      final userTrap = minimumTrap(
        balanceKurus: 4252528,
        effectiveRate: 0.0585,
        minPaymentRate: 0.40,
      );
      expect(userTrap.months, 14);
      expect(userTrap.totalInterestKurus, 680442);

      final lowerMinTrap = minimumTrap(
        balanceKurus: 4000000,
        effectiveRate: 0.0585,
        minPaymentRate: 0.20,
      );
      expect(lowerMinTrap.months, 33);
      expect(lowerMinTrap.totalInterestKurus, 1519028);
    });

    test('best purchase day', () {
      final (_, closing10) = cardPair(balanceKurus: -10000, closingDay: 10);
      expect(bestPurchaseDay(closing10, DateTime(2026, 11, 1)), 11);

      final (_, closing31) = cardPair(balanceKurus: -10000, closingDay: 31);
      expect(bestPurchaseDay(closing31, DateTime(2027, 2, 1)), 1);
    });

    test('period spending', () {
      final (card, profile) = cardPair(
        id: 'card_is',
        balanceKurus: -4252528,
        closingDay: 10,
        dueDay: 20,
      );
      final today = DateTime(2026, 11, 27);
      final txs = [
        makeTx(
          id: 't_before',
          accountId: 'card_is',
          amountKurus: 50000,
          occurredAt: DateTime(2026, 11, 5),
        ),
        makeTx(
          id: 't_in_1',
          accountId: 'card_is',
          amountKurus: 120000,
          occurredAt: DateTime(2026, 11, 12),
        ),
        makeTx(
          id: 't_in_2',
          accountId: 'card_is',
          amountKurus: 85000,
          occurredAt: DateTime(2026, 11, 20),
        ),
        makeTx(
          id: 't_payment',
          accountId: 'card_is',
          type: 'card_payment',
          amountKurus: 100000,
          occurredAt: DateTime(2026, 11, 15),
        ),
        makeTx(
          id: 't_other_account',
          accountId: 'card_other',
          amountKurus: 75000,
          occurredAt: DateTime(2026, 11, 18),
        ),
        makeTx(
          id: 't_deleted',
          accountId: 'card_is',
          amountKurus: 40000,
          occurredAt: DateTime(2026, 11, 19),
          deletedAt: DateTime(2026, 11, 20),
        ),
      ];

      expect(
        periodSpendingKurus(
          card: card,
          profile: profile,
          txs: txs,
          today: today,
        ),
        205000,
      );
    });

    test('planDebtsFrom', () {
      final debts = planDebtsFrom(
        cards: [cardPair(id: 'c1', balanceKurus: -1000000)],
        loans: [
          makeLoan(
            id: 'l1',
            remainingPrincipalKurus: 5000000,
            monthlyInstallmentKurus: 520000,
          ),
          makeLoan(
            id: 'l_closed',
            remainingPrincipalKurus: 500000,
            monthlyInstallmentKurus: 100000,
            isClosed: true,
          ),
        ],
        kmh: [
          kmhPair(
            id: 'k1',
            balanceKurus: -1500000,
            monthlyInterestRate: 0.05,
            kkdfRate: 0.15,
            bsmvRate: 0.15,
          ),
        ],
        personal: [
          makePersonal(
            id: 'p_owed',
            personName: 'Ayşe',
            direction: 'owed_to_me',
            totalAmountKurus: 300000,
          ),
          makePersonal(
            id: 'p_settled',
            personName: 'Mehmet',
            direction: 'i_owe',
            totalAmountKurus: 400000,
            paidAmountKurus: 400000,
            isSettled: true,
          ),
          makePersonal(
            id: 'p_active',
            personName: 'Ali',
            direction: 'i_owe',
            totalAmountKurus: 500000,
            paidAmountKurus: 150000,
          ),
        ],
      );

      expect(debts.map((d) => d.id), ['c1', 'l1', 'k1', 'p_active']);

      final loanDebt = debts.firstWhere((d) => d.id == 'l1');
      expect(loanDebt.kind, DebtKind.loan);
      expect(loanDebt.item.minimumPaymentKurus, 520000);

      final kmhDebt = debts.firstWhere((d) => d.id == 'k1');
      expect(kmhDebt.kind, DebtKind.kmh);
      expect(kmhDebt.item.balanceKurus, 1500000);
      expect(
        kmhDebt.item.minimumPaymentKurus,
        (1500000 * 0.05 * 1.3).round(),
      );

      final personalDebt = debts.firstWhere((d) => d.id == 'p_active');
      expect(personalDebt.kind, DebtKind.personal);
      expect(personalDebt.name, 'Ali');
      expect(personalDebt.item.balanceKurus, 350000);
      expect(personalDebt.item.effectiveMonthlyRate, 0.0);
      expect(personalDebt.item.minimumPaymentKurus, 0);
    });

    test('debt free date', () {
      const result = DebtStrategyResult(
        strategy: DebtPayoffStrategy.avalanche,
        totalMonths: 3,
        totalInterestPaidKurus: 486481,
        totalPaidKurus: 4739009,
        milestones: [],
        reachedCap: false,
      );

      expect(
        debtFreeDate(result, DateTime(2026, 11, 28)),
        DateTime(2027, 2, 28),
      );

      const capped = DebtStrategyResult(
        strategy: DebtPayoffStrategy.avalanche,
        totalMonths: 360,
        totalInterestPaidKurus: 9999999,
        totalPaidKurus: 9999999,
        milestones: [],
        reachedCap: true,
      );
      expect(debtFreeDate(capped, DateTime(2026, 11, 28)), isNull);
    });
  });
}
