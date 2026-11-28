import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../database/app_database.dart';
import '../utils/money.dart';
import 'cash_flow_engine.dart';
import 'debt_plan.dart';

/// İhtiyaç (zorunlu) gider kategorileri. Diğer tüm kategoriler istek sayılır.
const Set<String> needCategoryIds = {
  'cat_exp_market',
  'cat_exp_housing',
  'cat_exp_bills',
  'cat_exp_transport',
  'cat_exp_health',
};

/// 50/30/20 dağıtım kipi.
enum PlanMode { flex, strict }

/// Finansal sağlık seviyesi.
enum HealthLevel { good, watch, risky, unknown }

/// Aylık maaş dağıtımı ve yol haritası sonucu.
class SalarySplit {
  const SalarySplit({
    required this.incomeKurus,
    required this.needsTargetKurus,
    required this.needsActualKurus,
    required this.wantsTargetKurus,
    required this.wantsActualKurus,
    required this.shareKurus,
    required this.deficitKurus,
    required this.step,
    required this.shareDestination,
  });

  final int incomeKurus;
  final int needsTargetKurus;
  final int needsActualKurus;
  final int wantsTargetKurus;
  final int wantsActualKurus;
  final int shareKurus;
  final int deficitKurus;
  final int step;

  /// Payın yönlendiği hedef: `'emergency' | 'debt' | 'goals' | 'none'`.
  final String shareDestination;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SalarySplit &&
          incomeKurus == other.incomeKurus &&
          needsTargetKurus == other.needsTargetKurus &&
          needsActualKurus == other.needsActualKurus &&
          wantsTargetKurus == other.wantsTargetKurus &&
          wantsActualKurus == other.wantsActualKurus &&
          shareKurus == other.shareKurus &&
          deficitKurus == other.deficitKurus &&
          step == other.step &&
          shareDestination == other.shareDestination;

  @override
  int get hashCode => Object.hash(
    incomeKurus,
    needsTargetKurus,
    needsActualKurus,
    wantsTargetKurus,
    wantsActualKurus,
    shareKurus,
    deficitKurus,
    step,
    shareDestination,
  );
}

/// Tek bir finansal sağlık göstergesi.
class HealthMetric {
  const HealthMetric({
    required this.title,
    required this.valueText,
    required this.level,
  });

  final String title;
  final String valueText;
  final HealthLevel level;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HealthMetric &&
          title == other.title &&
          valueText == other.valueText &&
          level == other.level;

  @override
  int get hashCode => Object.hash(title, valueText, level);
}

final NumberFormat _trOneDecimal = NumberFormat('0.0', 'tr_TR');

/// Zorunlu aylık gider (kuruş): faturalar + taksitler + krediler + kart
/// asgari ödemeleri + ihtiyaç kategorilerinin etkin bütçeleri.
int requiredMonthlyKurus(MonthFlow current, List<Budget> effectiveBudgets) {
  var needsBudgets = 0;
  for (final budget in effectiveBudgets) {
    if (budget.deletedAt != null || budget.limitKurus <= 0) continue;
    if (needCategoryIds.contains(budget.categoryId)) {
      needsBudgets += budget.limitKurus;
    }
  }
  return current.billsKurus +
      current.installmentsKurus +
      current.loansKurus +
      current.cardMinimumKurus +
      needsBudgets;
}

/// İstek kategorilerinin (ve ihtiyaç dışındaki tüm kategorilerin) bütçe toplamı.
int wantsBudgetKurus(List<Budget> effectiveBudgets) {
  var total = 0;
  for (final budget in effectiveBudgets) {
    if (budget.deletedAt != null || budget.limitKurus <= 0) continue;
    if (!needCategoryIds.contains(budget.categoryId)) {
      total += budget.limitKurus;
    }
  }
  return total;
}

/// Acil fon hedefi: 6 × zorunlu aylık gider.
int emergencyTargetKurus(int required) => required <= 0 ? 0 : 6 * required;

/// 6 adımlı yol haritasında aktif adım (1..6).
int roadmapStep({
  required int incomeKurus,
  required int requiredKurus,
  required int emergencyKurus,
  required List<PlanDebt> debts,
}) {
  if (incomeKurus < requiredKurus) return 1;
  if (emergencyKurus < requiredKurus) return 2;

  final hasHighInterestDebt = debts.any(
    (d) =>
        (d.kind == DebtKind.card || d.kind == DebtKind.kmh) &&
        d.item.balanceKurus > 0,
  );
  if (hasHighInterestDebt) return 3;

  if (emergencyKurus < emergencyTargetKurus(requiredKurus)) return 4;

  final hasOtherDebt = debts.any(
    (d) =>
        (d.kind == DebtKind.loan || d.kind == DebtKind.personal) &&
        d.item.balanceKurus > 0,
  );
  if (hasOtherDebt) return 5;

  return 6;
}

