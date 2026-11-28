import '../../../core/database/app_database.dart';
import '../../../core/financial_engine/credit_card_engine.dart';

/// Takvim gün hücrelerinde gösterilen işaret türleri.
enum MarkKind { income, subscription, cardPayment, statementClosing }

/// Tek bir takvim günündeki gelir, abonelik, kart ödemesi veya kesim işareti.
class DayMark {
  const DayMark({
    required this.kind,
    required this.title,
    this.amountKurus,
  });

  final MarkKind kind;
  final String title;
  final int? amountKurus;
}

/// Verilen ay için gün numarasına (1–31) göre takvim işaretlerini üretir.
Map<int, List<DayMark>> marksForMonth(
  DateTime month, {
  required List<RecurringRule> rules,
  required List<(Account, CreditCardProfile)> cards,
}) {
  final marks = <int, List<DayMark>>{};

  void addMark(int desiredDay, DayMark mark) {
    final day = CreditCardEngine.clampDayOfMonth(
      month.year,
      month.month,
      desiredDay,
    ).day;
    marks.putIfAbsent(day, () => <DayMark>[]).add(mark);
  }

  for (final rule in rules) {
    if (!rule.isActive || rule.deletedAt != null) continue;
    if (rule.kind == 'income') {
      addMark(
        rule.dayOfMonth,
        DayMark(
          kind: MarkKind.income,
          title: rule.title,
          amountKurus: rule.amountKurus,
        ),
      );
    } else if (rule.kind == 'subscription') {
      addMark(
        rule.dayOfMonth,
        DayMark(
          kind: MarkKind.subscription,
          title: rule.title,
          amountKurus: rule.amountKurus,
        ),
      );
    }
  }

  for (final (account, profile) in cards) {
    if (account.deletedAt != null || account.isArchived) continue;
    final minPaymentKurus = account.balanceKurus < 0
        ? (-account.balanceKurus * profile.minPaymentRate).round()
        : null;
    addMark(
      profile.dueDay,
      DayMark(
        kind: MarkKind.cardPayment,
        title: '${account.name} · Kart ödemesi',
        amountKurus: minPaymentKurus,
      ),
    );
    addMark(
      profile.closingDay,
      DayMark(
        kind: MarkKind.statementClosing,
        title: '${account.name} · Kesim',
      ),
    );
  }

  for (final list in marks.values) {
    list.sort((a, b) => a.kind.index.compareTo(b.kind.index));
  }

  return marks;
}
