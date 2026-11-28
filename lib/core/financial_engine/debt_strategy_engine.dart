/// Strateji simülasyonuna giren tekil borç kalemi (kart, kredi, KMH, şahsi borç).
class StrategyDebtItem {
  const StrategyDebtItem({
    required this.id,
    required this.name,
    required this.balanceKurus,
    required this.effectiveMonthlyRate,
    required this.minimumPaymentKurus,
  });

  final String id;
  final String name;
  final int balanceKurus;

  /// KKDF + BSMV dahil aylık efektif faiz oranı.
  final double effectiveMonthlyRate;
  final int minimumPaymentKurus;
}

enum DebtPayoffStrategy {
  avalanche(
    'Çığ (Avalanche)',
    'En yüksek faizli borçtan başlar; toplam faizi minimize eder.',
  ),
  snowball(
    'Kartopu (Snowball)',
    'En küçük bakiyeli borçtan başlar; hızlı motivasyon sağlar.',
  );

  const DebtPayoffStrategy(this.title, this.description);

  final String title;
  final String description;
}

class DebtPayoffMilestone {
  const DebtPayoffMilestone({
    required this.debtId,
    required this.debtName,
    required this.paidOffMonth,
    required this.totalInterestPaidKurus,
  });

  final String debtId;
  final String debtName;
  final int paidOffMonth;
  final int totalInterestPaidKurus;
}

class DebtStrategyResult {
  const DebtStrategyResult({
    required this.strategy,
    required this.totalMonths,
    required this.totalInterestPaidKurus,
    required this.totalPaidKurus,
    required this.milestones,
    required this.reachedCap,
    this.balanceByMonth = const [],
    this.paymentByMonth = const [],
  });

  final DebtPayoffStrategy strategy;
  final int totalMonths;
  final int totalInterestPaidKurus;
  final int totalPaidKurus;
  final List<DebtPayoffMilestone> milestones;
  final bool reachedCap;

  /// Her ayın sonunda kalan toplam borç bakiyesi (1..totalMonths).
  final List<int> balanceByMonth;

  /// Her ayda yapılan toplam borç ödemesi (1..totalMonths).
  final List<int> paymentByMonth;
}

class DebtStrategyComparison {
  const DebtStrategyComparison({
    required this.avalanche,
    required this.snowball,
  });

  final DebtStrategyResult avalanche;
  final DebtStrategyResult snowball;

  /// Çığ yönteminin Kartopu'na kıyasla sağladığı faiz tasarrufu (kuruş).
  int get avalancheInterestSavingsKurus =>
      (snowball.totalInterestPaidKurus - avalanche.totalInterestPaidKurus);
}

class MonthlyCashFlowSummary {
  const MonthlyCashFlowSummary({
    required this.totalIncomeKurus,
    required this.fixedExpensesKurus,
    required this.variableExpensesKurus,
    required this.debtObligationsKurus,
    required this.savingsAllocatedKurus,
  });

  final int totalIncomeKurus;
  final int fixedExpensesKurus;
  final int variableExpensesKurus;
  final int debtObligationsKurus;
  final int savingsAllocatedKurus;

  int get totalOutflowKurus =>
      fixedExpensesKurus + variableExpensesKurus + debtObligationsKurus;

  int get freeCashFlowKurus => totalIncomeKurus - totalOutflowKurus;

  int get netUnallocatedKurus => freeCashFlowKurus - savingsAllocatedKurus;

  double get debtToIncomeRatio =>
      totalIncomeKurus <= 0 ? 0.0 : debtObligationsKurus / totalIncomeKurus;

  double get savingsRate =>
      totalIncomeKurus <= 0 ? 0.0 : savingsAllocatedKurus / totalIncomeKurus;
}

/// Çığ (Avalanche) vs Kartopu (Snowball) borç kapatma simülasyon motoru.
class DebtStrategyEngine {
  const DebtStrategyEngine._();

  static const int _maxMonths = 360;

  static DebtStrategyComparison compareStrategies({
    required List<StrategyDebtItem> debts,
    required int monthlyExtraBudgetKurus,
  }) {
    return DebtStrategyComparison(
      avalanche: simulate(
        debts: debts,
        monthlyExtraBudgetKurus: monthlyExtraBudgetKurus,
        strategy: DebtPayoffStrategy.avalanche,
      ),
      snowball: simulate(
        debts: debts,
        monthlyExtraBudgetKurus: monthlyExtraBudgetKurus,
        strategy: DebtPayoffStrategy.snowball,
      ),
    );
  }

