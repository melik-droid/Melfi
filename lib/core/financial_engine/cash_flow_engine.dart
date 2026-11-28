import 'dart:math' as math;

import '../database/app_database.dart';
import 'credit_card_engine.dart';

/// Nakit akışı ve 12 aylık projeksiyon motorunun girdileri.
class CashFlowInputs {
  const CashFlowInputs({
    required this.today,
    this.rules = const [],
    this.transactions = const [],
    this.cards = const [],
    this.installmentItems = const [],
    this.loans = const [],
    this.savingsMoves = const [],
    this.livingBudgetKurus = 0,
    this.debtExtraKurus = 0,
    this.debtPaymentByMonth,
  });

  final DateTime today;
  final List<RecurringRule> rules;
  final List<Transaction> transactions;
  final List<(Account, CreditCardProfile)> cards;
  final List<InstallmentItem> installmentItems;
  final List<Loan> loans;
  final List<SavingsMove> savingsMoves;
  final int livingBudgetKurus;
  final int debtExtraKurus;
  final List<int>? debtPaymentByMonth;
}

/// Tek bir ayın gelir, zorunlu/planlı çıkış ve serbest tutar kırılımı.
class MonthFlow {
  const MonthFlow({
    required this.month,
    required this.incomeKurus,
    required this.billsKurus,
    required this.installmentsKurus,
    required this.loansKurus,
    required this.cardMinimumKurus,
    this.debtExtraKurus = 0,
    this.savedKurus = 0,
    required this.spentKurus,
    required this.isEstimate,
    required this.isFuture,
  });

  final DateTime month;
  final int incomeKurus;
  final int billsKurus;
  final int installmentsKurus;
  final int loansKurus;
  final int cardMinimumKurus;
  final int debtExtraKurus;
  final int savedKurus;
  final int spentKurus;
  final bool isEstimate;
  final bool isFuture;

  int get outflowKurus =>
      billsKurus +
      installmentsKurus +
      loansKurus +
      cardMinimumKurus +
      debtExtraKurus +
      savedKurus +
      spentKurus;

  int get freeKurus => incomeKurus - outflowKurus;
}

/// Taksitli kart harcaması önizlemesi.
class InstallmentPreview {
  const InstallmentPreview({
    required this.count,
    required this.monthlyKurus,
    required this.firstPaymentDate,
    required this.exceedsIncomeShare,
  });

  final int count;
  final int monthlyKurus;
  final DateTime firstPaymentDate;
  final bool exceedsIncomeShare;
}

/// Saf Dart aylık nakit akışı, "Bu ay serbest" ve 12 aylık projeksiyon motoru.
class CashFlowEngine {
  const CashFlowEngine._();

  static const double installmentIncomeShareLimit = 0.20;

  /// Ekstre ayına göre taksitin ödeneceği ayı (ayın 1'i) döndürür.
  static DateTime paymentMonth(
    DateTime statementMonth,
    CreditCardProfile card,
  ) {
    final monthOffset = card.dueDay > card.closingDay ? 0 : 1;
    return DateTime(statementMonth.year, statementMonth.month + monthOffset, 1);
  }

