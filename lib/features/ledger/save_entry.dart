import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../../domain/installments.dart';
import '../../domain/year_month.dart';
import '../wallet/wallet_ui.dart';

/// What to say when a purchase's first installment falls on a later month's
/// statement, else null. [statementDay] is the card's cut day.
String? firstInstallmentNote(
  EntryDraft draft, {
  required int? statementDay,
  required DateTime today,
}) {
  if (draft.installments <= 1 || statementDay == null) return null;
  final cut = installmentCuts(
    statementDay,
    draft.date,
    draft.installments,
  ).first;
  if (YearMonth.of(cut) <= YearMonth.of(draft.date) || cut.isBefore(today)) {
    return null;
  }
  return 'İlk taksit ${monthName(cut.month)} ekstresine yansıyacak';
}

/// Writes a new income or expense and offers undo. Throws if the write fails.
Future<void> saveEntry(
  WidgetRef ref,
  EntryDraft draft, {
  int? statementDay,
}) async {
  final repo = ref.read(movesRepoProvider);
  final toast = ref.read(toastProvider.notifier);
  final prefs = ref.read(prefsProvider);
  final today = ref.read(todayProvider);
  final added = await repo.add(draft);
  final prefix = draft.kind == EntryKind.expense ? 'Gider' : 'Gelir';
  undoToast(
    toast,
    firstInstallmentNote(draft, statementDay: statementDay, today: today) ??
        '$prefix kaydedildi · ${prefs.money(draft.amountKurus)}',
    () => repo.remove(added),
  );
}
