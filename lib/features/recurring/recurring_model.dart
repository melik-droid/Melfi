import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';
import '../../domain/recurrence.dart';
import '../wallet/wallet_model.dart';

final rulesProvider = StreamProvider<List<RecurringRule>>(
  (ref) => ref.watch(recurringRepoProvider).watchRules(),
);

/// Records written by each rule.
final writtenProvider = StreamProvider<Map<String, int>>(
  (ref) => ref.watch(recurringRepoProvider).watchWritten(),
);

final pendingProvider = StreamProvider<List<Movement>>(
  (ref) => ref.watch(recurringRepoProvider).watchPending(),
);

/// Writes what is due, at launch and whenever the day changes.
final generationProvider = FutureProvider<int>(
  (ref) => ref.watch(recurringRepoProvider).generate(ref.watch(todayProvider)),
);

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
  String? get tag {
    if (next == null) return 'Bitti';
    if (paused) return 'Duraklatıldı';
    if (!payable) return 'Ödeme yolu arşivde';
    if (rule.isVariable) return 'Tutar değişken';
    return rule.autoPost ? null : 'Onay ister';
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
