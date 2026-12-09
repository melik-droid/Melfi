import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/db/database.dart';
import '../../design/design.dart';
import '../debts/debts_model.dart';
import '../payments/payment_sheet.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'entry_sheet.dart';
import 'delete_move.dart';
import 'ledger_model.dart';
import 'move_mark.dart';
import 'transfer_sheet.dart';
import '../../l10n/l10n.dart';

/// What kind of income or expense [m] is.
String _repeatKind(AppLocalizations l10n, Movement m) => m.loanId != null
    ? l10n.repeatLoan
    : m.ruleId != null
    ? l10n.repeatRecurring
    : l10n.repeatOnce;

/// A movement's details: amount, metadata, installment progress, edit and
/// delete.
///
/// [confirmDelete] opens an installment with the delete already asked for, so
/// one more press removes the whole purchase.
SheetPage moveDetailPage(String movementId, {bool confirmDelete = false}) =>
    SheetPage(
      titleOf: (l10n) => l10n.detailTitle,
      placement: SheetPlacement.panel,
      builder: (_) => _MoveDetail(movementId, confirmDelete),
    );

/// Opens [moveDetailPage] inside a bottom sheet.
void openMove(BuildContext context, String movementId) =>
    showMelfiSheet<void>(context, moveDetailPage(movementId));

class _MoveDetail extends ConsumerStatefulWidget {
  const _MoveDetail(this.movementId, this.confirmDelete);

  final String movementId;
  final bool confirmDelete;

  @override
  ConsumerState<_MoveDetail> createState() => _MoveDetailState();
}

class _MoveDetailState extends ConsumerState<_MoveDetail> {
  late bool _confirmDelete = widget.confirmDelete;
  bool _deleting = false;

  void _edit(BuildContext context, MoveView view) {
    final sheet = SheetController.of(context);
    final m = view.move;
    sheet.push(switch (m.kind) {
      'transfer' => transferPage(editing: m),
      'card_payment' => cardPaymentPage(m.cardId!, editing: m),
      'debt_payment' => debtPaymentPage(m.personalDebtId!, editing: m),
      _ => entryPage(editing: EntryEdit.fromView(view)),
    });
  }

  Future<void> _remove(BuildContext context, MoveView view) async {
    if (_deleting) return;
    final m = view.move;
    final purchaseId = m.purchaseId;
    if (purchaseId != null && !_confirmDelete) {
      setState(() => _confirmDelete = true);
      return;
    }

    setState(() => _deleting = true);
    // Reads what it needs before the sheet goes.
    final done = deleteMovement(ref, view);
    SheetController.of(context).close();
    await done;
  }

