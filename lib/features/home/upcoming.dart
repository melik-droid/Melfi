import '../../core/financial_engine/cash_flow_engine.dart';
import '../../core/financial_engine/credit_card_engine.dart';

/// Yaklaşan ödeme türü.
enum UpcomingKind { card, loan, bill }

/// Önümüzdeki günler için tek bir yaklaşan ödeme satırı.
class UpcomingPayment {
  const UpcomingPayment({
    required this.date,
    required this.title,
    required this.amountKurus,
    required this.kind,
    required this.route,
  });

  final DateTime date;
  final String title;
  final int amountKurus;
  final UpcomingKind kind;
  final String route;
}

/// Bugünden başlayarak `days` günlük (`today .. today + days - 1`) yaklaşan ödemeleri üretir.
List<UpcomingPayment> buildUpcoming(CashFlowInputs inputs, {int days = 14}) {
  if (days <= 0) return const [];

  final start = DateTime(inputs.today.year, inputs.today.month, inputs.today.day);
  final end = start.add(Duration(days: days - 1));

  final months = <DateTime>[];
  var cursor = DateTime(start.year, start.month, 1);
  final lastMonth = DateTime(end.year, end.month, 1);
  while (!cursor.isAfter(lastMonth)) {
    months.add(cursor);
    cursor = DateTime(cursor.year, cursor.month + 1, 1);
  }

  final items = <UpcomingPayment>[];

  for (final (account, profile) in inputs.cards) {
    if (account.deletedAt != null || account.isArchived) continue;
    for (final month in months) {
      final dueDate = CreditCardEngine.clampDayOfMonth(
        month.year,
        month.month,
        profile.dueDay,
      );
      if (dueDate.isBefore(start) || dueDate.isAfter(end)) continue;

      final amountKurus = CashFlowEngine.monthFlow(
        month,
        CashFlowInputs(
          today: inputs.today,
          transactions: inputs.transactions,
          cards: [(account, profile)],
          installmentItems: inputs.installmentItems,
        ),
      ).cardMinimumKurus;

      if (amountKurus > 0) {
        items.add(
          UpcomingPayment(
            date: dueDate,
            title: '${account.name} · Asgari ödeme',
            amountKurus: amountKurus,
            kind: UpcomingKind.card,
            route: '/debt/card/${account.id}',
          ),
        );
      }
      break;
    }
  }

  for (final loan in inputs.loans) {
    if (loan.isClosed || loan.deletedAt != null) continue;
    for (final month in months) {
      final k = _monthIndex(month) - _monthIndex(loan.firstDueDate);
      if (k < 0 || k >= loan.termMonths) continue;

      final dueDate = CreditCardEngine.clampDayOfMonth(
        month.year,
        month.month,
        loan.firstDueDate.day,
      );
      if (dueDate.isBefore(start) || dueDate.isAfter(end)) continue;

      items.add(
        UpcomingPayment(
          date: dueDate,
          title: loan.name,
          amountKurus: loan.monthlyInstallmentKurus,
          kind: UpcomingKind.loan,
          route: '/debt',
        ),
      );
    }
  }

  for (final rule in inputs.rules) {
    if (!rule.isActive || rule.deletedAt != null || rule.type != 'expense') {
      continue;
    }
    for (final month in months) {
      final dueDate = CreditCardEngine.clampDayOfMonth(
        month.year,
        month.month,
        rule.dayOfMonth,
      );
      if (dueDate.isBefore(start) || dueDate.isAfter(end)) continue;

      items.add(
        UpcomingPayment(
          date: dueDate,
          title: rule.title,
          amountKurus: rule.amountKurus,
          kind: UpcomingKind.bill,
          route: '/money',
        ),
      );
    }
  }

  items.sort((a, b) => a.date.compareTo(b.date));
  return items;
}

int _monthIndex(DateTime date) => date.year * 12 + date.month;
