import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/db/database.dart';
import '../../data/repos/categories_repo.dart';
import '../../data/repos/moves_repo.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';

/// Reference tables needed to format movements into view models.
class LedgerLookup {
  const LedgerLookup({
    required this.categories,
    required this.names,
    required this.purchases,
  });

  final Map<String, Category> categories;
  final Map<String, String> names;
  final Map<String, InstallmentPurchase> purchases;
}

enum MoveTone { income, expense, neutral }

/// One movement, ready for a row or detail view.
class MoveView {
  const MoveView({
    required this.move,
    required this.title,
    required this.meta,
    required this.tone,
    this.category,
    this.purchase,
    this.payName = '',
  });

  final Movement move;
  final String title;
  final String meta;

  /// The account or card, or `A → B` for money moving between two.
  final String payName;
  final MoveTone tone;
  final Category? category;
  final InstallmentPurchase? purchase;

  /// Effective tone, flipping transfers into/out of [forAccount].
  MoveTone toneFor({String? forAccount}) {
    if (forAccount != null && move.kind == 'transfer') {
      if (move.toAccountId == forAccount) return MoveTone.income;
      if (move.accountId == forAccount) return MoveTone.expense;
    }
    return tone;
  }

  /// Signed amount text for [prefs]; transfers take `+`/`−` when shown inside
  /// [forAccount].
  String amountText(AppPrefs prefs, {String? forAccount}) =>
      switch (toneFor(forAccount: forAccount)) {
        MoveTone.income => prefs.money(move.amountKurus, plusSign: true),
        MoveTone.expense => prefs.money(-move.amountKurus),
        MoveTone.neutral => prefs.money(move.amountKurus),
      };
}

/// Builds a [MoveView] from a database row and lookup tables.
MoveView moveView(Movement m, LedgerLookup l) {
  final category = m.categoryId == null ? null : l.categories[m.categoryId];
  final purchase = m.purchaseId == null ? null : l.purchases[m.purchaseId];
  String name(String? id) => (id != null ? l.names[id] : null) ?? '—';
  final catName = category?.name ?? '—';

  final trimmedNote = m.note?.trim();
  final title = trimmedNote != null && trimmedNote.isNotEmpty
      ? trimmedNote
      : category?.name ??
            switch (m.kind) {
              'transfer' => 'Aktarım',
              'card_payment' => 'Kart ödemesi',
              'debt_payment' => 'Borç ödemesi',
              _ => '—',
            };

  final tone = switch (m.kind) {
    'income' => MoveTone.income,
    'expense' => MoveTone.expense,
    _ => MoveTone.neutral,
  };

  final payName = switch (m.kind) {
    'transfer' => '${name(m.accountId)} → ${name(m.toAccountId)}',
    'card_payment' => '${name(m.accountId)} → ${name(m.cardId)}',
    'debt_payment' => '${name(m.accountId)} → ${name(m.personalDebtId)}',
    _ => name(m.cardId ?? m.accountId),
  };

  final String meta;
  if (m.status == 'pending') {
    meta = 'Onay bekliyor · ${name(m.cardId ?? m.accountId)}';
  } else if (m.purchaseId != null) {
    final count = purchase?.installmentCount;
    final part = count != null
        ? '${m.installmentNo}/$count'
        : '${m.installmentNo ?? '—'}';
    final cut = '${m.date.day} ${monthShort(m.date.month)}';
    meta = 'Taksit $part · $cut ekstresi · ${name(m.cardId)}';
  } else {
    meta = switch (m.kind) {
      'expense' => '$catName · ${name(m.cardId ?? m.accountId)}',
      'income' => '$catName · ${name(m.accountId)}',
      'transfer' || 'card_payment' || 'debt_payment' => payName,
      _ => catName,
    };
  }

  return MoveView(
    move: m,
    title: title,
    meta: meta,
    payName: payName,
    tone: tone,
    category: category,
    purchase: purchase,
  );
}

/// The previous month as far as this one has gone: up to [day], or the whole
/// month when [day] is null (a month that is over).
class MonthCompare {
  const MonthCompare({
    required this.month,
    required this.day,
    required this.previous,
  });

  final YearMonth month;
  final int? day;
  final MonthTotals previous;
}

/// `Ekim'in 28'ine göre`, or `Ekim'e göre` for a whole month.
String compareLabel(MonthCompare c) {
  final day = c.day;
  return day == null
      ? '${monthDative(c.month.month)} göre'
      : '${monthGenitive(c.month.month)} ${dayDative(day)} göre';
}

