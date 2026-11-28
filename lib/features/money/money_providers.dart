import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../home/home_providers.dart';

/// Annual inflation rate as a decimal fraction (e.g. 0.45 for %45).
/// Returns null until Plan 7 wires EVDS data.
final inflationRateProvider = Provider<double?>((ref) => null);

/// Summary of an active installment plan derived from its unpaid items.
class ActiveInstallmentSummary {
  const ActiveInstallmentSummary({
    required this.planId,
    required this.title,
    required this.remainingCount,
    required this.totalCount,
    required this.monthlyKurus,
  });

  final String planId;
  final String title;
  final int remainingCount;
  final int totalCount;
  final int monthlyKurus;
}

/// Active installment plans with remaining unpaid count and monthly amount.
final activeInstallmentSummariesProvider =
    FutureProvider<List<ActiveInstallmentSummary>>((ref) async {
      final items =
          ref.watch(upcomingInstallmentsStreamProvider).value ??
          const <InstallmentItem>[];
      final activeItems = [
        for (final item in items)
          if (!item.isPaid && item.deletedAt == null) item,
      ];
      if (activeItems.isEmpty) {
        return const <ActiveInstallmentSummary>[];
      }

      final byPlan = <String, List<InstallmentItem>>{};
      for (final item in activeItems) {
        byPlan.putIfAbsent(item.planId, () => <InstallmentItem>[]).add(item);
      }

      final db = ref.watch(databaseProvider);
      final planIds = byPlan.keys.toList(growable: false);
      final plans =
          await (db.select(db.installmentPlans)..where(
                (t) => t.id.isIn(planIds) & t.deletedAt.isNull(),
              ))
              .get();
      final planById = {for (final p in plans) p.id: p};

      return [
        for (final entry in byPlan.entries)
          () {
            final planItems = entry.value;
            final plan = planById[entry.key];
            return ActiveInstallmentSummary(
              planId: entry.key,
              title: plan?.description ?? 'Taksit',
              remainingCount: planItems.length,
              totalCount: plan?.installmentCount ?? planItems.first.totalInstallments,
              monthlyKurus: planItems.first.amountKurus,
            );
          }(),
      ];
    });

/// One budgeted expense category row for Yaşam giderleri.
class LivingBudgetRow {
  const LivingBudgetRow({
    required this.category,
    required this.budget,
    required this.spentKurus,
    required this.lastYearSpentKurus,
  });

  final Category category;
  final Budget budget;
  final int spentKurus;
  final int lastYearSpentKurus;
}

/// Effective budgets joined with expense categories, this month's spend,
/// and last year's same-month spend.
final livingBudgetRowsProvider = Provider<List<LivingBudgetRow>>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final yearMonth =
      '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}';
  final lastYearMonth = DateTime(month.year - 1, month.month, 1);

  final budgets =
      ref.watch(monthBudgetsProvider(yearMonth)).value ?? const <Budget>[];
  final categories =
      ref.watch(categoriesStreamProvider).value ?? const <Category>[];
  final monthTxs =
      ref.watch(monthTransactionsProvider(month)).value ??
      const <Transaction>[];
  final lastYearTxs =
      ref.watch(monthTransactionsProvider(lastYearMonth)).value ??
      const <Transaction>[];

  final expenseCats = <String, Category>{
    for (final c in categories)
      if (c.kind == 'expense' && c.deletedAt == null) c.id: c,
  };

  final spentByCat = <String, int>{};
  for (final tx in monthTxs) {
    if (tx.deletedAt != null || tx.type != 'expense') continue;
    final catId = tx.categoryId;
    if (catId != null) {
      spentByCat[catId] = (spentByCat[catId] ?? 0) + tx.amountKurus;
    }
  }

  final lastYearByCat = <String, int>{};
  for (final tx in lastYearTxs) {
    if (tx.deletedAt != null || tx.type != 'expense') continue;
    final catId = tx.categoryId;
    if (catId != null) {
      lastYearByCat[catId] = (lastYearByCat[catId] ?? 0) + tx.amountKurus;
    }
  }

  final rows = <LivingBudgetRow>[];
  for (final budget in budgets) {
    if (budget.deletedAt != null || budget.limitKurus <= 0) continue;
    final cat = expenseCats[budget.categoryId];
    if (cat == null) continue;
    rows.add(
      LivingBudgetRow(
        category: cat,
        budget: budget,
        spentKurus: spentByCat[cat.id] ?? 0,
        lastYearSpentKurus: lastYearByCat[cat.id] ?? 0,
      ),
    );
  }
  rows.sort((a, b) => a.category.name.compareTo(b.category.name));
  return rows;
});
