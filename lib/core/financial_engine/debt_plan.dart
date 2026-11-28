import 'dart:math' as math;

import '../database/app_database.dart';
import 'credit_card_engine.dart';
import 'debt_strategy_engine.dart';

/// Kapatma planındaki borç türü.
enum DebtKind { card, loan, kmh, personal }

/// Kapatma planı simülasyonuna giren borç kalemi ve kaynağı.
class PlanDebt {
  const PlanDebt({
    required this.id,
    required this.name,
    required this.kind,
    required this.item,
  });

  final String id;
  final String name;
  final DebtKind kind;
  final StrategyDebtItem item;
}

/// Asgari ödeme tuzağı sonucu (sadece asgari ödenirse kapanış süresi ve faiz).
class MinimumTrap {
  const MinimumTrap({
    required this.months,
    required this.totalInterestKurus,
  });

  final int months;
  final int totalInterestKurus;
}

/// Kartın KKDF ve BSMV dahil aylık efektif faiz oranı.
double cardEffectiveRate(CreditCardProfile p) =>
    p.contractualMonthlyRate * (1 + p.kkdfRate + p.bsmvRate);

/// Kartın güncel borcu üzerinden tahmini asgari ödeme tutarı (kuruş).
int cardMinimumKurus(Account a, CreditCardProfile p) {
  if (a.balanceKurus >= 0) return 0;
  return (-a.balanceKurus * p.minPaymentRate).round();
}

/// Verilen ayda kart için en iyi alım günü (kesim gününden sonraki gün).
int bestPurchaseDay(CreditCardProfile p, DateTime month) {
  final closingDate = CreditCardEngine.clampDayOfMonth(
    month.year,
    month.month,
    p.closingDay,
  );
  return DateTime(closingDate.year, closingDate.month, closingDate.day + 1).day;
}

/// Sadece asgari ödeme yapıldığında borcun kaç ayda ve ne kadar faizle kapandığı.
MinimumTrap minimumTrap({
  required int balanceKurus,
  required double effectiveRate,
  required double minPaymentRate,
}) {
  if (balanceKurus <= 0) {
    return const MinimumTrap(months: 0, totalInterestKurus: 0);
  }

  const floorKurus = 10000;
  const maxMonths = 600;

  var balance = balanceKurus;
  var months = 0;
  var totalInterest = 0;

  while (balance > 0 && months < maxMonths) {
    months++;
    final interest = (balance * effectiveRate).round();
    balance += interest;
    totalInterest += interest;

    final minPay = (balance * minPaymentRate).round();
    final floorPay = math.min(floorKurus, balance);
    final payment = math.min(balance, math.max(minPay, floorPay));
    balance -= payment;
  }

  return MinimumTrap(
    months: months,
    totalInterestKurus: totalInterest,
  );
}

/// Kartın içinde bulunulan ekstre dönemindeki harcama toplamı (kuruş).
int periodSpendingKurus({
  required Account card,
  required CreditCardProfile profile,
  required List<Transaction> txs,
  required DateTime today,
}) {
  final period = CreditCardEngine.statementPeriodForDate(
    referenceDate: today,
    closingDay: profile.closingDay,
    dueDay: profile.dueDay,
  );

  var total = 0;
  for (final tx in txs) {
    if (tx.deletedAt != null) continue;
    if (tx.accountId != card.id || tx.type != 'expense') continue;
    final txDate = DateTime(
      tx.occurredAt.year,
      tx.occurredAt.month,
      tx.occurredAt.day,
    );
    if (!txDate.isBefore(period.startDate) &&
        !txDate.isAfter(period.closingDate)) {
      total += tx.amountKurus;
    }
  }
  return total;
}

/// Veritabanı satırlarından kapatma stratejisi kalemlerini oluşturur.
List<PlanDebt> planDebtsFrom({
  required List<(Account, CreditCardProfile)> cards,
  required List<Loan> loans,
  required List<(Account, KmhProfile)> kmh,
  required List<PersonalDebt> personal,
}) {
  final debts = <PlanDebt>[];

  for (final (acc, profile) in cards) {
    if (acc.deletedAt != null || acc.isArchived || acc.balanceKurus >= 0) {
      continue;
    }
    final balance = -acc.balanceKurus;
    debts.add(
      PlanDebt(
        id: acc.id,
        name: acc.name,
        kind: DebtKind.card,
        item: StrategyDebtItem(
          id: acc.id,
          name: acc.name,
          balanceKurus: balance,
          effectiveMonthlyRate: cardEffectiveRate(profile),
          minimumPaymentKurus: cardMinimumKurus(acc, profile),
        ),
      ),
    );
  }

  for (final loan in loans) {
    if (loan.deletedAt != null ||
        loan.isClosed ||
        loan.remainingPrincipalKurus <= 0) {
      continue;
    }
    final effectiveRate =
        loan.monthlyInterestRate * (1 + loan.kkdfRate + loan.bsmvRate);
    debts.add(
      PlanDebt(
        id: loan.id,
        name: loan.name,
        kind: DebtKind.loan,
        item: StrategyDebtItem(
          id: loan.id,
          name: loan.name,
          balanceKurus: loan.remainingPrincipalKurus,
          effectiveMonthlyRate: effectiveRate,
          minimumPaymentKurus: loan.monthlyInstallmentKurus,
        ),
      ),
    );
  }

  for (final (acc, profile) in kmh) {
    if (acc.deletedAt != null || acc.isArchived || acc.balanceKurus >= 0) {
      continue;
    }
    final used = -acc.balanceKurus;
    final effectiveRate =
        profile.monthlyInterestRate * (1 + profile.kkdfRate + profile.bsmvRate);
    debts.add(
      PlanDebt(
        id: acc.id,
        name: acc.name,
        kind: DebtKind.kmh,
        item: StrategyDebtItem(
          id: acc.id,
          name: acc.name,
          balanceKurus: used,
          effectiveMonthlyRate: effectiveRate,
          minimumPaymentKurus: (used * effectiveRate).round(),
        ),
      ),
    );
  }

  for (final d in personal) {
    if (d.deletedAt != null || d.isSettled || d.direction != 'i_owe') continue;
    final balance = d.totalAmountKurus - d.paidAmountKurus;
    if (balance <= 0) continue;
    debts.add(
      PlanDebt(
        id: d.id,
        name: d.personName,
        kind: DebtKind.personal,
        item: StrategyDebtItem(
          id: d.id,
          name: d.personName,
          balanceKurus: balance,
          effectiveMonthlyRate: 0.0,
          minimumPaymentKurus: 0,
        ),
      ),
    );
  }

  return debts;
}

/// Borçsuz kalınacak ayın son günü; 30 yıl sınırına ulaşıldıysa null.
DateTime? debtFreeDate(DebtStrategyResult r, DateTime today) {
  if (r.reachedCap) return null;
  return DateTime(today.year, today.month + r.totalMonths + 1, 0);
}