  static DebtStrategyResult simulate({
    required List<StrategyDebtItem> debts,
    required int monthlyExtraBudgetKurus,
    required DebtPayoffStrategy strategy,
  }) {
    final activeDebts = debts.where((d) => d.balanceKurus > 0).toList();
    if (activeDebts.isEmpty) {
      return DebtStrategyResult(
        strategy: strategy,
        totalMonths: 0,
        totalInterestPaidKurus: 0,
        totalPaidKurus: 0,
        milestones: const [],
        reachedCap: false,
      );
    }

    final balances = <String, int>{
      for (final d in activeDebts) d.id: d.balanceKurus,
    };
    final interestByDebt = <String, int>{for (final d in activeDebts) d.id: 0};
    final milestones = <DebtPayoffMilestone>[];
    final paidOffIds = <String>{};
    final balanceByMonth = <int>[];
    final paymentByMonth = <int>[];

    // Toplam aylık sabit borç bütçesi = başlangıç asgari ödemeler + ek bütçe.
    // Bir borç kapandığında onun asgarisi diğer borçlara kartopu/çığ olarak aktarılır!
    final totalMonthlyBudget =
        activeDebts.fold<int>(0, (sum, d) => sum + d.minimumPaymentKurus) +
        (monthlyExtraBudgetKurus > 0 ? monthlyExtraBudgetKurus : 0);

    var month = 0;
    var totalInterest = 0;
    var totalPaid = 0;

    while (paidOffIds.length < activeDebts.length && month < _maxMonths) {
      month++;
      var paidThisMonth = 0;

      // 1. Aylık faiz tahakkuku
      for (final d in activeDebts) {
        if (paidOffIds.contains(d.id)) continue;
        final current = balances[d.id]!;
        final interest = (current * d.effectiveMonthlyRate).round();
        balances[d.id] = current + interest;
        interestByDebt[d.id] = interestByDebt[d.id]! + interest;
        totalInterest += interest;
      }

      var remainingBudget = totalMonthlyBudget;

      // 2. Önce aktif borçların asgari ödemelerini yap
      for (final d in activeDebts) {
        if (paidOffIds.contains(d.id)) continue;
        final bal = balances[d.id]!;
        final minPay = d.minimumPaymentKurus.clamp(0, bal);
        final actualPay = minPay.clamp(0, remainingBudget);
        balances[d.id] = bal - actualPay;
        remainingBudget -= actualPay;
        paidThisMonth += actualPay;
        totalPaid += actualPay;

        if (balances[d.id] == 0) {
          paidOffIds.add(d.id);
          milestones.add(
            DebtPayoffMilestone(
              debtId: d.id,
              debtName: d.name,
              paidOffMonth: month,
              totalInterestPaidKurus: interestByDebt[d.id]!,
            ),
          );
        }
      }

      // 3. Kalan ekstra bütçeyi strateji önceliğine göre dağıt
      if (remainingBudget > 0) {
        final prioritized =
            activeDebts.where((d) => !paidOffIds.contains(d.id)).toList()
              ..sort((a, b) {
                if (strategy == DebtPayoffStrategy.avalanche) {
                  final rateCmp = b.effectiveMonthlyRate.compareTo(
                    a.effectiveMonthlyRate,
                  );
                  if (rateCmp != 0) return rateCmp;
                  return balances[a.id]!.compareTo(balances[b.id]!);
                } else {
                  final balCmp = balances[a.id]!.compareTo(balances[b.id]!);
                  if (balCmp != 0) return balCmp;
                  return b.effectiveMonthlyRate.compareTo(
                    a.effectiveMonthlyRate,
                  );
                }
              });

        for (final d in prioritized) {
          if (remainingBudget <= 0) break;
          final bal = balances[d.id]!;
          final extraPay = remainingBudget.clamp(0, bal);
          balances[d.id] = bal - extraPay;
          remainingBudget -= extraPay;
          paidThisMonth += extraPay;
          totalPaid += extraPay;

          if (balances[d.id] == 0) {
            paidOffIds.add(d.id);
            milestones.add(
              DebtPayoffMilestone(
                debtId: d.id,
                debtName: d.name,
                paidOffMonth: month,
                totalInterestPaidKurus: interestByDebt[d.id]!,
              ),
            );
          }
        }
      }

      paymentByMonth.add(paidThisMonth);
      balanceByMonth.add(balances.values.fold<int>(0, (sum, b) => sum + b));
    }

    return DebtStrategyResult(
      strategy: strategy,
      totalMonths: month,
      totalInterestPaidKurus: totalInterest,
      totalPaidKurus: totalPaid,
      milestones: milestones,
      reachedCap: paidOffIds.length < activeDebts.length,
      balanceByMonth: balanceByMonth,
      paymentByMonth: paymentByMonth,
    );
  }
}
