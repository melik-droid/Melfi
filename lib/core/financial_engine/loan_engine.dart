import 'dart:math' as math;

import '../constants/tr_finance_defaults.dart';
import 'credit_card_engine.dart';

enum LoanType {
  consumer(
    'İhtiyaç Kredisi',
    TrFinanceDefaults.kkdfRate,
    TrFinanceDefaults.bsmvRate,
  ),
  auto('Taşıt Kredisi', TrFinanceDefaults.kkdfRate, TrFinanceDefaults.bsmvRate),
  mortgage(
    'Konut Kredisi',
    TrFinanceDefaults.mortgageTaxRate,
    TrFinanceDefaults.mortgageTaxRate,
  );

  const LoanType(this.label, this.defaultKkdfRate, this.defaultBsmvRate);

  final String label;
  final double defaultKkdfRate;
  final double defaultBsmvRate;
}

class LoanScheduleRow {
  const LoanScheduleRow({
    required this.installmentNumber,
    required this.dueDate,
    required this.paymentKurus,
    required this.principalKurus,
    required this.interestKurus,
    required this.kkdfKurus,
    required this.bsmvKurus,
    required this.remainingPrincipalKurus,
  });

  final int installmentNumber;
  final DateTime dueDate;
  final int paymentKurus;
  final int principalKurus;
  final int interestKurus;
  final int kkdfKurus;
  final int bsmvKurus;
  final int remainingPrincipalKurus;

  int get totalTaxKurus => kkdfKurus + bsmvKurus;
}

class LoanAmortizationResult {
  const LoanAmortizationResult({
    required this.monthlyInstallmentKurus,
    required this.totalPaymentKurus,
    required this.totalInterestKurus,
    required this.totalTaxKurus,
    required this.effectiveMonthlyRate,
    required this.rows,
  });

  final int monthlyInstallmentKurus;
  final int totalPaymentKurus;
  final int totalInterestKurus;
  final int totalTaxKurus;
  final double effectiveMonthlyRate;
  final List<LoanScheduleRow> rows;
}

class LoanEarlyPayoffSimulation {
  const LoanEarlyPayoffSimulation({
    required this.remainingPrincipalKurus,
    required this.currentRemainingTotalCostKurus,
    required this.interestAndTaxSavedKurus,
    required this.monthsSaved,
    required this.newRemainingSchedule,
  });

  final int remainingPrincipalKurus;
  final int currentRemainingTotalCostKurus;
  final int interestAndTaxSavedKurus;
  final int monthsSaved;
  final List<LoanScheduleRow> newRemainingSchedule;
}

/// Banka kredileri (İhtiyaç, Taşıt, Konut) amortisman ve erken ödeme motoru.
class LoanEngine {
  const LoanEngine._();

  /// Standart Türk bankacılık anüite yöntemiyle ödeme planı üretir.
  static LoanAmortizationResult generateSchedule({
    required int principalKurus,
    required double monthlyInterestRate,
    required int termMonths,
    required DateTime firstDueDate,
    double kkdfRate = TrFinanceDefaults.kkdfRate,
    double bsmvRate = TrFinanceDefaults.bsmvRate,
  }) {
    assert(principalKurus > 0, 'Anapara pozitif olmalıdır.');
    assert(termMonths > 0, 'Vade en az 1 ay olmalıdır.');

    final effectiveRate = monthlyInterestRate * (1 + kkdfRate + bsmvRate);

    late final double exactMonthlyPayment;
    if (effectiveRate <= 0) {
      exactMonthlyPayment = principalKurus / termMonths;
    } else {
      final factor = math.pow(1 + effectiveRate, termMonths).toDouble();
      exactMonthlyPayment =
          principalKurus * (effectiveRate * factor) / (factor - 1);
    }

    final standardPaymentKurus = exactMonthlyPayment.round();
    final rows = <LoanScheduleRow>[];

    var remaining = principalKurus;
    var totalPayment = 0;
    var totalInterest = 0;
    var totalTax = 0;

    for (var i = 1; i <= termMonths; i++) {
      final dueDate = CreditCardEngine.clampDayOfMonth(
        firstDueDate.year,
        firstDueDate.month + (i - 1),
        firstDueDate.day,
      );

      final rawInterest = remaining * monthlyInterestRate;
      final interestKurus = rawInterest.round();
      final kkdfKurus = (rawInterest * kkdfRate).round();
      final bsmvKurus = (rawInterest * bsmvRate).round();

      late final int principalPart;
      late final int paymentPart;

      if (i == termMonths) {
        principalPart = remaining;
        paymentPart = principalPart + interestKurus + kkdfKurus + bsmvKurus;
      } else {
        paymentPart = standardPaymentKurus;
        principalPart = (paymentPart - interestKurus - kkdfKurus - bsmvKurus)
            .clamp(0, remaining);
      }

      remaining = (remaining - principalPart).clamp(0, principalKurus);
      totalPayment += paymentPart;
      totalInterest += interestKurus;
      totalTax += kkdfKurus + bsmvKurus;

      rows.add(
        LoanScheduleRow(
          installmentNumber: i,
          dueDate: dueDate,
          paymentKurus: paymentPart,
          principalKurus: principalPart,
          interestKurus: interestKurus,
          kkdfKurus: kkdfKurus,
          bsmvKurus: bsmvKurus,
          remainingPrincipalKurus: remaining,
        ),
      );
    }

    return LoanAmortizationResult(
      monthlyInstallmentKurus: standardPaymentKurus,
      totalPaymentKurus: totalPayment,
      totalInterestKurus: totalInterest,
      totalTaxKurus: totalTax,
      effectiveMonthlyRate: effectiveRate,
      rows: rows,
    );
  }

