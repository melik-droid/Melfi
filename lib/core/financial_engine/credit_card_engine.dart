import '../constants/tr_finance_defaults.dart';

/// Kredi kartı ekstre dönemi tarih aralığı.
class StatementPeriod {
  const StatementPeriod({
    required this.startDate,
    required this.closingDate,
    required this.dueDate,
  });

  final DateTime startDate;
  final DateTime closingDate;
  final DateTime dueDate;
}

/// Taksit kırılım kalemi.
class GeneratedInstallment {
  const GeneratedInstallment({
    required this.installmentNumber,
    required this.totalInstallments,
    required this.amountKurus,
    required this.statementMonth,
  });

  final int installmentNumber;
  final int totalInstallments;
  final int amountKurus;
  final DateTime statementMonth;
}

/// Kredi kartı ödeme / faiz simülasyonu sonucu.
class CreditCardInterestSimulation {
  const CreditCardInterestSimulation({
    required this.statementBalanceKurus,
    required this.minimumPaymentKurus,
    required this.paymentAmountKurus,
    required this.remainingPrincipalKurus,
    required this.contractualInterestKurus,
    required this.overdueInterestKurus,
    required this.kkdfKurus,
    required this.bsmvKurus,
    required this.totalInterestAndTaxKurus,
    required this.nextCycleProjectedRolloverKurus,
    required this.isMinimumMet,
    required this.isPaidInFull,
  });

  final int statementBalanceKurus;
  final int minimumPaymentKurus;
  final int paymentAmountKurus;
  final int remainingPrincipalKurus;
  final int contractualInterestKurus;
  final int overdueInterestKurus;
  final int kkdfKurus;
  final int bsmvKurus;
  final int totalInterestAndTaxKurus;
  final int nextCycleProjectedRolloverKurus;
  final bool isMinimumMet;
  final bool isPaidInFull;
}

/// Saf Dart kredi kartı dönem, taksit ve TR faiz/vergi motoru.
class CreditCardEngine {
  const CreditCardEngine._();

  /// Ayın son gününü aşmayacak şekilde geçerli gün üretir (örn. 31 Şubat -> 28/29 Şubat).
  static DateTime clampDayOfMonth(int year, int month, int desiredDay) {
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = desiredDay.clamp(1, lastDay);
    return DateTime(year, month, day);
  }

  /// Verilen işlem tarihinin hangi hesap kesim dönemine düştüğünü hesaplar.
  static StatementPeriod statementPeriodForDate({
    required DateTime referenceDate,
    required int closingDay,
    required int dueDay,
  }) {
    final dateOnly = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );

    final thisMonthClosing = clampDayOfMonth(
      dateOnly.year,
      dateOnly.month,
      closingDay,
    );

    late final DateTime closingDate;
    late final DateTime previousClosing;

    if (!dateOnly.isAfter(thisMonthClosing)) {
      closingDate = thisMonthClosing;
      previousClosing = clampDayOfMonth(
        dateOnly.year,
        dateOnly.month - 1,
        closingDay,
      );
    } else {
      closingDate = clampDayOfMonth(
        dateOnly.year,
        dateOnly.month + 1,
        closingDay,
      );
      previousClosing = thisMonthClosing;
    }

    final startDate = previousClosing.add(const Duration(days: 1));

    // Son ödeme günü kesim gününden büyükse aynı ay, küçük/eşitse sonraki ay.
    final dueDate = dueDay > closingDay
        ? clampDayOfMonth(closingDate.year, closingDate.month, dueDay)
        : clampDayOfMonth(closingDate.year, closingDate.month + 1, dueDay);

