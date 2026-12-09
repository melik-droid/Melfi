import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../payments/payment_sheet.dart';
import '../wallet/wallet_ui.dart';
import 'debt_form.dart';
import 'debts_model.dart';
import 'loan_form.dart';
import '../../l10n/l10n.dart';

/// Opens the new loan or debt form.
void openNewDebt(BuildContext context) =>
    showMelfiSheet<void>(context, newDebtPage());

/// The Borçlar part of Cüzdan: what is left on loans and personal debts.
class DebtsSection extends ConsumerWidget {
  const DebtsSection({super.key, this.pane});

  /// The web pane this draws, or the whole part when stacked.
  final WalletPane? pane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(debtsProvider);
    final debts = value.value;
    Widget tray(Widget child) => Tile(
      key: const Key('debtsTray'),
      kind: TileKind.tray,
      order: 0,
      padding: const EdgeInsets.all(12),
      child: child,
    );
    // The side column has the figure only when there is one.
    final side = pane == WalletPane.side;
    if (debts == null) {
      if (side) return const SizedBox.shrink();
      return value.hasError
          ? tray(EmptyState(message: context.l10n.debtsLoadFailed))
          : const SizedBox.shrink();
    }
    if (debts.isEmpty) {
      if (side) return const SizedBox.shrink();
      return tray(
        EmptyState(
          message: context.l10n.debtsEmpty,
          actionLabel: context.l10n.debtsAdd,
          onAction: () => openNewDebt(context),
        ),
      );
    }
    final prefs = ref.watch(prefsProvider);
    final figure = Figure(
      label: context.l10n.debtsLeft,
      value: prefs.money(debts.totalLeft),
    );
    if (side) {
      return Tile(key: const Key('debtsTotal'), order: 1, child: figure);
    }
    final entries = [
      for (final loan in debts.loans) _LoanCard(loan, prefs),
      for (final debt in debts.debts) _DebtCard(debt, prefs),
    ];

    return tray(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pane == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: figure,
            ),
          for (final (i, e) in entries.indexed) ...[
            if (pane == null || i > 0) const SizedBox(height: 10),
            e,
          ],
        ],
      ),
    );
  }
}

/// A bordered entry: name and subtitle, what is left, a progress mark and a
/// note, with an optional action. Tapping it opens its form.
class _Entry extends StatelessWidget {
  const _Entry({
    required this.name,
    required this.sub,
    required this.left,
    required this.progress,
    required this.note,
    required this.closed,
    required this.onOpen,
    this.tag,
    this.action,
  });

  final String name;
  final String sub;
  final String left;
  final Widget progress;
  final String note;
  final bool closed;
  final VoidCallback onOpen;
  final String? tag;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final muted = walletText(context, 12, color: c.muted);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, box) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: walletText(context, 15, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: muted),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    left,
                    maxLines: 1,
                    style: walletText(context, 18, weight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ExcludeSemantics(child: progress),
      ],
    );

    return Opacity(
      opacity: closed ? 0.55 : 1,
      child: InnerCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Pressable(
                insetRing: true,
                borderRadius: BorderRadius.circular(Radii.card),
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                  child: body,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: LayoutBuilder(
                  builder: (context, box) => Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(note, style: muted),
                            if (tag != null)
                              Text(
                                tag!,
                                style: walletText(context, 12, color: c.warn),
                              ),
                          ],
                        ),
                      ),
                      if (action != null) ...[
                        const SizedBox(width: 10),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: box.maxWidth * 0.5,
                          ),
                          child: MButton(
                            label: context.l10n.debtsEnterPayment,
                            kind: MButtonKind.outline,
                            expand: false,
                            onPressed: action,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard(this.view, this.prefs);

  final LoanView view;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loan = view.loan;
    final state = view.state;
    final total = loan.totalCount;
    return _Entry(
      name: loan.name,
      sub: [
        ?loan.bankName,
        context.l10n.debtsPerMonth(prefs.money(loan.installmentKurus)),
      ].join(' · '),
      left: prefs.money(state.leftKurus),
      // One mark per installment while they stay wide enough to see.
      progress: total <= 36
          ? Row(
              key: Key('loanSegments-${loan.id}'),
              children: [
                for (var i = 0; i < total; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: i < state.paid ? c.accent : c.surface,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ],
            )
          : ShareBar(share: state.paid / total, color: c.accent),
      note: state.closed
          ? context.l10n.debtsClosed
          : context.l10n.debtsInstallmentsPaid(state.paid, total),
      tag: !state.closed && !view.payable ? context.l10n.debtsArchived : null,
      closed: state.closed,
      onOpen: () => showMelfiSheet<void>(context, loanFormPage(view)),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard(this.view, this.prefs);

  final DebtView view;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    final debt = view.debt;
    final paid = debt.totalKurus - view.leftKurus;
    return _Entry(
      name: debt.personName,
      sub: context.l10n.debtsPersonalTotal(prefs.money(debt.totalKurus)),
      left: prefs.money(view.leftKurus),
      progress: ShareBar(
        share: paid / debt.totalKurus,
        color: context.colors.accent,
      ),
      note: view.closed
          ? context.l10n.debtsPaidOff
          : context.l10n.debtsAmountPaid(prefs.money(paid)),
      closed: view.closed,
      onOpen: () => showMelfiSheet<void>(context, debtFormPage(view)),
      action: view.closed ? null : () => openDebtPayment(context, debt.id),
    );
  }
}