  /// Verilen ay için nakit akışı ve serbest tutarı hesaplar.
  static MonthFlow monthFlow(DateTime month, CashFlowInputs inputs) {
    final normalizedMonth = DateTime(month.year, month.month, 1);
    final currentMonth = DateTime(inputs.today.year, inputs.today.month, 1);
    final monthIdx = _monthIndex(normalizedMonth);
    final currentIdx = _monthIndex(currentMonth);
    final isCurrent = monthIdx == currentIdx;
    final isFuture = monthIdx > currentIdx;

    var incomeRulesSum = 0;
    var hasActiveIncomeRule = false;
    var billsKurus = 0;

    for (final rule in inputs.rules) {
      if (!rule.isActive || rule.deletedAt != null) continue;
      if (rule.type == 'income') {
        hasActiveIncomeRule = true;
        incomeRulesSum += rule.amountKurus;
      } else if (rule.type == 'expense') {
        billsKurus += rule.amountKurus;
      }
    }

    var incomeKurus = incomeRulesSum;
    if (!isFuture) {
      for (final tx in inputs.transactions) {
        if (tx.deletedAt != null) continue;
        if (tx.type == 'income' &&
            !tx.isFixed &&
            _isSameMonth(tx.occurredAt, normalizedMonth)) {
          incomeKurus += tx.amountKurus;
        }
      }
    }

    final activeCards = <(Account, CreditCardProfile)>[
      for (final pair in inputs.cards)
        if (pair.$1.deletedAt == null && !pair.$1.isArchived) pair,
    ];
    final cardProfiles = <String, CreditCardProfile>{
      for (final (account, profile) in activeCards) account.id: profile,
    };

    // Card balances already include unpaid installments, so in future months
    // that follow the payoff simulation the installments are paid out of the
    // simulated card payment and must not be counted a second time.
    final usesDebtSeries = isFuture && inputs.debtPaymentByMonth != null;
    final installmentsKurus = usesDebtSeries
        ? 0
        : _installmentsForMonth(
            normalizedMonth,
            inputs.installmentItems,
            cardProfiles,
          );

    var loansKurus = 0;
    var cardMinimumKurus = 0;
    var debtExtraKurus = 0;

    if (usesDebtSeries) {
      final series = inputs.debtPaymentByMonth!;
      final i = monthIdx - currentIdx;
      cardMinimumKurus = i - 1 < series.length ? series[i - 1] : 0;
      loansKurus = 0;
      debtExtraKurus = 0;
    } else {
      for (final loan in inputs.loans) {
        if (loan.isClosed || loan.deletedAt != null) continue;
        final k = monthIdx - _monthIndex(loan.firstDueDate);
        if (k >= 0 && k < loan.termMonths) {
          loansKurus += loan.monthlyInstallmentKurus;
        }
      }

      for (final (account, profile) in activeCards) {
        final debt = account.balanceKurus < 0 ? -account.balanceKurus : 0;

        var unpaidInstallments = 0;
        for (final item in inputs.installmentItems) {
          if (item.isPaid || item.deletedAt != null) continue;
          if (item.accountId == account.id) {
            unpaidInstallments += item.amountKurus;
          }
        }

        var revolving = debt - unpaidInstallments;
        if (isCurrent) {
          for (final tx in inputs.transactions) {
            if (tx.deletedAt != null) continue;
            if (tx.accountId == account.id &&
                tx.type == 'expense' &&
                tx.installmentPlanId == null &&
                _isSameMonth(tx.occurredAt, currentMonth)) {
              revolving -= tx.amountKurus;
            }
          }
        }

        if (revolving < 0) revolving = 0;
        var minimum = (revolving * profile.minPaymentRate).round();

        if (isCurrent) {
          var paidThisMonth = 0;
          for (final tx in inputs.transactions) {
            if (tx.deletedAt != null) continue;
            if (tx.type == 'card_payment' &&
                tx.counterpartyAccountId == account.id &&
                _isSameMonth(tx.occurredAt, currentMonth)) {
              paidThisMonth += tx.amountKurus;
            }
          }
          minimum = math.max(minimum, paidThisMonth);
        }

        cardMinimumKurus += minimum;
      }

      if (isCurrent || isFuture) {
        debtExtraKurus = math.max(0, inputs.debtExtraKurus);
      }
    }

    var spentKurus = 0;
    var savedKurus = 0;
    if (!isFuture) {
      for (final tx in inputs.transactions) {
        if (tx.deletedAt != null) continue;
        if (tx.type == 'expense' &&
            !tx.isFixed &&
            tx.installmentPlanId == null &&
            _isSameMonth(tx.occurredAt, normalizedMonth)) {
          spentKurus += tx.amountKurus;
        }
      }
      for (final move in inputs.savingsMoves) {
        if (move.deletedAt != null) continue;
        if (_isSameMonth(move.at, normalizedMonth)) {
          savedKurus += move.amountKurus;
        }
      }
    } else {
      spentKurus = math.max(0, inputs.livingBudgetKurus);
    }

    return MonthFlow(
      month: normalizedMonth,
      incomeKurus: incomeKurus,
      billsKurus: billsKurus,
      installmentsKurus: installmentsKurus,
      loansKurus: loansKurus,
      cardMinimumKurus: cardMinimumKurus,
      debtExtraKurus: debtExtraKurus,
      savedKurus: savedKurus,
      spentKurus: spentKurus,
      isEstimate: !hasActiveIncomeRule,
      isFuture: isFuture,
    );
  }

