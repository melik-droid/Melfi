import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';
import '../../app/language.dart';

/// What pausing or resuming [rule] says.
String pauseMessage(AppLocalizations l10n, RecurringRule rule) =>
    rule.pausedAt != null
    ? l10n.ruleResumed(rule.name)
    : l10n.rulePaused(rule.name);

/// Pauses [rule], or resumes it. Returns how to undo that.
Future<Future<void> Function()> flipPause(
  RecurringRepo repo,
  RecurringRule rule,
) async {
  var added = const <String>[];
  if (rule.pausedAt != null) {
    added = await repo.resume(rule.id);
  } else {
    await repo.pause(rule.id);
  }
  return () => repo.restore(rule, remove: added);
}

/// Pauses or resumes [rule] from a list, with its message and undo.
Future<void> toggleRule(WidgetRef ref, RecurringRule rule) async {
  final repo = ref.read(recurringRepoProvider);
  final toast = ref.read(toastProvider.notifier);
  final l10n = ref.read(l10nProvider);
  try {
    final undo = await flipPause(repo, rule);
    undoToast(toast, pauseMessage(l10n, rule), undo);
  } catch (_) {
    failedToast(toast);
  }
}