/// Everything a month view needs: shown movements, totals, previous month and
/// daily expense bars.
class MonthLedger {
  const MonthLedger({
    required this.month,
    required this.moves,
    required this.totals,
    required this.previous,
    required this.hasEarlier,
    required this.daily,
    this.compare,
    this.cumulative = const [],
    this.previousCumulative = const [],
  });

  final YearMonth month;
  final List<MoveView> moves;
  final MonthTotals totals;
  final MonthTotals previous;
  final bool hasEarlier;
  final List<int> daily;

  /// Null when the previous month shows nothing, or for a month to come.
  final MonthCompare? compare;

  /// Income less expense so far, by day: up to today in the current month.
  final List<int> cumulative;

  /// The same for the whole previous month.
  final List<int> previousCumulative;
}

/// Filters [moves] by [isShown], sorts newest first, and summarises [month].
MonthLedger buildMonth({
  required YearMonth month,
  required List<Movement> moves,
  required Map<YearMonth, MonthTotals> totals,
  required LedgerLookup lookup,
  required DateTime today,
  List<Movement> previousMoves = const [],
}) {
  final shown = [
    for (final m in moves)
      if (isShown(m, today)) m,
  ]..sort(compareMoves);
  final before = month + -1;
  final shownBefore = [
    for (final m in previousMoves)
      if (isShown(m, today) && before.contains(m.date)) m,
  ];
  final current = YearMonth.of(today);
  final dayCount = month == current
      ? today.day
      : (month < current ? month.days : 0);
  final daily = dailyExpense(shown, month);
  final compareDay = month == current ? math.min(today.day, before.days) : null;
  final compare = shownBefore.isEmpty || month > current
      ? null
      : MonthCompare(
          month: before,
          day: compareDay,
          previous: compareDay == null
              ? totalsOf(shownBefore)
              : totalsUpTo(shownBefore, compareDay),
        );
  return MonthLedger(
    month: month,
    moves: [for (final m in shown) moveView(m, lookup)],
    totals: totalsOf(shown),
    previous: totals[month + -1] ?? const MonthTotals(),
    hasEarlier: totals.keys.any((k) => k < month),
    daily: daily,
    compare: compare,
    cumulative: cumulativeNet(dailyIncome(shown, month), daily, days: dayCount),
    previousCumulative: cumulativeNet(
      dailyIncome(shownBefore, before),
      dailyExpense(shownBefore, before),
    ),
  );
}

/// An installment purchase that still has at least one future installment.
class OngoingPurchase {
  const OngoingPurchase({
    required this.purchase,
    required this.shown,
    required this.perKurus,
    required this.leftKurus,
    required this.firstCut,
  });

  final InstallmentPurchase purchase;
  final int shown;
  final int perKurus;
  final int leftKurus;
  final DateTime firstCut;
}

/// Purchases on [cardId] that still have at least one installment not shown on
/// [today].
List<OngoingPurchase> ongoingPurchases(
  String cardId,
  Iterable<InstallmentPurchase> purchases,
  Iterable<Movement> installments,
  DateTime today,
) {
  final byPurchase = <String, List<Movement>>{};
  for (final m in installments) {
    final pid = m.purchaseId;
    if (pid != null && m.deletedAt == null) {
      (byPurchase[pid] ??= []).add(m);
    }
  }

  final out = <OngoingPurchase>[];
  for (final p in purchases) {
    if (p.cardId != cardId || p.deletedAt != null) continue;
    final rows = byPurchase[p.id];
    if (rows == null || rows.isEmpty) continue;
    rows.sort((a, b) => (a.installmentNo ?? 0).compareTo(b.installmentNo ?? 0));
    var shown = 0;
    var leftKurus = 0;
    var remaining = 0;
    for (final m in rows) {
      if (isShown(m, today)) {
        shown++;
      } else {
        remaining++;
        leftKurus += m.amountKurus;
      }
    }
    if (remaining == 0) continue;
    out.add(
      OngoingPurchase(
        purchase: p,
        shown: shown,
        perKurus: rows.last.amountKurus,
        leftKurus: leftKurus,
        firstCut: rows.first.date,
      ),
    );
  }
  out.sort((a, b) {
    final byDate = b.purchase.purchaseDate.compareTo(a.purchase.purchaseDate);
    if (byDate != 0) return byDate;
    final byTime = b.purchase.createdAt.compareTo(a.purchase.createdAt);
    return byTime != 0 ? byTime : b.purchase.id.compareTo(a.purchase.id);
  });
  return out;
}

final categoriesProvider = StreamProvider<List<Category>>(
  (ref) => ref.watch(categoriesRepoProvider).watchAll(),
);

