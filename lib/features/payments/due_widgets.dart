import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../design/design.dart';
import '../../domain/card_due.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'payment_sheet.dart';
import 'statement_sheet.dart';
import '../../l10n/l10n.dart';

/// The text colour of a due date: red once late, amber while it warns.
Color dueColor(MelfiColors c, CardDue due) => due.status == DueStatus.late
    ? c.danger
    : due.warns
    ? c.warn
    : c.text;

/// The soft background that goes with [dueColor], else [otherwise].
Color dueFill(MelfiColors c, CardDue due, Color otherwise) =>
    due.status == DueStatus.late
    ? c.dangerSoft
    : due.warns
    ? c.warnSoft
    : otherwise;

/// The line under a card's dates.
String dueNote(AppLocalizations l10n, CardDue due) => switch (due.status) {
  DueStatus.paid =>
    due.statementKurus != null
        ? l10n.dueNoteStatementPaid
        : l10n.dueNotePaymentEntered,
  DueStatus.late => l10n.dueNoteLate,
  DueStatus.none => l10n.dueNoteNoDebt,
  _ => due.warns ? l10n.dueNoteSoon : '',
};

/// The headline of a card's reminder, as the strip and Özet's label say it.
String dueTitle(AppLocalizations l10n, CardView v, DateTime today) {
  final due = v.due;
  final name = v.card.name;
  return switch (due.status) {
    DueStatus.ask => l10n.dueTitleAsk(name),
    DueStatus.late => l10n.dueTitleLate(name),
    _ => l10n.dueTitleSoon(name, l10n.dayDistance(due.due, today)),
  };
}

/// The line under [dueTitle]: the dates, and what is left to pay.
String dueSub(
  AppLocalizations l10n,
  CardView v,
  AppPrefs prefs,
  DateTime today,
) {
  final due = v.due;
  final payBy = l10n.shortDate(due.due, today: today);
  final remaining = due.remainingKurus;
  if (due.status == DueStatus.ask) {
    return l10n.dueSubAsk(l10n.shortDate(due.cut, today: today), payBy);
  }
  return remaining != null
      ? l10n.dueSubRemaining(payBy, prefs.money(remaining))
      : l10n.dueSubDebt(payBy, prefs.money(v.debtKurus));
}

/// The amber label a warning card carries on its face.
class DueChip extends StatelessWidget {
  const DueChip(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFFFD166),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      maxLines: 1,
      style: Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF3A2800),
      ),
    ),
  );
}

/// A short button inside a warning or the due box.
class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(10));
    return Pressable(
      borderRadius: radius,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: filled ? c.accent : c.card,
              borderRadius: radius,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: walletText(
                  context,
                  13,
                  weight: FontWeight.w600,
                  color: filled ? c.onAccent : c.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Özet's reminder about one card's statement or payment.
class DueStrip extends ConsumerWidget {
  const DueStrip({super.key, required this.view, required this.onOpen});

  final CardView view;

  /// Shows the card in Cüzdan.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    final due = view.due;
    final card = view.card;
    final ask = due.status == DueStatus.ask;
    final late = due.status == DueStatus.late;
    final title = dueTitle(context.l10n, view, today);
    final sub = dueSub(context.l10n, view, prefs, today);

    return Container(
      key: Key('dueStrip-${card.id}'),
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      decoration: BoxDecoration(
        color: dueFill(c, due, c.accentSoft),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Icon(
              Lu.clock,
              size: 20,
              color: late
                  ? c.danger
                  : due.warns
                  ? c.warn
                  : c.accent,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MergeSemantics(
                child: Pressable(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onOpen,
                  haptic: Haptic.select,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          title,
                          style: walletText(
                            context,
                            13,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          sub,
                          style: walletText(context, 12, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.34),
              child: _SmallButton(
                label: ask
                    ? context.l10n.dueEnterAmount
                    : context.l10n.tileEnterPayment,
                onTap: () => ask
                    ? openStatement(context, card.id)
                    : openCardPayment(context, card.id),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The statement inside a selected card's due box: how far it is paid, or the
/// question for its amount. Nothing when there is nothing to ask.
class StatementBlock extends ConsumerWidget {
  const StatementBlock({super.key, required this.view});

  final CardView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    final due = view.due;
    final amount = due.statementKurus;
    final cut = context.l10n.shortDate(due.cut, today: today);

    if (amount == null) {
      if (due.status == DueStatus.none || due.status == DueStatus.untracked) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, thickness: 1, color: c.line),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.dueStatementMissing(cut),
                      style: walletText(context, 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                    child: _SmallButton(
                      label: context.l10n.dueEnterAmount,
                      filled: true,
                      onTap: () => openStatement(context, view.card.id),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final paid = math.min(due.paidKurus, amount);
    final muted = walletText(context, 12, color: c.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 1, thickness: 1, color: c.line),
        MergeSemantics(
          child: Pressable(
            borderRadius: BorderRadius.circular(8),
            onTap: () => openStatement(context, view.card.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Ends(
                    start: Text(
                      context.l10n.dueStatementLine(cut, prefs.money(amount)),
                      style: muted,
                    ),
                    end: Text(
                      context.l10n.dueLeft(prefs.money(due.remainingKurus!)),
                      maxLines: 1,
                      style: walletText(context, 15, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ShareBar(
                    share: amount == 0 ? 1 : paid / amount,
                    color: c.income,
                    height: 6,
                  ),
                  const SizedBox(height: 6),
                  _Ends(
                    start: Text(
                      context.l10n.duePaid(prefs.money(paid)),
                      style: muted,
                    ),
                    end: Text(
                      context.l10n.dueFixAmount,
                      maxLines: 1,
                      style: walletText(
                        context,
                        12,
                        weight: FontWeight.w600,
                        color: c.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Text at the left, a figure at the right edge that shrinks to fit.
class _Ends extends StatelessWidget {
  const _Ends({required this.start, required this.end});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: start),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box.maxWidth * 0.55),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: end,
          ),
        ),
      ],
    ),
  );
}
