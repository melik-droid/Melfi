import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/financial_engine/credit_card_engine.dart';
import 'package:melfi/core/financial_engine/debt_strategy_engine.dart';
import 'package:melfi/core/financial_engine/kmh_engine.dart';
import 'package:melfi/core/financial_engine/loan_engine.dart';
import 'package:melfi/core/utils/money.dart';

void main() {
  group('MoneyUtils', () {
    test('parses Turkish and US currency strings accurately to kurus', () {
      expect(MoneyUtils.parseToKurus('1.250,75'), 125075);
      expect(MoneyUtils.parseToKurus('-450,00 TL'), -45000);
      expect(MoneyUtils.parseToKurus('1,250.75'), 125075);
      expect(MoneyUtils.parseToKurus('99,5'), 9950);
      expect(MoneyUtils.parseToKurus('₺10.000'), 1000000);
    });

    test('produces deterministic import hashes', () {
      final h1 = MoneyUtils.buildImportHash(
        accountId: 'acc1',
        date: DateTime(2026, 11, 20),
        amountKurus: 15000,
        description: '  MIGROS   TICARET  ',
      );
      final h2 = MoneyUtils.buildImportHash(
        accountId: 'acc1',
        date: DateTime(2026, 11, 20),
        amountKurus: 15000,
        description: 'migros ticaret',
      );
      expect(h1, equals(h2));
    });
  });

  group('CreditCardEngine', () {
    test('installments sum exactly to original kurus without rounding drift', () {
      final items = CreditCardEngine.generateInstallments(
        totalKurus: 100000, // 1.000,00 TL
        installmentCount: 3,
        purchaseDate: DateTime(2026, 11, 10),
        closingDay: 15,
        dueDay: 25,
      );
      expect(items.length, 3);
      final sum = items.fold<int>(0, (s, e) => s + e.amountKurus);
      expect(sum, 100000);
      expect(items.first.amountKurus, 33334);
      expect(items[1].amountKurus, 33333);
    });

    test('statement period rolls to next month after closing day', () {
      final beforeClosing = CreditCardEngine.statementPeriodForDate(
        referenceDate: DateTime(2026, 11, 10),
        closingDay: 15,
        dueDay: 25,
      );
      expect(beforeClosing.closingDate, DateTime(2026, 11, 15));
      expect(beforeClosing.dueDate, DateTime(2026, 11, 25));

      final afterClosing = CreditCardEngine.statementPeriodForDate(
        referenceDate: DateTime(2026, 11, 18),
        closingDay: 15,
        dueDay: 25,
      );
      expect(afterClosing.closingDate, DateTime(2026, 12, 15));
      expect(afterClosing.dueDate, DateTime(2026, 12, 25));
    });

    test('simulates zero interest when paid in full', () {
      final sim = CreditCardEngine.simulatePayment(
        statementBalanceKurus: 2000000, // 20.000 TL
        paymentAmountKurus: 2000000,
        minPaymentRate: 0.40,
      );
      expect(sim.isPaidInFull, isTrue);
      expect(sim.totalInterestAndTaxKurus, 0);
      expect(sim.nextCycleProjectedRolloverKurus, 0);
    });

    test('calculates contractual interest + KKDF + BSMV when minimum is paid', () {
      // 10.000 TL ekstre, %40 asgari (4.000 TL) ödenirse 6.000 TL devreder.
      // %4,50 akdi faiz = 270 TL; KKDF %15 = 40,50 TL; BSMV %15 = 40,50 TL -> Toplam 351 TL
      final sim = CreditCardEngine.simulatePayment(
        statementBalanceKurus: 1000000,
        paymentAmountKurus: 400000,
        minPaymentRate: 0.40,
        monthlyContractualRate: 0.045,
        monthlyOverdueRate: 0.048,
        kkdfRate: 0.15,
        bsmvRate: 0.15,
      );
      expect(sim.isMinimumMet, isTrue);
      expect(sim.remainingPrincipalKurus, 600000);
      expect(sim.contractualInterestKurus, 27000);
      expect(sim.overdueInterestKurus, 0);
      expect(sim.kkdfKurus, 4050);
      expect(sim.bsmvKurus, 4050);
      expect(sim.totalInterestAndTaxKurus, 35100);
    });

    test('applies overdue interest on unpaid minimum portion', () {
      final sim = CreditCardEngine.simulatePayment(
        statementBalanceKurus: 1000000,
        paymentAmountKurus: 100000, // Asgari 4.000 TL iken 1.000 TL ödenmiş
        minPaymentRate: 0.40,
        monthlyContractualRate: 0.045,
        monthlyOverdueRate: 0.048,
        kkdfRate: 0.15,
        bsmvRate: 0.15,
      );
      expect(sim.isMinimumMet, isFalse);
      // 3.000 TL'ye gecikme (%4,80 = 144 TL), 6.000 TL'ye akdi (%4,50 = 270 TL)
      expect(sim.overdueInterestKurus, 14400);
      expect(sim.contractualInterestKurus, 27000);
      expect(sim.kkdfKurus, 6210);
      expect(sim.bsmvKurus, 6210);
    });
  });

  group('LoanEngine', () {
    test('amortizes consumer loan down to exact zero remaining principal', () {
      final schedule = LoanEngine.generateSchedule(
        principalKurus: 10000000, // 100.000 TL
        monthlyInterestRate: 0.0399,
        termMonths: 12,
        firstDueDate: DateTime(2026, 12, 15),
        kkdfRate: 0.15,
        bsmvRate: 0.15,
      );
      expect(schedule.rows.length, 12);
      expect(schedule.rows.last.remainingPrincipalKurus, 0);
      final principalSum =
          schedule.rows.fold<int>(0, (s, r) => s + r.principalKurus);
      expect(principalSum, 10000000);
      expect(schedule.totalTaxKurus, greaterThan(0));
    });

    test('mortgage loan applies zero KKDF and BSMV', () {
      final schedule = LoanEngine.generateSchedule(
        principalKurus: 50000000,
        monthlyInterestRate: 0.028,
        termMonths: 24,
        firstDueDate: DateTime(2026, 12, 1),
        kkdfRate: LoanType.mortgage.defaultKkdfRate,
        bsmvRate: LoanType.mortgage.defaultBsmvRate,
      );
      expect(schedule.totalTaxKurus, 0);
      expect(schedule.rows.last.remainingPrincipalKurus, 0);
    });

    test('extra principal payment reduces interest cost and term', () {
      final sim = LoanEngine.simulateExtraPrincipalPayment(
        currentRemainingPrincipalKurus: 10000000,
        remainingMonths: 24,
        extraPaymentKurus: 3000000,
        monthlyInterestRate: 0.04,
        nextDueDate: DateTime(2026, 12, 1),
      );
      expect(sim.interestAndTaxSavedKurus, greaterThan(0));
      expect(sim.monthsSaved, greaterThan(0));
    });
  });

  group('KmhEngine', () {
    test('computes daily overdraft interest + KKDF + BSMV accurately', () {
      // 30 gün boyunca sabit -10.000 TL bakiye, aylık %5 faiz -> 500 TL brüt faiz
      // KKDF %15 = 75 TL, BSMV %15 = 75 TL -> Toplam 650 TL
      final result = KmhEngine.calculatePeriodAccrual(
        periodStart: DateTime(2026, 11, 1),
        periodEnd: DateTime(2026, 11, 30),
        balanceHistory: [
          KmhBalancePoint(date: DateTime(2026, 11, 1), balanceKurus: -1000000),
        ],
        monthlyRate: 0.05,
        kkdfRate: 0.15,
        bsmvRate: 0.15,
      );
      expect(result.daysInOverdraft, 30);
      expect(result.grossInterestKurus, 50000);
      expect(result.kkdfKurus, 7500);
      expect(result.bsmvKurus, 7500);
      expect(result.totalCostKurus, 65000);
    });
  });

  group('DebtStrategyEngine', () {
    test('avalanche saves interest compared to snowball on high-rate larger debt', () {
      final comparison = DebtStrategyEngine.compareStrategies(
        debts: const [
          StrategyDebtItem(
            id: 'small_low',
            name: 'Şahsi Borç',
            balanceKurus: 1000000, // 10.000 TL
            effectiveMonthlyRate: 0.0,
            minimumPaymentKurus: 150000,
          ),
          StrategyDebtItem(
            id: 'big_high',
            name: 'Kredi Kartı',
            balanceKurus: 3000000, // 30.000 TL
            effectiveMonthlyRate: 0.0585, // %4,5 * 1,30 vergi dahil
            minimumPaymentKurus: 400000,
          ),
        ],
        monthlyExtraBudgetKurus: 500000, // Aylık +5.000 TL ek bütçe
      );
      expect(comparison.avalanche.reachedCap, isFalse);
      expect(comparison.snowball.reachedCap, isFalse);
      expect(
        comparison.avalanche.totalInterestPaidKurus,
        lessThan(comparison.snowball.totalInterestPaidKurus),
      );
      expect(comparison.avalancheInterestSavingsKurus, greaterThan(0));
    });
  });
}
