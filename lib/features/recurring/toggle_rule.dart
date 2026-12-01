import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';

/// What pausing or resuming [rule] says.
String pauseMessage(RecurringRule rule) =>
    '${rule.name} '
    '${rule.pausedAt != null ? 'devam ediyor' : 'duraklatıldı'}';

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
  try {
    final undo = await flipPause(repo, rule);
    undoToast(toast, pauseMessage(rule), undo);
  } catch (_) {
    failedToast(toast);
  }
}
