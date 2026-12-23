import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/db/providers.dart';
import '../../data/platform/notification_gateway.dart';
import '../../domain/budget.dart';
import '../../domain/year_month.dart';
import '../budget/budget_model.dart';
import '../ledger/ledger_model.dart';
import '../recurring/recurring_model.dart';
import '../wallet/wallet_model.dart';
import 'notice_plan.dart';
import '../../l10n/l10n.dart';
import '../../app/language.dart';

/// Budget notices already shown, one key per line.
const _sentKey = 'budget_notices_sent';
const _askedKey = 'notifications_asked';

void _report(Object error, StackTrace stack) => FlutterError.reportError(
  FlutterErrorDetails(exception: error, stack: stack, library: 'melfi notices'),
);

/// Runs one change at a time; of those that arrive meanwhile only the newest
/// is run, so the phone ends up with the latest state.
class _Queue {
  Future<void> Function()? _next;
  bool _busy = false;

  Future<void> submit(Future<void> Function() job) async {
    _next = job;
    if (_busy) return;
    _busy = true;
    while (_next != null) {
      final run = _next!;
      _next = null;
      try {
        await run();
      } catch (error, stack) {
        // A phone that refuses must not break the app.
        _report(error, stack);
      }
    }
    _busy = false;
  }
}

final _queueProvider = Provider<_Queue>((ref) => _Queue());

/// Keeps the phone's notifications in step with the data. The app listens to
/// it for as long as it runs.
final noticeSyncProvider = Provider<void>((ref) {
  final gateway = ref.watch(notificationGatewayProvider);
  if (!gateway.supported) return;
  final prefs = ref.watch(prefsProvider);
  final l10n = ref.watch(l10nProvider);
  final today = ref.watch(todayProvider);
  final wallet = ref.watch(walletProvider).value;
  final moves = ref.watch(allMovesProvider).value;
  final written = ref.watch(writtenProvider).value;
  final rules = ref.watch(rulesProvider).value;
  final names = ref.watch(namesProvider).value;
  final views = ref.watch(ruleViewsProvider);
  final month = YearMonth.of(today);
  final budget = prefs.notices.budget
      ? ref.watch(budgetProvider(month)).value
      : null;
  // A plan made from half of the data would cancel good notifications.
  if (wallet == null ||
      moves == null ||
      written == null ||
      rules == null ||
      names == null ||
      (prefs.notices.budget && budget == null)) {
    return;
  }
  final now = ref.read(clockProvider)();
  List<Notice> plan(DateTime from) => planNotices(
    l10n: l10n,
    now: from,
    prefs: prefs,
    wallet: wallet,
    rules: views,
    written: written,
    moves: moves,
  );
  final planned = plan(now);
  // Scheduling is inexact, so a notice of today may still be on its way. It is
  // kept while what it says holds.
  final overdue = [
    for (final notice in plan(DateTime(today.year, today.month, today.day)))
      if (!notice.at!.isAfter(now)) notice,
  ];
  final db = ref.read(databaseProvider);
  ref.read(_queueProvider).submit(() async {
    await gateway.replace(planned, overdue: overdue);
    if (budget != null) {
      await _tell(db, gateway, budget, month, prefs, l10n);
    }
  });
});

/// Shows the budget notices not shown yet, once they can be seen.
Future<void> _tell(
  AppDatabase db,
  NotificationGateway gateway,
  Budget budget,
  YearMonth month,
  AppPrefs prefs,
  AppLocalizations l10n,
) async {
  final stored = (await db.readSettings())[_sentKey]?.split('\n') ?? const [];
  final sent = stored.toSet();
  final due = budgetNotices(l10n, budget, month, sent, prefs);
  if (due.isEmpty || !await gateway.allowed()) return;
  for (final notice in due) {
    await gateway.show(notice);
    sent.add(notice.key);
  }
  // Other months are over; their keys go.
  final prefix = budgetKeyPrefix(month);
  await db.setSetting(
    _sentKey,
    sent.where((key) => key.startsWith(prefix)).join('\n'),
  );
}

/// Notes that the user was asked for the notification permission, so that
/// [askForNoticesProvider] does not ask again.
final noticesAskedProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => ref.read(databaseProvider).setSetting(_askedKey, '1'),
);

/// Asks for the notification permission once, at the first start that has
/// something to notify about.
final askForNoticesProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    final gateway = ref.read(notificationGatewayProvider);
    if (!gateway.supported || !ref.read(prefsProvider).notices.any) return;
    final db = ref.read(databaseProvider);
    try {
      if ((await db.readSettings()).containsKey(_askedKey)) return;
      await ref.read(noticesAskedProvider)();
      await gateway.requestPermission();
    } catch (error, stack) {
      _report(error, stack);
    }
  },
);
