import '../../core/financial_engine/cash_flow_engine.dart';
import '../../core/financial_engine/credit_card_engine.dart';

/// Özet ekranındaki "Bu ay yapılacaklar" satırı.
class HomeTodo {
  const HomeTodo({
    required this.title,
    this.subtitle,
    this.amountKurus,
    required this.route,
  });

  final String title;
  final String? subtitle;
  final int? amountKurus;
  final String route;
}

/// Bu ay için yapılacakları sabit öncelik sırasıyla üretir.
List<HomeTodo> buildTodos(CashFlowInputs inputs, MonthFlow current) {
  final todayDate = DateTime(
    inputs.today.year,
    inputs.today.month,
    inputs.today.day,
  );
  final currentMonth = DateTime(todayDate.year, todayDate.month, 1);
  final todos = <HomeTodo>[];

  // 1. Gelir kuralı yoksa gelir ekleme hatırlatması.
  if (current.isEstimate) {
    todos.add(const HomeTodo(title: 'Gelirini ekle', route: '/money'));
  }

  // 2. Asgarisi bu ay tamamlanmamış kartlar. Son ödeme günü geçtiyse madde
  // kalır ve gecikme notu taşır.
  for (final (account, profile) in inputs.cards) {
    if (account.deletedAt != null || account.isArchived) continue;
    final dueDate = CreditCardEngine.clampDayOfMonth(
      todayDate.year,
      todayDate.month,
      profile.dueDay,
    );
    final isOverdue = dueDate.isBefore(todayDate);

    final minimum = CashFlowEngine.monthFlow(
      currentMonth,
      CashFlowInputs(
        today: inputs.today,
        transactions: inputs.transactions,
        cards: [(account, profile)],
        installmentItems: inputs.installmentItems,
      ),
    ).cardMinimumKurus;

    var paidThisMonth = 0;
    for (final tx in inputs.transactions) {
      if (tx.deletedAt != null) continue;
      if (tx.type == 'card_payment' &&
          tx.counterpartyAccountId == account.id &&
          _isSameMonth(tx.occurredAt, currentMonth)) {
        paidThisMonth += tx.amountKurus;
      }
    }

    if (paidThisMonth < minimum) {
      todos.add(
        HomeTodo(
          title: '${account.name} asgari ödemesi',
          subtitle: isOverdue ? 'Son ödeme günü geçti' : null,
          amountKurus: minimum - paidThisMonth,
          route: '/debt/card/${account.id}',
        ),
      );
    }
  }

  // 3. Bu ay taksiti olan ve henüz ödenmemiş krediler.
  final currentMonthIdx = _monthIndex(currentMonth);
  for (final loan in inputs.loans) {
    if (loan.isClosed || loan.deletedAt != null) continue;
    final k = currentMonthIdx - _monthIndex(loan.firstDueDate);
    if (k >= 0 && k < loan.termMonths && k >= loan.paidInstallments) {
      todos.add(
        HomeTodo(
          title: '${loan.name} taksiti',
          amountKurus: loan.monthlyInstallmentKurus,
          route: '/debt',
        ),
      );
    }
  }

  // 4. Serbest tutar negatifse açık uyarısı.
  if (current.freeKurus < 0) {
    todos.add(
      HomeTodo(
        title: 'Bu ay açık var',
        amountKurus: -current.freeKurus,
        route: '/plan',
      ),
    );
  }

  return todos;
}

int _monthIndex(DateTime date) => date.year * 12 + date.month;

bool _isSameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;
