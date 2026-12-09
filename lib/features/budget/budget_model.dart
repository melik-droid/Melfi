import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../ledger/ledger_model.dart';
import '../../l10n/l10n.dart';

/// The movements a month shows, as Hareketler counts them.
final _shownProvider = Provider.family<AsyncValue<List<Movement>>, YearMonth>((
  ref,
  month,
) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(monthMovesProvider(month))
      .whenData(
        (moves) => [
          for (final m in moves)
            if (isShown(m, today)) m,
        ],
      );
});

/// What each category took in a month, limit or not.
final spentProvider = Provider.family<AsyncValue<Map<String, int>>, YearMonth>(
  (ref, month) => ref.watch(_shownProvider(month)).whenData(spentByCategory),
);

/// A month against today's limits.
final budgetProvider = Provider.family<AsyncValue<Budget>, YearMonth>((
  ref,
  month,
) {
  final shown = ref.watch(_shownProvider(month));
  final categories = ref.watch(categoriesProvider);
  for (final AsyncValue<Object?> p in [shown, categories]) {
    if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
  }
  final s = shown.value;
  final c = categories.value;
  if (s == null || c == null) return const AsyncLoading();
  return AsyncData(
    budgetOf(
      c,
      s,
      warnPercent: ref.watch(prefsProvider.select((p) => p.budgetWarn)),
    ),
  );
});

/// The colour of a figure or a note in [state].
Color budgetInk(BudgetState state, MelfiColors c) => switch (state) {
  BudgetState.within => c.text,
  BudgetState.near => c.warn,
  BudgetState.over => c.danger,
};

/// The colour of a bar in [state].
Color budgetBar(BudgetState state, MelfiColors c) =>
    state == BudgetState.over ? c.dangerBar : budgetInk(state, c);

/// `₺150 kaldı`, or `₺150 aşıldı` once over.
String budgetLeftText(AppLocalizations l10n, AppPrefs prefs, int leftKurus) {
  if (leftKurus >= 0) return l10n.budgetLeftText(prefs.money(leftKurus));
  final over = -leftKurus;
  // With kuruş off, under half a lira would round to over by nothing.
  final shown = over < 50 ? prefs.copyWith(showKurus: true) : prefs;
  return l10n.budgetOverText(shown.money(over));
}
