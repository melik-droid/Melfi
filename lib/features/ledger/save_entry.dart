import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../../domain/installments.dart';
import '../../domain/year_month.dart';
import '../budget/budget_model.dart';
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

/// What an expense leaves of its category's limit, else null: for income, a
/// category without a limit, or a budget not loaded. [budget] is read before
/// the write, so the new amount is added to it.
String? budgetNote(EntryDraft draft, Budget? budget, AppPrefs prefs) {
  if (draft.kind != EntryKind.expense || budget == null) return null;
  final line = budget.lines
      .where((l) => l.category.id == draft.categoryId)
      .firstOrNull;
  if (line == null) return null;
  final cat = line.category.name;
  final note = draft.note?.trim() ?? '';
  final title = note.isEmpty ? cat : note;
  final left = line.limitKurus - line.spentKurus - draft.amountKurus;
  return left < 0
      ? '$title eklendi · $cat bütçesi ${prefs.money(-left)} aştı'
      : '$title eklendi · $cat bütçesinde ${prefs.money(left)} kaldı';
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
  final budget = ref.read(budgetProvider(YearMonth.of(draft.date))).value;
  final added = await repo.add(draft);
  final prefix = draft.kind == EntryKind.expense ? 'Gider' : 'Gelir';
  undoToast(
    toast,
    firstInstallmentNote(draft, statementDay: statementDay, today: today) ??
        budgetNote(draft, budget, prefs) ??
        '$prefix kaydedildi · ${prefs.money(draft.amountKurus)}',
    () => repo.remove(added),
  );
}