final purchasesProvider = StreamProvider<Map<String, InstallmentPurchase>>(
  (ref) => ref
      .watch(movesRepoProvider)
      .watchPurchases()
      .map((rows) => {for (final p in rows) p.id: p}),
);

final namesProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(movesRepoProvider).watchNames(),
);

final lookupProvider = Provider<AsyncValue<LedgerLookup>>((ref) {
  final categories = ref.watch(categoriesProvider);
  final names = ref.watch(namesProvider);
  final purchases = ref.watch(purchasesProvider);
  for (final AsyncValue<Object?> p in [categories, names, purchases]) {
    if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
  }
  final c = categories.value;
  final n = names.value;
  final p = purchases.value;
  if (c == null || n == null || p == null) return const AsyncLoading();
  return AsyncData(
    LedgerLookup(
      categories: {for (final cat in c) cat.id: cat},
      names: n,
      purchases: p,
    ),
  );
});

final monthTotalsProvider = StreamProvider<Map<YearMonth, MonthTotals>>(
  (ref) =>
      ref.watch(movesRepoProvider).watchMonthTotals(ref.watch(todayProvider)),
);

final monthMovesProvider = StreamProvider.family<List<Movement>, YearMonth>(
  (ref, month) => ref.watch(movesRepoProvider).watchMonth(month),
);

final monthLedgerProvider = Provider.family<AsyncValue<MonthLedger>, YearMonth>(
  (ref, month) {
    final moves = ref.watch(monthMovesProvider(month));
    final before = ref.watch(monthMovesProvider(month + -1));
    final totals = ref.watch(monthTotalsProvider);
    final lookup = ref.watch(lookupProvider);
    for (final AsyncValue<Object?> p in [moves, before, totals, lookup]) {
      if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
    }
    final m = moves.value;
    final t = totals.value;
    final l = lookup.value;
    final b = before.value;
    if (m == null || b == null || t == null || l == null) {
      return const AsyncLoading();
    }
    return AsyncData(
      buildMonth(
        month: month,
        moves: m,
        previousMoves: b,
        totals: t,
        lookup: l,
        today: ref.watch(todayProvider),
      ),
    );
  },
);

final allMovesProvider = StreamProvider.autoDispose<List<Movement>>(
  (ref) => ref.watch(movesRepoProvider).watchAll(),
);

final moveProvider = StreamProvider.family<Movement?, String>(
  (ref, id) => ref.watch(movesRepoProvider).watchMove(id),
);

final installmentMovesProvider = StreamProvider<List<Movement>>(
  (ref) => ref.watch(movesRepoProvider).watchInstallments(),
);

final ongoingProvider =
    Provider.family<AsyncValue<List<OngoingPurchase>>, String>((ref, cardId) {
      final purchases = ref.watch(purchasesProvider);
      final installments = ref.watch(installmentMovesProvider);
      for (final AsyncValue<Object?> p in [purchases, installments]) {
        if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
      }
      final p = purchases.value;
      final i = installments.value;
      if (p == null || i == null) return const AsyncLoading();
      return AsyncData(
        ongoingPurchases(cardId, p.values, i, ref.watch(todayProvider)),
      );
    });

/// First month with income or expense through the current month.
final monthRangeProvider = Provider<({YearMonth first, YearMonth last})>((ref) {
  final last = YearMonth.of(ref.watch(todayProvider));
  final totals = ref.watch(monthTotalsProvider).value;
  var first = last;
  if (totals != null) {
    for (final m in totals.keys) {
      if (m < first) first = m;
    }
  }
  return (first: first, last: last);
});

/// The month the user picked, or `null` to follow the current calendar month.
class SelectedMonth extends Notifier<YearMonth?> {
  @override
  YearMonth? build() => null;

  void show(YearMonth m) {
    final (:first, :last) = ref.read(monthRangeProvider);
    final clamped = m < first
        ? first
        : m > last
        ? last
        : m;
    state = clamped == last ? null : clamped;
  }

  void thisMonth() => state = null;

  void step(int by) {
    final current = state ?? YearMonth.of(ref.read(todayProvider));
    show(current + by);
  }
}

final selectedMonthProvider = NotifierProvider<SelectedMonth, YearMonth?>(
  SelectedMonth.new,
);

/// The month shown by Özet and Hareketler; follows the day while unselected.
final viewedMonthProvider = Provider<YearMonth>(
  (ref) =>
      ref.watch(selectedMonthProvider) ??
      YearMonth.of(ref.watch(todayProvider)),
);
