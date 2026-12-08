import '../core/format/text.dart';
import '../data/db/database.dart';
import 'year_month.dart';

/// Whether [m] is listed and counted on [today]: not deleted, posted, and
/// dated today or earlier. An installment also shows once its month has
/// started, though its statement cut is still ahead.
bool isShown(Movement m, DateTime today) {
  if (m.deletedAt != null || m.status != 'posted') return false;
  if (!m.date.isAfter(today)) return true;
  return m.purchaseId != null && YearMonth.of(m.date) <= YearMonth.of(today);
}

/// What came in and went out. Transfers and payments never count.
class MonthTotals {
  const MonthTotals({this.income = 0, this.expense = 0});

  final int income;
  final int expense;

  int get left => income - expense;
}

MonthTotals totalsOf(Iterable<Movement> shown) {
  var income = 0;
  var expense = 0;
  for (final m in shown) {
    if (m.kind == 'income') {
      income += m.amountKurus;
    } else if (m.kind == 'expense') {
      expense += m.amountKurus;
    }
  }
  return MonthTotals(income: income, expense: expense);
}

/// Expense per day of [month]; index 0 is day 1.
List<int> dailyExpense(Iterable<Movement> shown, YearMonth month) {
  final days = List.filled(month.days, 0);
  for (final m in shown) {
    if (m.kind == 'expense' && month.contains(m.date)) {
      days[m.date.day - 1] += m.amountKurus;
    }
  }
  return days;
}

/// Income per day of [month]; index 0 is day 1.
List<int> dailyIncome(Iterable<Movement> shown, YearMonth month) {
  final days = List.filled(month.days, 0);
  for (final m in shown) {
    if (m.kind == 'income' && month.contains(m.date)) {
      days[m.date.day - 1] += m.amountKurus;
    }
  }
  return days;
}

/// Income less expense so far, day by day, for the first [days] days.
List<int> cumulativeNet(List<int> income, List<int> expense, {int? days}) {
  final count = days ?? income.length;
  final out = <int>[];
  var sum = 0;
  for (var i = 0; i < count; i++) {
    sum += income[i] - expense[i];
    out.add(sum);
  }
  return out;
}

/// The totals of [shown] as they stood on [day] of their month: what is dated
/// up to it, and the month's card installments, which count from the 1st.
MonthTotals totalsUpTo(Iterable<Movement> shown, int day) =>
    totalsOf(shown.where((m) => m.date.day <= day || m.purchaseId != null));

/// Income less expense so far, day by day, for the first [days] days of
/// [month]. Card installments count from the 1st, as the month's totals do.
List<int> cumulativeOf(Iterable<Movement> shown, YearMonth month, {int? days}) {
  final expense = dailyExpense(shown.where((m) => m.purchaseId == null), month);
  for (final m in shown) {
    if (m.purchaseId != null && m.kind == 'expense' && month.contains(m.date)) {
      expense[0] += m.amountKurus;
    }
  }
  return cumulativeNet(dailyIncome(shown, month), expense, days: days);
}

/// Newest first: date, then entry time, then id.
int compareMoves(Movement a, Movement b) {
  final byDate = b.date.compareTo(a.date);
  if (byDate != 0) return byDate;
  final byTime = b.createdAt.compareTo(a.createdAt);
  return byTime != 0 ? byTime : b.id.compareTo(a.id);
}

/// Display order: the fallback last, then sort order, creation, id.
int compareCategories(Category a, Category b) {
  if (a.isFallback != b.isFallback) return a.isFallback ? 1 : -1;
  final byOrder = a.sortOrder.compareTo(b.sortOrder);
  if (byOrder != 0) return byOrder;
  final byTime = a.createdAt.compareTo(b.createdAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

/// The category whose keyword is found in [note]. The longest keyword wins; a
/// tie goes to the category earlier in [categories] (display order, one kind).
Category? guessCategory(String note, Iterable<Category> categories) {
  final text = trLower(note);
  Category? best;
  var bestLength = 0;
  for (final category in categories) {
    for (final keyword in category.keywords) {
      final key = trLower(keyword);
      if (key.length > bestLength && text.contains(key)) {
        best = category;
        bestLength = key.length;
      }
    }
  }
  return best;
}