/// 50/30/20 maaş dağıtımı (esnek veya katı kip) ve açık hesabı.
SalarySplit splitSalary({
  required int incomeKurus,
  required MonthFlow current,
  required List<Budget> effectiveBudgets,
  required int emergencyKurus,
  required List<PlanDebt> debts,
  PlanMode mode = PlanMode.flex,
}) {
  final requiredKurus = requiredMonthlyKurus(current, effectiveBudgets);
  final wantsActualKurus = wantsBudgetKurus(effectiveBudgets);
  final safeIncome = math.max(0, incomeKurus);
  final needsTargetKurus = (safeIncome * 0.5).round();
  final wantsTargetKurus = (safeIncome * 0.3).round();
  final debtMinimumsKurus = current.cardMinimumKurus + current.loansKurus;

  final needsActualKurus = mode == PlanMode.strict
      ? math.max(0, requiredKurus - debtMinimumsKurus)
      : requiredKurus;

  final deficitKurus = math.max(0, requiredKurus - incomeKurus);
  final step = roadmapStep(
    incomeKurus: incomeKurus,
    requiredKurus: requiredKurus,
    emergencyKurus: emergencyKurus,
    debts: debts,
  );

  final int rawShare = mode == PlanMode.strict
      ? safeIncome -
            math.max<int>(needsActualKurus, needsTargetKurus) -
            math.max<int>(wantsActualKurus, wantsTargetKurus) -
            debtMinimumsKurus
      : safeIncome -
            math.max<int>(needsActualKurus, needsTargetKurus) -
            math.max<int>(wantsActualKurus, wantsTargetKurus);
  final int shareKurus = step == 1 ? 0 : math.max<int>(0, rawShare);

  final shareDestination = switch (step) {
    1 => 'none',
    2 || 4 => 'emergency',
    3 || 5 => 'debt',
    6 => 'goals',
    _ => 'none',
  };

  return SalarySplit(
    incomeKurus: incomeKurus,
    needsTargetKurus: needsTargetKurus,
    needsActualKurus: needsActualKurus,
    wantsTargetKurus: wantsTargetKurus,
    wantsActualKurus: wantsActualKurus,
    shareKurus: shareKurus,
    deficitKurus: deficitKurus,
    step: step,
    shareDestination: shareDestination,
  );
}

/// 5 finansal sağlık ölçüsünü ve eşik seviyelerini hesaplar.
List<HealthMetric> healthMetrics({
  required int incomeKurus,
  required MonthFlow current,
  required int savedThisMonthKurus,
  required int emergencyKurus,
  required int requiredKurus,
  required List<(Account, CreditCardProfile)> cards,
}) {
  // 1. Birikim oranı: bu ayın SavingsMoves toplamı / I
  final HealthMetric savingsRate;
  if (incomeKurus <= 0) {
    savingsRate = const HealthMetric(
      title: 'Birikim oranı',
      valueText: '—',
      level: HealthLevel.unknown,
    );
  } else {
    final saved = math.max(0, savedThisMonthKurus);
    final ratio = saved / incomeKurus;
    final level = saved * 100 >= incomeKurus * 20
        ? HealthLevel.good
        : saved * 100 >= incomeKurus * 10
        ? HealthLevel.watch
        : HealthLevel.risky;
    savingsRate = HealthMetric(
      title: 'Birikim oranı',
      valueText: MoneyUtils.formatPercent(ratio, decimals: 1),
      level: level,
    );
  }

  // 2. Acil fon: emergency / required (ay cinsinden)
  final HealthMetric emergencyMetric;
  if (requiredKurus <= 0) {
    emergencyMetric = const HealthMetric(
      title: 'Acil fon',
      valueText: '—',
      level: HealthLevel.unknown,
    );
  } else {
    final safeEmergency = math.max(0, emergencyKurus);
    final months = safeEmergency / requiredKurus;
    final level = safeEmergency >= requiredKurus * 6
        ? HealthLevel.good
        : safeEmergency >= requiredKurus
        ? HealthLevel.watch
        : HealthLevel.risky;
    emergencyMetric = HealthMetric(
      title: 'Acil fon',
      valueText: '${_trOneDecimal.format(months)} ay',
      level: level,
    );
  }

  // 3. Taksit yükü: (installments + loans) / I
  final HealthMetric installmentLoad;
  if (incomeKurus <= 0) {
    installmentLoad = const HealthMetric(
      title: 'Taksit yükü',
      valueText: '—',
      level: HealthLevel.unknown,
    );
  } else {
    final burden = math.max(0, current.installmentsKurus + current.loansKurus);
    final ratio = burden / incomeKurus;
    final level = burden * 100 <= incomeKurus * 20
        ? HealthLevel.good
        : burden * 100 <= incomeKurus * 35
        ? HealthLevel.watch
        : HealthLevel.risky;
    installmentLoad = HealthMetric(
      title: 'Taksit yükü',
      valueText: MoneyUtils.formatPercent(ratio, decimals: 1),
      level: level,
    );
  }

  // 4. Borç / gelir: (cardMinimum + loans + installments) / I
  final HealthMetric debtToIncome;
  if (incomeKurus <= 0) {
    debtToIncome = const HealthMetric(
      title: 'Borç / gelir',
      valueText: '—',
      level: HealthLevel.unknown,
    );
  } else {
    final debtObligations = math.max(
      0,
      current.cardMinimumKurus + current.loansKurus + current.installmentsKurus,
    );
    final ratio = debtObligations / incomeKurus;
    final level = debtObligations * 100 <= incomeKurus * 36
        ? HealthLevel.good
        : debtObligations * 100 <= incomeKurus * 50
        ? HealthLevel.watch
        : HealthLevel.risky;
    debtToIncome = HealthMetric(
      title: 'Borç / gelir',
      valueText: MoneyUtils.formatPercent(ratio, decimals: 1),
      level: level,
    );
  }

  // 5. Kart kullanımı: Σ kart borcu / Σ kart limiti
  var totalCardDebt = 0;
  var totalCardLimit = 0;
  for (final (account, profile) in cards) {
    if (account.deletedAt != null || account.isArchived) continue;
    if (account.balanceKurus < 0) {
      totalCardDebt += -account.balanceKurus;
    }
    if (profile.creditLimitKurus > 0) {
      totalCardLimit += profile.creditLimitKurus;
    }
  }
  final HealthMetric cardUsage;
  if (totalCardLimit <= 0) {
    cardUsage = const HealthMetric(
      title: 'Kart kullanımı',
      valueText: '—',
      level: HealthLevel.unknown,
    );
  } else {
    final ratio = totalCardDebt / totalCardLimit;
    final level = totalCardDebt * 100 <= totalCardLimit * 30
        ? HealthLevel.good
        : totalCardDebt * 100 <= totalCardLimit * 70
        ? HealthLevel.watch
        : HealthLevel.risky;
    cardUsage = HealthMetric(
      title: 'Kart kullanımı',
      valueText: MoneyUtils.formatPercent(ratio, decimals: 1),
      level: level,
    );
  }

  return [
    savingsRate,
    emergencyMetric,
    installmentLoad,
    debtToIncome,
    cardUsage,
  ];
}

