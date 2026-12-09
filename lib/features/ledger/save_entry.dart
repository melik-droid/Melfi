import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/wallet_settings.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../../domain/installments.dart';
import '../../domain/year_month.dart';
import '../budget/budget_model.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import '../../app/language.dart';
import '../../l10n/l10n.dart';

/// What to say when a purchase's first installment falls on a later month's
/// statement, else null. [statementDay] is the card's cut day.
String? firstInstallmentNote(
  AppLocalizations l10n,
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
  return l10n.entryFirstInstallmentNote(l10n.monthName(cut.month));
}

/// What to say when a card expense is dated before the day the card's debt
/// was set, so the debt already covers it and it is not added again. Else null.
String? beforeOpeningNote(
  AppLocalizations l10n,
  EntryDraft draft, {
  required DateTime? openingAt,
}) {
  if (draft.kind != EntryKind.expense ||
      draft.payment.kind != PaymentKind.card ||
      openingAt == null) {
    return null;
  }
  if (!dateOnly(draft.date).isBefore(dateOnly(openingAt))) return null;
  return l10n.entryBeforeOpeningNote(l10n.longDate(dateOnly(openingAt)));
}

/// When the debt of the card [draft] is paid with was set, else null.
DateTime? cardOpeningAt(WidgetRef ref, EntryDraft draft) {
  if (draft.payment.kind != PaymentKind.card) return null;
  final cards = ref.read(walletProvider).value?.cards ?? const [];
  return cards
      .where((c) => c.card.id == draft.payment.id)
      .firstOrNull
      ?.card
      .openingAt;
}

/// What an expense adds to a month's budget: the whole amount on its date,
/// or a card purchase's first installment on its first cut. Null for an
/// installment purchase without a cut day.
(int, YearMonth)? budgetCharge(EntryDraft draft, {required int? statementDay}) {
  if (draft.installments <= 1) {
    return (draft.amountKurus, YearMonth.of(draft.date));
  }
  if (statementDay == null) return null;
  return (
    splitInstallments(draft.amountKurus, draft.installments).first,
    YearMonth.of(
      installmentCuts(statementDay, draft.date, draft.installments).first,
    ),
  );
}

/// What an expense leaves of its category's limit, else null: for income, a
/// category without a limit, or a budget not loaded. [budget] is read before
/// the write, so [amountKurus], what the expense adds to it, is added to it.
String? budgetNote(
  AppLocalizations l10n,
  EntryDraft draft,
  int amountKurus,
  Budget? budget,
  AppPrefs prefs,
) {
  if (draft.kind != EntryKind.expense || budget == null) return null;
  final line = budget.lines
      .where((l) => l.category.id == draft.categoryId)
      .firstOrNull;
  if (line == null) return null;
  final cat = line.category.name;
  final note = draft.note?.trim() ?? '';
  final title = note.isEmpty ? cat : note;
  final left = line.limitKurus - line.spentKurus - amountKurus;
  return left < 0
      ? l10n.budgetOver(title, cat, prefs.money(-left))
      : l10n.budgetLeft(title, cat, prefs.money(left));
}

/// [month]'s budget, waiting briefly when no screen has it loaded; null if
/// it fails or takes too long, so saving never waits on it for long.
Future<Budget?> _budgetOf(WidgetRef ref, YearMonth month) async {
  final done = Completer<Budget?>();
  final sub = ref.listenManual<AsyncValue<Budget>>(budgetProvider(month), (
    _,
    next,
  ) {
    if (done.isCompleted || next.isLoading) return;
    done.complete(next.value);
  }, fireImmediately: true);
  try {
    return await done.future.timeout(
      const Duration(milliseconds: 300),
      onTimeout: () => null,
    );
  } finally {
    sub.close();
  }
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
  final l10n = ref.read(l10nProvider);
  // Read before the write: the widget may be gone once it is done.
  final openingAt = cardOpeningAt(ref, draft);
  final charge = budgetCharge(draft, statementDay: statementDay);
  final budget = charge == null ? null : await _budgetOf(ref, charge.$2);
  final added = await repo.add(draft);
  final amount = prefs.money(draft.amountKurus);
  undoToast(
    toast,
    beforeOpeningNote(l10n, draft, openingAt: openingAt) ??
        firstInstallmentNote(
          l10n,
          draft,
          statementDay: statementDay,
          today: today,
        ) ??
        (charge == null
            ? null
            : budgetNote(l10n, draft, charge.$1, budget, prefs)) ??
        (draft.kind == EntryKind.expense
            ? l10n.entrySavedExpense(amount)
            : l10n.entrySavedIncome(amount)),
    () => repo.remove(added),
  );
}
