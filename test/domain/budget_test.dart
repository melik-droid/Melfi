import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/budget.dart';

final entered = DateTime(2026, 11, 1, 9);

Category cat(
  String id, {
  int? limit,
  String kind = 'expense',
  bool fallback = false,
  int order = 0,
  DateTime? deletedAt,
}) => Category(
  id: id,
  createdAt: entered,
  updatedAt: entered,
  deletedAt: deletedAt,
  name: id,
  nameKey: id,
  kind: kind,
  icon: 'tag',
  keywords: const [],
  monthlyLimitKurus: limit,
  isFallback: fallback,
  sortOrder: order,
);

var _n = 0;
Movement spend(
  String? category,
  int amount, {
  String kind = 'expense',
  String? purchase,
}) => Movement(
  id: 'm${_n++}',
  createdAt: entered,
  updatedAt: entered,
  kind: kind,
  amountKurus: amount,
  date: DateTime(2026, 11, 10),
  categoryId: category,
  purchaseId: purchase,
  installmentNo: purchase == null ? null : 2,
  status: 'posted',
  generated: false,
);

BudgetState stateAt(int spent, int percent, {int limit = 10000}) => budgetOf(
  [cat('a', limit: limit)],
  [if (spent > 0) spend('a', spent)],
  warnPercent: percent,
).lines.single.state;

void main() {
  test('lines follow category order and add up', () {
    final budget = budgetOf(
      [
        cat('diger', limit: 5000, fallback: true),
        cat('yemek', limit: 30000, order: 1),
        cat('market', limit: 80000, order: 0),
      ],
      [
        spend('market', 20000),
        spend('market', 1050),
        spend('yemek', 3000),
        spend('diger', 700),
      ],
      warnPercent: 90,
    );
    expect(
      [for (final l in budget.lines) l.category.id],
      ['market', 'yemek', 'diger'],
    );
    expect([for (final l in budget.lines) l.spentKurus], [21050, 3000, 700]);
    expect([for (final l in budget.lines) l.limitKurus], [80000, 30000, 5000]);
    expect(budget.lines.first.leftKurus, 58950);
    expect(budget.lines.first.share, closeTo(21050 / 80000, 1e-9));
    expect(budget.spentKurus, 24750);
    expect(budget.limitKurus, 115000);
    expect(budget.share, closeTo(24750 / 115000, 1e-9));
    expect(budget.over, false);
    expect(budget.isEmpty, false);
  });

  test('categories without a limit, income and deleted ones are left out', () {
    final budget = budgetOf(
      [
        cat('market', limit: 80000),
        cat('yemek'),
        cat('maas', kind: 'income', limit: 100),
        cat('eski', limit: 100, deletedAt: entered),
      ],
      [
        spend('market', 1000),
        spend('yemek', 5000),
        spend('maas', 9000, kind: 'income'),
        spend('market', 7000, kind: 'income'),
        spend('market', 7000, kind: 'transfer'),
        spend('market', 7000, kind: 'card_payment'),
        spend(null, 400),
        spend('eski', 300),
      ],
      warnPercent: 90,
    );
    expect([for (final l in budget.lines) l.category.id], ['market']);
    expect(budget.spentKurus, 1000);
    expect(budget.limitKurus, 80000);
  });

  test('no limit anywhere is an empty budget', () {
    final budget = budgetOf(
      [cat('market')],
      [spend('market', 1000)],
      warnPercent: 90,
    );
    expect(budget.isEmpty, true);
    expect(budget.spentKurus, 0);
    expect(budget.limitKurus, 0);
    expect(budget.share, 0);
    expect(budget.over, false);
  });

  test('the limit itself is not over, one kuruş more is', () {
    expect(stateAt(10000, 90), BudgetState.near);
    expect(stateAt(10001, 90), BudgetState.over);
    final equal = budgetOf(
      [cat('a', limit: 10000)],
      [spend('a', 10000)],
      warnPercent: 90,
    );
    expect(equal.over, false);
    expect(equal.lines.single.leftKurus, 0);
    expect(equal.share, 1);
  });

  test('the warning starts at the chosen share', () {
    for (final percent in [80, 90, 100]) {
      final at = percent * 100;
      expect(stateAt(at, percent), BudgetState.near, reason: '$percent');
      expect(stateAt(at - 1, percent), BudgetState.within, reason: '$percent');
    }
    expect(stateAt(0, 80), BudgetState.within);
    expect(stateAt(10001, 100), BudgetState.over);
  });

  test('an installment counts the part of its month', () {
    // Hareketler gives the month one row per installment.
    final budget = budgetOf(
      [cat('elektronik', limit: 100000)],
      [spend('elektronik', 25000, purchase: 'tv')],
      warnPercent: 90,
    );
    expect(budget.spentKurus, 25000);
  });

  test('overspending fills the bar and shows what is above', () {
    final budget = budgetOf(
      [cat('a', limit: 10000), cat('b', limit: 10000, order: 1)],
      [spend('a', 25000), spend('b', 9500)],
      warnPercent: 90,
    );
    expect(budget.lines.first.share, 1);
    expect(budget.lines.first.leftKurus, -15000);
    expect([for (final l in budget.overLines) l.category.id], ['a']);
    expect([for (final l in budget.nearLines) l.category.id], ['b']);
    expect(budget.over, true);
    expect(budget.share, 1);
  });
}
