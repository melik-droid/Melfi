import '../constants/tr_finance_defaults.dart';

/// KMH (Ek Hesap) günlük bakiye noktası.
/// Negatif `balanceKurus` değeri ek hesap kullanımını (borcu) temsil eder.
class KmhBalancePoint {
  const KmhBalancePoint({required this.date, required this.balanceKurus});

  final DateTime date;
  final int balanceKurus;
}

class KmhAccrualResult {
  const KmhAccrualResult({
    required this.daysInOverdraft,
    required this.peakOverdraftKurus,
    required this.averageOverdraftKurus,
    required this.grossInterestKurus,
    required this.kkdfKurus,
    required this.bsmvKurus,
    required this.totalCostKurus,
    required this.currentDailyCostKurus,
  });

  final int daysInOverdraft;
  final int peakOverdraftKurus;
  final int averageOverdraftKurus;
  final int grossInterestKurus;
  final int kkdfKurus;
  final int bsmvKurus;
  final int totalCostKurus;
  final int currentDailyCostKurus;
}

/// KMH / Ek Hesap günlük faiz ve KKDF/BSMV hesaplama motoru.
class KmhEngine {
  const KmhEngine._();

  /// [periodStart] (dahil) ile [periodEnd] (dahil) arasındaki günlük eksi bakiyelere
  /// göre biriken faiz, KKDF ve BSMV maliyetini hesaplar.
  static KmhAccrualResult calculatePeriodAccrual({
    required DateTime periodStart,
    required DateTime periodEnd,
    required List<KmhBalancePoint> balanceHistory,
    double monthlyRate = TrFinanceDefaults.kmhDefaultMonthlyRate,
    double kkdfRate = TrFinanceDefaults.kkdfRate,
    double bsmvRate = TrFinanceDefaults.bsmvRate,
    int dayBasis = TrFinanceDefaults.bankingMonthDays,
  }) {
    final start = DateTime(
      periodStart.year,
      periodStart.month,
      periodStart.day,
    );
    final end = DateTime(periodEnd.year, periodEnd.month, periodEnd.day);
    if (end.isBefore(start) || balanceHistory.isEmpty) {
      return const KmhAccrualResult(
        daysInOverdraft: 0,
        peakOverdraftKurus: 0,
        averageOverdraftKurus: 0,
        grossInterestKurus: 0,
        kkdfKurus: 0,
        bsmvKurus: 0,
        totalCostKurus: 0,
        currentDailyCostKurus: 0,
      );
    }

    final sorted = [...balanceHistory]
      ..sort((a, b) => a.date.compareTo(b.date));

    final dailyRate = monthlyRate / dayBasis;
    var daysInOverdraft = 0;
    var peakOverdraft = 0;
    var overdraftSum = 0;
    var grossInterestRaw = 0.0;
    var lastBalanceKurus = 0;

    final totalDays = end.difference(start).inDays + 1;

    for (var dayOffset = 0; dayOffset < totalDays; dayOffset++) {
      final currentDay = start.add(Duration(days: dayOffset));

      // currentDay veya öncesindeki en güncel bakiye noktasını bul.
      int activeBalance = 0;
      for (final point in sorted) {
        final pointDay = DateTime(
          point.date.year,
          point.date.month,
          point.date.day,
        );
        if (!pointDay.isAfter(currentDay)) {
          activeBalance = point.balanceKurus;
        } else {
          break;
        }
      }

      lastBalanceKurus = activeBalance;

      if (activeBalance < 0) {
        final overdraft = activeBalance.abs();
        daysInOverdraft++;
        overdraftSum += overdraft;
        if (overdraft > peakOverdraft) {
          peakOverdraft = overdraft;
        }
        grossInterestRaw += overdraft * dailyRate;
      }
    }

    final grossKurus = grossInterestRaw.round();
    final kkdfKurus = (grossInterestRaw * kkdfRate).round();
    final bsmvKurus = (grossInterestRaw * bsmvRate).round();
    final totalCost = grossKurus + kkdfKurus + bsmvKurus;

    final currentDailyRaw = lastBalanceKurus < 0
        ? lastBalanceKurus.abs() * dailyRate * (1 + kkdfRate + bsmvRate)
        : 0.0;

    return KmhAccrualResult(
      daysInOverdraft: daysInOverdraft,
      peakOverdraftKurus: peakOverdraft,
      averageOverdraftKurus: daysInOverdraft == 0
          ? 0
          : (overdraftSum / daysInOverdraft).round(),
      grossInterestKurus: grossKurus,
      kkdfKurus: kkdfKurus,
      bsmvKurus: bsmvKurus,
      totalCostKurus: totalCost,
      currentDailyCostKurus: currentDailyRaw.round(),
    );
  }
}
