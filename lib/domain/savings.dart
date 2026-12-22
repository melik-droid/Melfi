import 'dart:math';

import '../data/db/database.dart';

/// What a set-aside is held for: a goal or a wish item.
sealed class TargetRef {
  const TargetRef(this.id);

  final String id;

  bool matches(SetAside s);
}

class GoalRef extends TargetRef {
  const GoalRef(super.id);

  @override
  bool matches(SetAside s) => s.goalId == id;

  @override
  bool operator ==(Object other) => other is GoalRef && other.id == id;

  @override
  int get hashCode => Object.hash(GoalRef, id);
}

class ItemRef extends TargetRef {
  const ItemRef(super.id);

  @override
  bool matches(SetAside s) => s.wishItemId == id;

  @override
  bool operator ==(Object other) => other is ItemRef && other.id == id;

  @override
  int get hashCode => Object.hash(ItemRef, id);
}

/// The goal or item id a row is held for.
String targetIdOf(SetAside s) => s.goalId ?? s.wishItemId!;

/// What [t] holds in all accounts, each as [heldIn] counts it.
int savedFor(TargetRef t, Iterable<SetAside> all) {
  final accounts = {for (final s in all.where(t.matches)) s.accountId};
  return accounts.fold(0, (sum, id) => sum + heldIn(t, id, all));
}

/// What [t] holds in [accountId]. Two devices can each take the same money
/// back before they sync; the holding is then nothing, not less than nothing.
int heldIn(TargetRef t, String accountId, Iterable<SetAside> all) => max(
  0,
  all
      .where((s) => t.matches(s) && s.accountId == accountId)
      .fold(0, (sum, s) => sum + s.amountKurus),
);

/// Money reserved per account, counting only rows whose goal or item is in
/// [activeTargetIds]. A holding below zero counts as none, so it takes
/// nothing from what another goal or item holds there.
Map<String, int> reservedByAccount(
  Iterable<SetAside> all,
  Set<String> activeTargetIds,
) {
  final held = <(String, String), int>{};
  for (final s in all) {
    final target = targetIdOf(s);
    if (!activeTargetIds.contains(target)) continue;
    final key = (target, s.accountId);
    held[key] = (held[key] ?? 0) + s.amountKurus;
  }
  final out = <String, int>{};
  for (final MapEntry(key: (_, account), :value) in held.entries) {
    out[account] = (out[account] ?? 0) + max(0, value);
  }
  return out;
}

/// The account holding the most for [t]; a tie goes to the account whose
/// first row came first. Null when nothing is held.
String? mostHeldAccount(TargetRef t, Iterable<SetAside> all) {
  final held = <String, int>{};
  for (final s in all.where(t.matches)) {
    held[s.accountId] = (held[s.accountId] ?? 0) + s.amountKurus;
  }
  String? best;
  var most = 0;
  for (final MapEntry(:key, :value) in held.entries) {
    if (value > most) (best, most) = (key, value);
  }
  return best;
}
