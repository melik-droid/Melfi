import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/prefs.dart';
import '../../data/db/database.dart';
import '../../data/repos/savings_repo.dart';
import '../../domain/savings.dart';
import '../../l10n/l10n.dart';
import '../wallet/wallet_model.dart';

class GoalView {
  const GoalView(this.goal, this.savedKurus);

  final SavingsGoal goal;
  final int savedKurus;

  double get share => (savedKurus / goal.targetKurus).clamp(0.0, 1.0);
  int get leftKurus =>
      savedKurus >= goal.targetKurus ? 0 : goal.targetKurus - savedKurus;
  bool get done => savedKurus >= goal.targetKurus;
}

class ItemView {
  const ItemView(this.item, this.savedKurus);

  final WishItem item;
  final int savedKurus;

  double get share => (savedKurus / item.priceKurus).clamp(0.0, 1.0);
  bool get done => item.isGoal && savedKurus >= item.priceKurus;
}

/// The Birikim section as the screens show it.
class SavingsData {
  const SavingsData({
    required this.goals,
    required this.items,
    required this.bought,
    required this.dropped,
    required this.totalKurus,
    required this.droppedKurus,
    required this.reservedByAccount,
    required this.setAsides,
  });

  /// Active goals.
  final List<GoalView> goals;

  /// Active wish items.
  final List<ItemView> items;
  final List<WishItem> bought;
  final List<WishItem> dropped;

  /// Money set aside for active goals and items.
  final int totalKurus;
  final int droppedKurus;
  final Map<String, int> reservedByAccount;

  /// Rows in live accounts, oldest first.
  final List<SetAside> setAsides;
}

/// Builds [SavingsData]. Rows held in accounts outside [liveAccountIds]
/// (archived or deleted) count nowhere: archiving releases them.
SavingsData buildSavings({
  required List<SavingsGoal> goals,
  required List<WishItem> items,
  required List<SetAside> setAsides,
  required Set<String> liveAccountIds,
}) {
  final rows = [
    for (final s in setAsides)
      if (s.deletedAt == null && liveAccountIds.contains(s.accountId)) s,
  ];
  final activeGoals = [
    for (final g in goals)
      if (g.deletedAt == null && g.status == 'active')
        GoalView(g, savedFor(GoalRef(g.id), rows)),
  ];
  final live = [
    for (final i in items)
      if (i.deletedAt == null) i,
  ];
  final activeItems = [
    for (final i in live)
      if (i.status == 'active') ItemView(i, savedFor(ItemRef(i.id), rows)),
  ];
  final dropped = [
    for (final i in live)
      if (i.status == 'dropped') i,
  ];
  final reserved = reservedByAccount(rows, {
    for (final g in activeGoals) g.goal.id,
    for (final i in activeItems) i.item.id,
  })..removeWhere((_, v) => v == 0);
  return SavingsData(
    goals: activeGoals,
    items: activeItems,
    bought: [
      for (final i in live)
        if (i.status == 'bought') i,
    ],
    dropped: dropped,
    totalKurus: reserved.values.fold(0, (a, b) => a + b),
    droppedKurus: dropped.fold(0, (a, i) => a + i.priceKurus),
    reservedByAccount: reserved,
    setAsides: rows,
  );
}

/// "₺12.400 ayrıldı · ₺29.900 serbest", or "… · ₺1.500 eksik" when more is
/// reserved than the account holds. Null when nothing is reserved.
String? reserveLine(
  AppLocalizations l10n,
  AppPrefs prefs, {
  required int balanceKurus,
  required int reservedKurus,
}) {
  if (reservedKurus <= 0) return null;
  final free = balanceKurus - reservedKurus;
  final reserved = prefs.money(reservedKurus);
  return free >= 0
      ? l10n.savingsReservedFree(reserved, prefs.money(free))
      : l10n.savingsReservedShort(reserved, prefs.money(-free));
}

final _goalsStream = StreamProvider<List<SavingsGoal>>(
  (ref) => ref.watch(savingsRepoProvider).watchGoals(),
);

final _itemsStream = StreamProvider<List<WishItem>>(
  (ref) => ref.watch(savingsRepoProvider).watchItems(),
);

final _setAsidesStream = StreamProvider<List<SetAside>>(
  (ref) => ref.watch(savingsRepoProvider).watchSetAsides(),
);

/// Goals, wish items and set-asides, kept up to date.
final savingsProvider = Provider<AsyncValue<SavingsData>>((ref) {
  final goals = ref.watch(_goalsStream);
  final items = ref.watch(_itemsStream);
  final rows = ref.watch(_setAsidesStream);
  final wallet = ref.watch(walletProvider);
  for (final AsyncValue<Object?> p in [goals, items, rows, wallet]) {
    if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
  }
  final (g, i, r, w) = (goals.value, items.value, rows.value, wallet.value);
  if (g == null || i == null || r == null || w == null) {
    return const AsyncLoading();
  }
  return AsyncData(
    buildSavings(
      goals: g,
      items: i,
      setAsides: r,
      liveAccountIds: {for (final a in w.accounts) a.account.id},
    ),
  );
});

/// Money reserved per account; empty while loading.
final reservedProvider = Provider<Map<String, int>>(
  (ref) => ref.watch(savingsProvider).value?.reservedByAccount ?? const {},
);