  /// Bugünün ayından başlayarak `months` aylık projeksiyon üretir.
  static List<MonthFlow> projection(CashFlowInputs inputs, {int months = 12}) {
    final start = DateTime(inputs.today.year, inputs.today.month, 1);
    return [
      for (var i = 0; i < months; i++)
        monthFlow(DateTime(start.year, start.month + i, 1), inputs),
    ];
  }

  /// Taksitli kart harcamasının aylık tutarını, ilk ödeme tarihini ve %20 sınırını hesaplar.
  static InstallmentPreview installmentPreview({
    required int totalKurus,
    required int count,
    required DateTime purchaseDate,
    required CreditCardProfile card,
    required CashFlowInputs inputs,
  }) {
    assert(count >= 1, 'Taksit sayısı en az 1 olmalıdır.');
    assert(totalKurus >= 0, 'Tutar negatif olamaz.');

    final firstPeriod = CreditCardEngine.statementPeriodForDate(
      referenceDate: purchaseDate,
      closingDay: card.closingDay,
      dueDay: card.dueDay,
    );

    final generated = CreditCardEngine.generateInstallments(
      totalKurus: totalKurus,
      installmentCount: count,
      purchaseDate: purchaseDate,
      closingDay: card.closingDay,
      dueDay: card.dueDay,
    );

    var incomeRulesSum = 0;
    for (final rule in inputs.rules) {
      if (!rule.isActive || rule.deletedAt != null) continue;
      if (rule.type == 'income') {
        incomeRulesSum += rule.amountKurus;
      }
    }

    var exceedsIncomeShare = false;
    if (incomeRulesSum > 0) {
      final limit = incomeRulesSum * installmentIncomeShareLimit;
      final cardProfiles = <String, CreditCardProfile>{
        for (final (account, profile) in inputs.cards)
          if (account.deletedAt == null && !account.isArchived)
            account.id: profile,
      };
      cardProfiles.putIfAbsent(card.accountId, () => card);

      for (final item in generated) {
        final payMonth = paymentMonth(item.statementMonth, card);
        final existing = _installmentsForMonth(
          payMonth,
          inputs.installmentItems,
          cardProfiles,
        );
        if (existing + item.amountKurus > limit) {
          exceedsIncomeShare = true;
          break;
        }
      }
    }

    return InstallmentPreview(
      count: count,
      monthlyKurus: totalKurus ~/ count,
      firstPaymentDate: firstPeriod.dueDate,
      exceedsIncomeShare: exceedsIncomeShare,
    );
  }

  static int _installmentsForMonth(
    DateTime month,
    List<InstallmentItem> items,
    Map<String, CreditCardProfile> cardProfiles,
  ) {
    var total = 0;
    for (final item in items) {
      if (item.isPaid || item.deletedAt != null) continue;
      final profile = cardProfiles[item.accountId];
      if (profile == null) continue;
      if (_isSameMonth(paymentMonth(item.statementMonth, profile), month)) {
        total += item.amountKurus;
      }
    }
    return total;
  }

  static int _monthIndex(DateTime date) => date.year * 12 + date.month;

  static bool _isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;
}
