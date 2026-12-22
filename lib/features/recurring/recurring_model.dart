import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/sync_service.dart';
import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';
import '../../domain/recurrence.dart';
import '../ledger/ledger_model.dart';
import '../wallet/wallet_model.dart';
import '../../l10n/l10n.dart';

final rulesProvider = StreamProvider<List<RecurringRule>>(
  (ref) => ref.watch(recurringRepoProvider).watchRules(),
);

/// Records written by each rule.
final writtenProvider = StreamProvider<Map<String, int>>(
  (ref) => ref.watch(recurringRepoProvider).watchWritten(),
);

/// The dates each rule has written.
final ruleDatesProvider = StreamProvider<Map<String, List<RuleDate>>>(
  (ref) => ref.watch(recurringRepoProvider).watchDates(),
);

final pendingProvider = StreamProvider<List<Movement>>(
  (ref) => ref.watch(recurringRepoProvider).watchPending(),
);

/// How long writing what is due waits for the account's records.
const _pullWait = Duration(seconds: 3);

/// Writes what is due, at launch and whenever the day changes.
final generationProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(recurringRepoProvider);
  final today = ref.watch(todayProvider);
  // With an account, another device may have written it or changed the rule.
  if (ref.watch(syncEngineProvider) case final engine?) {
    try {
      await engine.pull().timeout(_pullWait);
    } catch (_) {
      // Sync reports its own failures; what is due is written either way.
    }
    // Asked again meanwhile: the newer call writes.
    if (!ref.mounted) return 0;
  }
  return repo.generate(today);
});

/// A rule with what the screens need to know about it.
class RuleView {
  const RuleView({
    required this.rule,
    required this.next,
    required this.payment,
    required this.payable,
  });

  final RecurringRule rule;

  /// The next date to come, or null when the rule has ended.
  final DateTime? next;

  /// The account's or card's name.
  final String payment;

  /// Whether that account or card is still in use.
  final bool payable;

  bool get paused => rule.pausedAt != null;

  /// Whether it will write something again.
  bool get running => !paused && payable && next != null;

  /// Why the rule behaves differently, if it does.
  String? tag(AppLocalizations l10n) {
    if (next == null) return l10n.ruleTagEnded;
    if (paused) return l10n.ruleTagPaused;
    if (!payable) return l10n.ruleTagArchived;
    if (rule.isVariable) return l10n.ruleTagVariable;
    return rule.autoPost ? null : l10n.ruleTagAsks;
  }
}

/// Running rules first by next date, the rest after them.
List<RuleView> ruleViews(
  Iterable<RecurringRule> rules, {
  required Map<String, int> written,
  required Wallet wallet,
  required Map<String, String> names,
  required DateTime today,
}) {
  final live = {
    ...wallet.accounts.map((a) => a.account.id),
    ...wallet.cards.map((c) => c.card.id),
  };
  final views = [
    for (final r in rules)
      RuleView(
        rule: r,
        next: nextDates(
          r,
          today: today,
          written: written[r.id] ?? 0,
          count: 1,
        ).firstOrNull,
        payment: names[r.cardId ?? r.accountId] ?? '—',
        payable: live.contains(r.cardId ?? r.accountId),
      ),
  ];
  return views..sort((a, b) {
    if (a.running != b.running) return a.running ? -1 : 1;
    final x = a.next, y = b.next;
    if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
    return x.compareTo(y);
  });
}

/// [ruleViews] of everything saved; empty while it loads.
final ruleViewsProvider = Provider<List<RuleView>>((ref) {
  final rules = ref.watch(rulesProvider).value;
  final written = ref.watch(writtenProvider).value;
  final wallet = ref.watch(walletProvider).value;
  final names = ref.watch(namesProvider).value;
  if (rules == null || written == null || wallet == null || names == null) {
    return const [];
  }
  return ruleViews(
    rules,
    written: written,
    wallet: wallet,
    names: names,
    today: ref.watch(todayProvider),
  );
});

/// The running rules still to come after [today], soonest first.
List<RuleView> nextRules(List<RuleView> views, DateTime today) => [
  for (final v in views)
    if (v.running && v.next!.isAfter(today)) v,
]..sort((a, b) => a.next!.compareTo(b.next!));

/// The running rules that share the soonest date after [today].
List<RuleView> upcomingRules(List<RuleView> views, DateTime today) {
  final ahead = [
    for (final v in views)
      if (v.running && v.next!.isAfter(today)) v,
  ];
  if (ahead.isEmpty) return const [];
  return [
    for (final v in ahead)
      if (v.next == ahead.first.next) v,
  ];
}