  @override
  Widget build(BuildContext context) {
    final move = ref.watch(moveProvider(widget.movementId)).value;
    final lookup = ref.watch(lookupProvider).value;
    if (move == null || lookup == null) return const SizedBox.shrink();

    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final view = moveView(context.l10n, move, lookup);
    final purchase = view.purchase;
    final isInstallment = move.purchaseId != null;

    String name(String? id) => (id != null ? lookup.names[id] : null) ?? '—';

    final amountColor = switch (view.tone) {
      MoveTone.income => c.income,
      MoveTone.expense => c.text,
      MoveTone.neutral => c.muted,
    };

    final rows = <(String, String)>[
      if (isInstallment) ...[
        (context.l10n.labelCategory, view.category?.name ?? '—'),
        (context.l10n.detailStatement, context.l10n.longDate(move.date)),
        (
          context.l10n.detailPurchase,
          purchase != null ? context.l10n.longDate(purchase.purchaseDate) : '—',
        ),
        (context.l10n.labelPayment, name(move.cardId)),
        (context.l10n.labelType, context.l10n.detailInstallments),
      ] else if (move.kind == 'expense') ...[
        (context.l10n.labelCategory, view.category?.name ?? '—'),
        (context.l10n.labelDate, context.l10n.longDate(move.date)),
        (context.l10n.labelPayment, name(move.cardId ?? move.accountId)),
        (context.l10n.labelType, _repeatKind(context.l10n, move)),
      ] else if (move.kind == 'income') ...[
        (context.l10n.labelCategory, view.category?.name ?? '—'),
        (context.l10n.labelDate, context.l10n.longDate(move.date)),
        (context.l10n.labelAccount, name(move.accountId)),
        (context.l10n.labelType, _repeatKind(context.l10n, move)),
      ] else if (move.kind == 'transfer') ...[
        (
          context.l10n.detailFromTo,
          '${name(move.accountId)} → ${name(move.toAccountId)}',
        ),
        (context.l10n.labelDate, context.l10n.longDate(move.date)),
        (context.l10n.labelType, context.l10n.kindTransfer),
      ] else ...[
        (context.l10n.detailFromTo, view.meta),
        (context.l10n.labelDate, context.l10n.longDate(move.date)),
        (context.l10n.labelType, view.title),
      ],
    ];

    final editable =
        move.kind != 'expense' || !isInstallment || purchase != null;
    // The edit forms only offer live accounts and cards, so saving a record on
    // an archived one would silently move it elsewhere.
    final wallet = ref.watch(walletProvider).value;
    final live = {
      ...?wallet?.accounts.map((a) => a.account.id),
      ...?wallet?.cards.map((c) => c.card.id),
    };
    final used = [
      if (isInstallment) purchase?.cardId else move.cardId,
      move.accountId,
      move.toAccountId,
    ].nonNulls;
    final archived = wallet != null && !used.every(live.contains);
    // A debt payment needs its debt, which may have been removed.
    final paysDebt = move.kind == 'debt_payment';
    final debts = paysDebt ? ref.watch(debtsProvider).value : null;
    final debtGone =
        debts != null &&
        !debts.debts.any((d) => d.debt.id == move.personalDebtId);
    final canEdit =
        editable &&
        wallet != null &&
        !archived &&
        (!paysDebt || (debts != null && !debtGone));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MoveMark(category: view.category, kind: view.move.kind, size: 56),
              const SizedBox(height: 10),
              Text(
                view.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: walletText(context, 15, color: c.muted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  view.amountText(prefs),
                  maxLines: 1,
                  style: walletText(
                    context,
                    40,
                    weight: FontWeight.w600,
                    color: amountColor,
                  ).copyWith(letterSpacing: -1.4),
                ),
              ),
            ],
          ),
        ),
        MCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, (label, value)) in rows.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
                _DetailRow(label: label, value: value),
              ],
            ],
          ),
        ),
        if (isInstallment && purchase != null) ...[
          const SizedBox(height: 10),
          _InstallmentPanel(
            no: move.installmentNo ?? 1,
            count: purchase.installmentCount,
            totalText: context.l10n.detailTotal(
              prefs.money(purchase.totalKurus),
            ),
          ),
        ],
        if (_confirmDelete && isInstallment && purchase != null) ...[
          const SizedBox(height: 14),
          FormNote(context.l10n.detailDeleteAll(purchase.installmentCount)),
        ],
        if (editable && (archived || debtGone)) ...[
          const SizedBox(height: 14),
          FormNote(
            debtGone
                ? context.l10n.detailDebtGone
                : context.l10n.detailArchived,
          ),
        ],
        SizedBox(height: _confirmDelete ? 12 : 16),
        Row(
          children: [
            if (canEdit) ...[
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: MButton(
                    label: context.l10n.actionEdit,
                    kind: MButtonKind.outline,
                    onPressed: _deleting ? null : () => _edit(context, view),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: MButton(
                  label: _confirmDelete
                      ? context.l10n.detailDeleteAllButton
                      : context.l10n.actionDelete,
                  kind: MButtonKind.danger,
                  onPressed: _deleting ? null : () => _remove(context, view),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.48),
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: walletText(context, 14, color: c.muted),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: walletText(context, 14, weight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstallmentPanel extends StatelessWidget {
  const _InstallmentPanel({
    required this.no,
    required this.count,
    required this.totalText,
  });

  final int no;
  final int count;
  final String totalText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final remaining = count - no;
    final note = remaining <= 0
        ? context.l10n.detailLastInstallment
        : context.l10n.detailInstallmentsLeft(remaining);

    return MCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                  child: Text(
                    context.l10n.detailInstallmentNo(no, count),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 14, weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        totalText,
                        maxLines: 1,
                        style: walletText(context, 14, weight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Row(
              key: const Key('detailSegments'),
              children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: i < no ? c.accent : c.line,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(note, style: walletText(context, 12, color: c.muted)),
        ],
      ),
    );
  }
}