  /// Kalan anaparaya ara ödeme yapıldığında ne kadar faiz+vergi ve ay tasarruf edileceğini hesaplar.
  static LoanEarlyPayoffSimulation simulateExtraPrincipalPayment({
    required int currentRemainingPrincipalKurus,
    required int remainingMonths,
    required int extraPaymentKurus,
    required double monthlyInterestRate,
    required DateTime nextDueDate,
    double kkdfRate = TrFinanceDefaults.kkdfRate,
    double bsmvRate = TrFinanceDefaults.bsmvRate,
  }) {
    final baseline = generateSchedule(
      principalKurus: currentRemainingPrincipalKurus,
      monthlyInterestRate: monthlyInterestRate,
      termMonths: remainingMonths,
      firstDueDate: nextDueDate,
      kkdfRate: kkdfRate,
      bsmvRate: bsmvRate,
    );

    final baselineCost = baseline.totalInterestKurus + baseline.totalTaxKurus;
    final newPrincipal = (currentRemainingPrincipalKurus - extraPaymentKurus)
        .clamp(0, currentRemainingPrincipalKurus);

    if (newPrincipal == 0) {
      return LoanEarlyPayoffSimulation(
        remainingPrincipalKurus: 0,
        currentRemainingTotalCostKurus: baselineCost,
        interestAndTaxSavedKurus: baselineCost,
        monthsSaved: remainingMonths,
        newRemainingSchedule: const [],
      );
    }

    // Aynı taksit tutarını koruyarak vade kısaltma simülasyonu.
    final fixedPayment = baseline.monthlyInstallmentKurus;
    final newRows = <LoanScheduleRow>[];
    var rem = newPrincipal;
    var newCost = 0;
    var monthIndex = 0;

    while (rem > 0 && monthIndex < remainingMonths) {
      monthIndex++;
      final dueDate = CreditCardEngine.clampDayOfMonth(
        nextDueDate.year,
        nextDueDate.month + (monthIndex - 1),
        nextDueDate.day,
      );
      final rawInterest = rem * monthlyInterestRate;
      final interestKurus = rawInterest.round();
      final kkdfKurus = (rawInterest * kkdfRate).round();
      final bsmvKurus = (rawInterest * bsmvRate).round();
      final costThisMonth = interestKurus + kkdfKurus + bsmvKurus;

      var principalPart = fixedPayment - costThisMonth;
      if (principalPart <= 0) {
        principalPart = rem;
      }
      if (principalPart > rem) {
        principalPart = rem;
      }

      final actualPayment = principalPart + costThisMonth;
      rem -= principalPart;
      newCost += costThisMonth;

      newRows.add(
        LoanScheduleRow(
          installmentNumber: monthIndex,
          dueDate: dueDate,
          paymentKurus: actualPayment,
          principalKurus: principalPart,
          interestKurus: interestKurus,
          kkdfKurus: kkdfKurus,
          bsmvKurus: bsmvKurus,
          remainingPrincipalKurus: rem,
        ),
      );
    }

    return LoanEarlyPayoffSimulation(
      remainingPrincipalKurus: newPrincipal,
      currentRemainingTotalCostKurus: baselineCost,
      interestAndTaxSavedKurus: (baselineCost - newCost).clamp(0, baselineCost),
      monthsSaved: (remainingMonths - newRows.length).clamp(0, remainingMonths),
      newRemainingSchedule: newRows,
    );
  }
}