DateTime _addCalendarDays(DateTime date, int days) {
  if (date.isUtc) {
    return DateTime.utc(
      date.year,
      date.month,
      date.day + days,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
  }
  return DateTime(
    date.year,
    date.month,
    date.day + days,
    date.hour,
    date.minute,
    date.second,
    date.millisecond,
    date.microsecond,
  );
}

DateTime _queueReadyAt(PurchaseQueueData item) {
  final baseReady = _addCalendarDays(item.addedAt, 30);
  final postponed = item.postponedUntil;
  if (postponed != null && postponed.isAfter(baseReady)) {
    return postponed;
  }
  return baseReady;
}

DateTime _wallClockUtc(DateTime date) => DateTime.utc(
  date.year,
  date.month,
  date.day,
  date.hour,
  date.minute,
  date.second,
  date.millisecond,
  date.microsecond,
);

/// 30 günlük bekleme (veya erteleme) süresi dolduysa `true` döndürür.
bool isQueueItemReady(PurchaseQueueData item, DateTime now) {
  return !now.isBefore(_queueReadyAt(item));
}

/// Hazır olmasına kalan gün sayısı (yukarı yuvarlanır); hazırsa 0.
int queueDaysLeft(PurchaseQueueData item, DateTime now) {
  final readyAt = _queueReadyAt(item);
  if (!now.isBefore(readyAt)) return 0;

  final alignedNow = readyAt.isUtc == now.isUtc ? now : now.toLocal();
  final alignedReady = readyAt.isUtc == now.isUtc ? readyAt : readyAt.toLocal();
  final diffMicros = _wallClockUtc(
    alignedReady,
  ).difference(_wallClockUtc(alignedNow)).inMicroseconds;
  if (diffMicros <= 0) return 0;

  return (diffMicros + Duration.microsecondsPerDay - 1) ~/
      Duration.microsecondsPerDay;
}

/// Projeksiyondaki `max(free, 0)` kümülatif toplamının fiyata ulaştığı ilk ay.
/// 12 ay içinde ulaşmıyorsa `null` döndürür.
DateTime? earliestAffordableMonth(int priceKurus, List<MonthFlow> projection) {
  var running = 0;
  for (final monthFlow in projection) {
    running += math.max(monthFlow.freeKurus, 0);
    if (running >= priceKurus) {
      return monthFlow.month;
    }
  }
  return null;
}
