import '../../core/format/dates.dart';
import '../../core/format/text.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../ledger/ledger_model.dart';
import '../../l10n/l10n.dart';

enum MoveFilter { all, expense, income, recurring }

/// A labelled section of movements with its total shown expense.
class MoveGroup {
  const MoveGroup({
    required this.label,
    required this.expenseKurus,
    required this.items,
  });

  final String label;
  final int expenseKurus;
  final List<MoveView> items;
}

/// Whether [v] passes [filter].
bool matchesFilter(MoveView v, MoveFilter filter) => switch (filter) {
  MoveFilter.all => true,
  MoveFilter.expense => v.move.kind == 'expense',
  MoveFilter.income => v.move.kind == 'income',
  MoveFilter.recurring => v.move.ruleId != null,
};

/// Whether [v]'s title, category, or payment names contain [query]
/// (Turkish case-insensitive).
bool matchesQuery(MoveView v, String query, LedgerLookup l) {
  final needle = trLower(query.trim());
  if (needle.isEmpty) return true;
  final m = v.move;
  final categoryName =
      v.category?.name ??
      (m.categoryId != null ? l.categories[m.categoryId]?.name : null);
  final parts = <String>[
    v.title,
    ?categoryName,
    if (m.accountId != null) ?l.names[m.accountId],
    if (m.cardId != null) ?l.names[m.cardId],
    if (m.toAccountId != null) ?l.names[m.toAccountId],
    if (m.personalDebtId != null) ?l.names[m.personalDebtId],
  ];
  return trLower(parts.join(' ')).contains(needle);
}

/// Groups [views] by calendar day, newest first.
List<MoveGroup> groupByDay(
  AppLocalizations l10n,
  List<MoveView> views,
  DateTime today,
) {
  if (views.isEmpty) return const [];
  final sorted = [...views]..sort((a, b) => compareMoves(a.move, b.move));
  final byDay = <DateTime, List<MoveView>>{};
  for (final v in sorted) {
    (byDay[dateOnly(v.move.date)] ??= []).add(v);
  }
  return [
    for (final entry in byDay.entries)
      MoveGroup(
        label: l10n.dayGroupLabel(entry.key, today: today),
        expenseKurus: _sumExpenses(entry.value),
        items: entry.value,
      ),
  ];
}

/// Groups [views] by calendar month (`Ekim 2026`), newest first.
List<MoveGroup> groupByMonth(AppLocalizations l10n, List<MoveView> views) {
  if (views.isEmpty) return const [];
  final sorted = [...views]..sort((a, b) => compareMoves(a.move, b.move));
  final byMonth = <YearMonth, List<MoveView>>{};
  for (final v in sorted) {
    (byMonth[YearMonth.of(v.move.date)] ??= []).add(v);
  }
  return [
    for (final entry in byMonth.entries)
      MoveGroup(
        label: entry.key.title(l10n),
        expenseKurus: _sumExpenses(entry.value),
        items: entry.value,
      ),
  ];
}

int _sumExpenses(List<MoveView> items) {
  var total = 0;
  for (final v in items) {
    if (v.move.kind == 'expense' && v.move.status == 'posted') {
      total += v.move.amountKurus;
    }
  }
  return total;
}