    return StatementPeriod(
      startDate: startDate,
      closingDate: closingDate,
      dueDate: dueDate,
    );
  }

  /// Kart limitine göre varsayılan TR asgari ödeme oranını döndürür.
  static double defaultMinPaymentRateForLimit(int cardLimitKurus) {
    if (cardLimitKurus >= TrFinanceDefaults.minPaymentLimitThresholdKurus) {
      return TrFinanceDefaults.minPaymentRateAboveThreshold;
    }
    return TrFinanceDefaults.minPaymentRateBelowThreshold;
  }

  /// Taksitli harcamayı `installmentCount` aya kuruş kaybı olmadan böler.
  /// Yuvarlama kuruş farkı ilk taksite eklenir; toplam her zaman `totalKurus` olur.
  static List<GeneratedInstallment> generateInstallments({
    required int totalKurus,
    required int installmentCount,
    required DateTime purchaseDate,
    required int closingDay,
    required int dueDay,
  }) {
    assert(installmentCount >= 1, 'Taksit sayısı en az 1 olmalıdır.');
    assert(totalKurus >= 0, 'Tutar negatif olamaz.');

    final firstPeriod = statementPeriodForDate(
      referenceDate: purchaseDate,
      closingDay: closingDay,
      dueDay: dueDay,
    );

    final baseAmount = totalKurus ~/ installmentCount;
    final remainder = totalKurus % installmentCount;

    return List.generate(installmentCount, (index) {
      final amount = index == 0 ? baseAmount + remainder : baseAmount;
      final stmtMonth = DateTime(
        firstPeriod.closingDate.year,
        firstPeriod.closingDate.month + index,
        1,
      );
      return GeneratedInstallment(
        installmentNumber: index + 1,
        totalInstallments: installmentCount,
        amountKurus: amount,
        statementMonth: stmtMonth,
      );
    });
  }

  /// Ödeme tutarına göre devreden bakiye, akdi/gecikme faizi ve KKDF+BSMV simülasyonu.
  static CreditCardInterestSimulation simulatePayment({
    required int statementBalanceKurus,
    required int paymentAmountKurus,
    required double minPaymentRate,
    double monthlyContractualRate =
        TrFinanceDefaults.creditCardContractualMonthlyRate,
    double monthlyOverdueRate = TrFinanceDefaults.creditCardOverdueMonthlyRate,
    double kkdfRate = TrFinanceDefaults.kkdfRate,
    double bsmvRate = TrFinanceDefaults.bsmvRate,
    int daysInCycle = TrFinanceDefaults.bankingMonthDays,
  }) {
    final safeBalance = statementBalanceKurus < 0 ? 0 : statementBalanceKurus;
    final safePayment = paymentAmountKurus.clamp(0, safeBalance);
    final minPayment = (safeBalance * minPaymentRate).round();

    if (safeBalance == 0 || safePayment >= safeBalance) {
      return CreditCardInterestSimulation(
        statementBalanceKurus: safeBalance,
        minimumPaymentKurus: minPayment,
        paymentAmountKurus: safePayment,
        remainingPrincipalKurus: 0,
        contractualInterestKurus: 0,
        overdueInterestKurus: 0,
        kkdfKurus: 0,
        bsmvKurus: 0,
        totalInterestAndTaxKurus: 0,
        nextCycleProjectedRolloverKurus: 0,
        isMinimumMet: true,
        isPaidInFull: true,
      );
    }

    final remaining = safeBalance - safePayment;
    final dayFactor = daysInCycle / TrFinanceDefaults.bankingMonthDays;
    final isMinMet = safePayment >= minPayment;

    double contractualRaw = 0;
    double overdueRaw = 0;

    if (isMinMet) {
      // Asgari tutar ödendi: kalan tüm anaparaya akdi faiz işler.
      contractualRaw = remaining * monthlyContractualRate * dayFactor;
    } else {
      // Asgari tutarın altında ödeme: ödenmeyen asgari kısma gecikme faizi,
      // asgari üstündeki kalan borca akdi faiz işler.
      final unpaidMinPart = minPayment - safePayment;
      final aboveMinPart = safeBalance - minPayment;
      overdueRaw = unpaidMinPart * monthlyOverdueRate * dayFactor;
      contractualRaw = aboveMinPart * monthlyContractualRate * dayFactor;
    }

    final contractualKurus = contractualRaw.round();
    final overdueKurus = overdueRaw.round();
    final totalGrossInterest = contractualRaw + overdueRaw;
    final kkdfKurus = (totalGrossInterest * kkdfRate).round();
    final bsmvKurus = (totalGrossInterest * bsmvRate).round();
    final totalInterestAndTax =
        contractualKurus + overdueKurus + kkdfKurus + bsmvKurus;

    return CreditCardInterestSimulation(
      statementBalanceKurus: safeBalance,
      minimumPaymentKurus: minPayment,
      paymentAmountKurus: safePayment,
      remainingPrincipalKurus: remaining,
      contractualInterestKurus: contractualKurus,
      overdueInterestKurus: overdueKurus,
      kkdfKurus: kkdfKurus,
      bsmvKurus: bsmvKurus,
      totalInterestAndTaxKurus: totalInterestAndTax,
      nextCycleProjectedRolloverKurus: remaining + totalInterestAndTax,
      isMinimumMet: isMinMet,
      isPaidInFull: false,
    );
  }
}
