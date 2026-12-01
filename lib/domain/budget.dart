import '../data/db/database.dart';
import 'ledger.dart';

/// How a month's spending stands against a limit.
enum BudgetState { within, near, over }

/// One category with a limit, in one month.
class BudgetLine {
  const BudgetLine({
    required this.category,
    required this.spentKurus,
    required this.limitKurus,
    required this.state,
  });

  final Category category;
  final int spentKurus;
  final int limitKurus;
  final BudgetState state;

  /// Negative once over.
  int get leftKurus => limitKurus - spentKurus;

  /// The filled part of the bar, 0 to 1.
  double get share => _share(spentKurus, limitKurus);
}

/// A month's spending in every category that has a limit.
class Budget {
  const Budget(this.lines);

  final List<BudgetLine> lines;

  int get spentKurus => lines.fold(0, (sum, l) => sum + l.spentKurus);

  int get limitKurus => lines.fold(0, (sum, l) => sum + l.limitKurus);

  bool get over => spentKurus > limitKurus;

  double get share => _share(spentKurus, limitKurus);

  List<BudgetLine> get overLines => _where(BudgetState.over);

  List<BudgetLine> get nearLines => _where(BudgetState.near);

  bool get isEmpty => lines.isEmpty;

  List<BudgetLine> _where(BudgetState state) => [
    for (final l in lines)
      if (l.state == state) l,
  ];
}

double _share(int spent, int limit) =>
    limit <= 0 ? 0 : (spent / limit).clamp(0, 1).toDouble();

/// What each category took out of the movements a month shows.
Map<String, int> spentByCategory(Iterable<Movement> shown) {
  final spent = <String, int>{};
  for (final m in shown) {
    final id = m.categoryId;
    if (m.kind != 'expense' || id == null) continue;
    spent[id] = (spent[id] ?? 0) + m.amountKurus;
  }
  return spent;
}

/// Whether [c] is an expense category still without a limit.
bool lacksLimit(Category c) =>
    c.deletedAt == null &&
    c.kind == 'expense' &&
    (c.monthlyLimitKurus ?? 0) <= 0;

/// The budget of the movements a month shows. Only live expense categories with
/// a limit take part; a category is near its limit from [warnPercent] of it.
Budget budgetOf(
  Iterable<Category> categories,
  Iterable<Movement> shown, {
  required int warnPercent,
}) {
  final spent = spentByCategory(shown);
  final limited = [
    for (final c in categories)
      if (c.deletedAt == null &&
          c.kind == 'expense' &&
          (c.monthlyLimitKurus ?? 0) > 0)
        c,
  ]..sort(compareCategories);
  return Budget([
    for (final c in limited)
      _line(c, spent[c.id] ?? 0, c.monthlyLimitKurus!, warnPercent),
  ]);
}

BudgetLine _line(Category category, int spent, int limit, int warnPercent) =>
    BudgetLine(
      category: category,
      spentKurus: spent,
      limitKurus: limit,
      state: budgetState(spent, limit, warnPercent),
    );

/// Over only above the limit; near from [warnPercent] of it up to the limit.
BudgetState budgetState(int spent, int limit, int warnPercent) => spent > limit
    ? BudgetState.over
    : spent * 100 >= limit * warnPercent
    ? BudgetState.near
    : BudgetState.within;
