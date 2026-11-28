import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';
import 'package:melfi/core/financial_engine/debt_plan.dart';
import 'package:melfi/core/financial_engine/debt_strategy_engine.dart';
import 'package:melfi/core/financial_engine/plan_engine.dart';

void main() {
  final stamp = DateTime(2026, 11, 1);

  MonthFlow flow({
    DateTime? month,
    int incomeKurus = 0,
    int billsKurus = 0,
    int installmentsKurus = 0,
    int loansKurus = 0,
    int cardMinimumKurus = 0,
    int debtExtraKurus = 0,
    int savedKurus = 0,
    int spentKurus = 0,
    bool isEstimate = false,
    bool isFuture = false,
  }) {
    return MonthFlow(
      month: month ?? DateTime(2026, 11, 1),
      incomeKurus: incomeKurus,
      billsKurus: billsKurus,
      installmentsKurus: installmentsKurus,
      loansKurus: loansKurus,
      cardMinimumKurus: cardMinimumKurus,
      debtExtraKurus: debtExtraKurus,
      savedKurus: savedKurus,
      spentKurus: spentKurus,
      isEstimate: isEstimate,
      isFuture: isFuture,
    );
  }

  Budget budget({
    required String id,
    required String categoryId,
    required int limitKurus,
    DateTime? deletedAt,
  }) {
    return Budget(
      id: id,
      categoryId: categoryId,
      yearMonth: '2026-11',
      limitKurus: limitKurus,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  PlanDebt debt({
    required String id,
    required DebtKind kind,
    required int balanceKurus,
    int minimumPaymentKurus = 0,
  }) {
    return PlanDebt(
      id: id,
      name: id,
      kind: kind,
      item: StrategyDebtItem(
        id: id,
        name: id,
        balanceKurus: balanceKurus,
        effectiveMonthlyRate: 0.05,
        minimumPaymentKurus: minimumPaymentKurus,
      ),
    );
  }

  (Account, CreditCardProfile) cardPair({
    String id = 'card_is',
    String name = 'İş Bankası',
    required int balanceKurus,
    required int creditLimitKurus,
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
      closingDay: 10,
      dueDay: 20,
      minPaymentRate: 0.40,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
      kkdfRate: 0.15,
      bsmvRate: 0.15,
      updatedAt: stamp,
    );
    return (account, profile);
  }

  PurchaseQueueData queueItem({
    String id = 'q1',
    String name = 'Kulaklık',
    int amountKurus = 500000,
    required DateTime addedAt,
    DateTime? postponedUntil,
  }) {
    return PurchaseQueueData(
      id: id,
      name: name,
      amountKurus: amountKurus,
      addedAt: addedAt,
      postponedUntil: postponedUntil,
      updatedAt: stamp,
    );
  }

  group('plan_engine', () {
    test('user case', () {
      final current = flow(
        incomeKurus: 1200000,
        billsKurus: 111500,
        cardMinimumKurus: 1701011,
      );
      final userCardDebt = debt(
        id: 'card_is',
        kind: DebtKind.card,
        balanceKurus: 4252528,
        minimumPaymentKurus: 1701011,
      );

      final required = requiredMonthlyKurus(current, const []);
      expect(required, 1812511);
      expect(emergencyTargetKurus(required), 10875066);
      expect(
        roadmapStep(
          incomeKurus: 1200000,
          requiredKurus: required,
          emergencyKurus: 0,
          debts: [userCardDebt],
        ),
        1,
      );

      final split = splitSalary(
        incomeKurus: 1200000,
        current: current,
        effectiveBudgets: const [],
        emergencyKurus: 0,
        debts: [userCardDebt],
      );
      expect(split.incomeKurus, 1200000);
      expect(split.needsTargetKurus, 600000);
      expect(split.needsActualKurus, 1812511);
      expect(split.wantsTargetKurus, 360000);
      expect(split.wantsActualKurus, 0);
      expect(split.deficitKurus, 612511);
      expect(split.shareKurus, 0);
      expect(split.step, 1);
      expect(split.shareDestination, 'none');
    });

    test('budgets split into needs and wants', () {
      final current = flow(
        billsKurus: 100000,
        installmentsKurus: 50000,
        loansKurus: 200000,
        cardMinimumKurus: 150000,
      );
      final budgets = [
        budget(id: 'b1', categoryId: 'cat_exp_market', limitKurus: 300000),
        budget(id: 'b2', categoryId: 'cat_exp_transport', limitKurus: 100000),
        budget(id: 'b3', categoryId: 'cat_exp_dining', limitKurus: 150000),
        budget(id: 'b4', categoryId: 'cat_exp_custom', limitKurus: 50000),
        budget(
          id: 'b5',
          categoryId: 'cat_exp_health',
          limitKurus: 999999,
          deletedAt: stamp,
        ),
      ];

      expect(
        needCategoryIds,
        const {
          'cat_exp_market',
          'cat_exp_housing',
          'cat_exp_bills',
          'cat_exp_transport',
          'cat_exp_health',
        },
      );
      expect(requiredMonthlyKurus(current, budgets), 900000);
      expect(wantsBudgetKurus(budgets), 200000);
    });

    test('steps', () {
      const income = 5000000;
      const required = 1000000;
      final cardDebt = debt(
        id: 'c1',
        kind: DebtKind.card,
        balanceKurus: 500000,
      );
      final kmhDebt = debt(
        id: 'k1',
        kind: DebtKind.kmh,
        balanceKurus: 200000,
      );
      final zeroCardDebt = debt(
        id: 'c0',
        kind: DebtKind.card,
        balanceKurus: 0,
      );
      final loanDebt = debt(
        id: 'l1',
        kind: DebtKind.loan,
        balanceKurus: 800000,
      );
      final personalDebt = debt(
        id: 'p1',
        kind: DebtKind.personal,
        balanceKurus: 100000,
      );

      expect(
        roadmapStep(
          incomeKurus: income,
          requiredKurus: required,
          emergencyKurus: 0,
          debts: [cardDebt],
        ),
        2,
      );
      expect(
        roadmapStep(
          incomeKurus: income,
          requiredKurus: required,
          emergencyKurus: 1000000,
          debts: [cardDebt],
        ),
        3,
      );
      expect(
        roadmapStep(
          incomeKurus: income,
          requiredKurus: required,
          emergencyKurus: 1000000,
          debts: [kmhDebt],
        ),
        3,
      );
      expect(
        roadmapStep(
          incomeKurus: income,
          requiredKurus: required,
          emergencyKurus: 1000000,
          debts: [zeroCardDebt, loanDebt],
        ),
        4,
      );
      expect(
        roadmapStep(
          incomeKurus: income,
          requiredKurus: required,
          emergencyKurus: 6000000,
          debts: [loanDebt],
        ),
        5,
      );
      expect(
        roadmapStep(
          incomeKurus: income,
          requiredKurus: required,
          emergencyKurus: 6000000,
          debts: [personalDebt],
        ),
        5,
      );
      expect(
        roadmapStep(
          incomeKurus: income,
          requiredKurus: required,
          emergencyKurus: 6000000,
          debts: const [],
        ),
        6,
      );
    });

    test('flex vs strict', () {
      final current = flow(
        incomeKurus: 10000000,
        billsKurus: 2000000,
        cardMinimumKurus: 1000000,
      );

      final flex = splitSalary(
        incomeKurus: 10000000,
        current: current,
        effectiveBudgets: const [],
        emergencyKurus: 0,
        debts: const [],
        mode: PlanMode.flex,
      );
      expect(flex.needsTargetKurus, 5000000);
      expect(flex.needsActualKurus, 3000000);
      expect(flex.wantsTargetKurus, 3000000);
      expect(flex.wantsActualKurus, 0);
      expect(flex.shareKurus, 2000000);
      expect(flex.deficitKurus, 0);
      expect(flex.step, 2);
      expect(flex.shareDestination, 'emergency');

      final strict = splitSalary(
        incomeKurus: 10000000,
        current: current,
        effectiveBudgets: const [],
        emergencyKurus: 0,
        debts: const [],
        mode: PlanMode.strict,
      );
      expect(strict.needsTargetKurus, 5000000);
      expect(strict.needsActualKurus, 2000000);
      expect(strict.wantsTargetKurus, 3000000);
      expect(strict.wantsActualKurus, 0);
      expect(strict.shareKurus, 1000000);
      expect(strict.deficitKurus, 0);
      expect(strict.step, 2);
      expect(strict.shareDestination, 'emergency');
    });

    test('share destination matches active step', () {
      final current = flow(incomeKurus: 5000000, billsKurus: 1000000);
      final cardDebt = debt(
        id: 'c1',
        kind: DebtKind.card,
        balanceKurus: 500000,
      );
      final loanDebt = debt(
        id: 'l1',
        kind: DebtKind.loan,
        balanceKurus: 500000,
      );

      expect(
        splitSalary(
          incomeKurus: 5000000,
          current: current,
          effectiveBudgets: const [],
          emergencyKurus: 0,
          debts: const [],
        ).shareDestination,
        'emergency',
      );
      expect(
        splitSalary(
          incomeKurus: 5000000,
          current: current,
          effectiveBudgets: const [],
          emergencyKurus: 1000000,
          debts: [cardDebt],
        ).shareDestination,
        'debt',
      );
      expect(
        splitSalary(
          incomeKurus: 5000000,
          current: current,
          effectiveBudgets: const [],
          emergencyKurus: 1000000,
          debts: [loanDebt],
        ).shareDestination,
        'emergency',
      );
      expect(
        splitSalary(
          incomeKurus: 5000000,
          current: current,
          effectiveBudgets: const [],
          emergencyKurus: 6000000,
          debts: [loanDebt],
        ).shareDestination,
        'debt',
      );
      expect(
        splitSalary(
          incomeKurus: 5000000,
          current: current,
          effectiveBudgets: const [],
          emergencyKurus: 6000000,
          debts: const [],
        ).shareDestination,
        'goals',
      );
    });

    test('health', () {
      final metrics = healthMetrics(
        incomeKurus: 1200000,
        current: flow(
          incomeKurus: 1200000,
          billsKurus: 111500,
          installmentsKurus: 0,
          loansKurus: 0,
          cardMinimumKurus: 1701011,
        ),
        savedThisMonthKurus: 240000,
        emergencyKurus: 1812511,
        requiredKurus: 1812511,
        cards: [
          cardPair(balanceKurus: -4252528, creditLimitKurus: 31210000),
        ],
      );

      expect(metrics, hasLength(5));
      expect(metrics.map((m) => m.title).toList(), [
        'Birikim oranı',
        'Acil fon',
        'Taksit yükü',
        'Borç / gelir',
        'Kart kullanımı',
      ]);

      final savings = metrics[0];
      expect(savings.valueText, '%20,0');
      expect(savings.level, HealthLevel.good);

      final emergency = metrics[1];
      expect(emergency.valueText, '1,0 ay');
      expect(emergency.level, HealthLevel.watch);

      final installmentLoad = metrics[2];
      expect(installmentLoad.valueText, '%0,0');
      expect(installmentLoad.level, HealthLevel.good);

      final debtToIncome = metrics[3];
      expect(debtToIncome.level, HealthLevel.risky);

      final cardUsage = metrics[4];
      expect(cardUsage.valueText, '%13,6');
      expect(cardUsage.level, HealthLevel.good);

      final zeroIncome = healthMetrics(
        incomeKurus: 0,
        current: flow(),
        savedThisMonthKurus: 50000,
        emergencyKurus: 0,
        requiredKurus: 0,
        cards: const [],
      );
      expect(zeroIncome[0].title, 'Birikim oranı');
      expect(zeroIncome[0].valueText, '—');
      expect(zeroIncome[0].level, HealthLevel.unknown);
      expect(zeroIncome[1].title, 'Acil fon');
      expect(zeroIncome[1].valueText, '—');
      expect(zeroIncome[1].level, HealthLevel.unknown);
      expect(zeroIncome[2].title, 'Taksit yükü');
      expect(zeroIncome[2].valueText, '—');
      expect(zeroIncome[2].level, HealthLevel.unknown);
      expect(zeroIncome[3].title, 'Borç / gelir');
      expect(zeroIncome[3].valueText, '—');
      expect(zeroIncome[3].level, HealthLevel.unknown);
      expect(zeroIncome[4].title, 'Kart kullanımı');
      expect(zeroIncome[4].valueText, '—');
      expect(zeroIncome[4].level, HealthLevel.unknown);
    });

    test('health thresholds and inactive cards', () {
      // Watch thresholds: savings 10%, emergency 1mo, installments 35%,
      // debt/income 50%, card usage 70%.
      final watchMetrics = healthMetrics(
        incomeKurus: 1000000,
        current: flow(
          incomeKurus: 1000000,
          installmentsKurus: 150000,
          loansKurus: 200000,
          cardMinimumKurus: 150000,
        ),
        savedThisMonthKurus: 100000,
        emergencyKurus: 500000,
        requiredKurus: 500000,
        cards: [
          cardPair(id: 'c_active', balanceKurus: -700000, creditLimitKurus: 1000000),
          cardPair(
            id: 'c_archived',
            balanceKurus: -900000,
            creditLimitKurus: 1000000,
            isArchived: true,
          ),
          cardPair(
            id: 'c_deleted',
            balanceKurus: -900000,
            creditLimitKurus: 1000000,
            deletedAt: stamp,
          ),
        ],
      );
      expect(watchMetrics[0].level, HealthLevel.watch);
      expect(watchMetrics[1].level, HealthLevel.watch);
      expect(watchMetrics[2].level, HealthLevel.watch);
      expect(watchMetrics[3].level, HealthLevel.watch);
      expect(watchMetrics[4].valueText, '%70,0');
      expect(watchMetrics[4].level, HealthLevel.watch);

      // Risky thresholds: savings <10%, emergency <1mo, installments >35%,
      // debt/income >50%, card usage >70%.
      final riskyMetrics = healthMetrics(
        incomeKurus: 1000000,
        current: flow(
          incomeKurus: 1000000,
          installmentsKurus: 200000,
          loansKurus: 200000,
          cardMinimumKurus: 150000,
        ),
        savedThisMonthKurus: 90000,
        emergencyKurus: 499999,
        requiredKurus: 500000,
        cards: [
          cardPair(balanceKurus: -710000, creditLimitKurus: 1000000),
        ],
      );
      expect(riskyMetrics[0].level, HealthLevel.risky);
      expect(riskyMetrics[1].level, HealthLevel.risky);
      expect(riskyMetrics[2].level, HealthLevel.risky);
      expect(riskyMetrics[3].level, HealthLevel.risky);
      expect(riskyMetrics[4].level, HealthLevel.risky);

      // Good thresholds for emergency >= 6 months and debt/income <= 36%.
      final goodMetrics = healthMetrics(
        incomeKurus: 1000000,
        current: flow(
          incomeKurus: 1000000,
          installmentsKurus: 100000,
          loansKurus: 100000,
          cardMinimumKurus: 160000,
        ),
        savedThisMonthKurus: 250000,
        emergencyKurus: 3000000,
        requiredKurus: 500000,
        cards: [
          cardPair(balanceKurus: -300000, creditLimitKurus: 1000000),
        ],
      );
      expect(goodMetrics[0].level, HealthLevel.good);
      expect(goodMetrics[1].valueText, '6,0 ay');
      expect(goodMetrics[1].level, HealthLevel.good);
      expect(goodMetrics[2].level, HealthLevel.good);
      expect(goodMetrics[3].level, HealthLevel.good);
      expect(goodMetrics[4].level, HealthLevel.good);
    });

    test('overrunning needs and wants shrink share and clamp at zero', () {
      final current = flow(
        incomeKurus: 1000000,
        billsKurus: 600000, // needs > 50% (500000)
        loansKurus: 50000,
      );
      final budgets = [
        budget(id: 'b_want', categoryId: 'cat_exp_dining', limitKurus: 320000),
      ];

      final flex = splitSalary(
        incomeKurus: 1000000,
        current: current,
        effectiveBudgets: budgets,
        emergencyKurus: 0,
        debts: const [],
        mode: PlanMode.flex,
      );
      // required = 650000, wants = 320000, share = 1000000 - 650000 - 320000 = 30000
      expect(flex.needsActualKurus, 650000);
      expect(flex.wantsActualKurus, 320000);
      expect(flex.shareKurus, 30000);

      final strict = splitSalary(
        incomeKurus: 1000000,
        current: current,
        effectiveBudgets: budgets,
        emergencyKurus: 0,
        debts: const [],
        mode: PlanMode.strict,
      );
      // needsActual = 600000 (> 500000), wants = 320000 (> 300000), loans = 50000
      // share = 1000000 - 600000 - 320000 - 50000 = 30000
      expect(strict.needsActualKurus, 600000);
      expect(strict.shareKurus, 30000);

      // Huge wants overrun clamps share at 0 even when income >= required.
      final clamped = splitSalary(
        incomeKurus: 1000000,
        current: current,
        effectiveBudgets: [
          budget(id: 'b_huge', categoryId: 'cat_exp_shopping', limitKurus: 900000),
        ],
        emergencyKurus: 0,
        debts: const [],
      );
      expect(clamped.deficitKurus, 0);
      expect(clamped.shareKurus, 0);
      expect(clamped.step, 2);
    });

    test('queue dates', () {
      final oct29 = queueItem(addedAt: DateTime(2026, 10, 29));
      expect(isQueueItemReady(oct29, DateTime(2026, 11, 28, 0, 0)), isTrue);
      expect(queueDaysLeft(oct29, DateTime(2026, 11, 28, 0, 0)), 0);

      final oct30 = queueItem(addedAt: DateTime(2026, 10, 30));
      expect(isQueueItemReady(oct30, DateTime(2026, 11, 28, 0, 0)), isFalse);
      expect(queueDaysLeft(oct30, DateTime(2026, 11, 28, 0, 0)), 1);
      expect(queueDaysLeft(oct30, DateTime(2026, 11, 28, 12, 0)), 1);

      final todayItem = queueItem(addedAt: DateTime(2026, 11, 28, 10, 30));
      expect(queueDaysLeft(todayItem, DateTime(2026, 11, 28, 10, 30)), 30);

      final postponed = queueItem(
        addedAt: DateTime(2026, 10, 29),
        postponedUntil: DateTime(2026, 12, 28),
      );
      expect(isQueueItemReady(postponed, DateTime(2026, 12, 1)), isFalse);
      expect(queueDaysLeft(postponed, DateTime(2026, 12, 1)), 27);
      expect(isQueueItemReady(postponed, DateTime(2026, 12, 28)), isTrue);
      expect(queueDaysLeft(postponed, DateTime(2026, 12, 28)), 0);
    });

    test('earliest month', () {
      final projection = [
        flow(
          month: DateTime(2026, 11, 1),
          incomeKurus: 10000,
          billsKurus: 15000,
        ), // free -5000
        flow(
          month: DateTime(2026, 12, 1),
          incomeKurus: 30000,
        ), // free 30000
        flow(
          month: DateTime(2027, 1, 1),
          incomeKurus: 30000,
        ), // free 30000
        flow(
          month: DateTime(2027, 2, 1),
          incomeKurus: 30000,
        ), // free 30000
      ];

      expect(
        earliestAffordableMonth(50000, projection),
        DateTime(2027, 1, 1),
      );
      expect(earliestAffordableMonth(1000000000, projection), isNull);
      expect(earliestAffordableMonth(50000, const []), isNull);
    });
  });
}
