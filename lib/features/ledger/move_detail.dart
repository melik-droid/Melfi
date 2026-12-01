import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/dates.dart';
import '../../data/db/database.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../debts/debts_model.dart';
import '../payments/payment_sheet.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'entry_sheet.dart';
import 'ledger_model.dart';
import 'transfer_sheet.dart';

/// What kind of income or expense [m] is.
String _repeatKind(Movement m) => m.loanId != null
    ? 'Kredi taksiti'
    : m.ruleId != null
    ? 'Tekrarlayan'
    : 'Tek seferlik';

/// A movement's details: amount, metadata, installment progress, edit and
/// delete.
SheetPage moveDetailPage(String movementId) => SheetPage(
  title: 'Ayrıntı',
  placement: SheetPlacement.panel,
  builder: (_) => _MoveDetail(movementId),
);

/// Opens [moveDetailPage] inside a bottom sheet.
void openMove(BuildContext context, String movementId) =>
    showMelfiSheet<void>(context, moveDetailPage(movementId));

class _MoveDetail extends ConsumerStatefulWidget {
  const _MoveDetail(this.movementId);

  final String movementId;

  @override
  ConsumerState<_MoveDetail> createState() => _MoveDetailState();
}

class _MoveDetailState extends ConsumerState<_MoveDetail> {
  bool _confirmDelete = false;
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
    final repo = ref.read(movesRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final entryRef = purchaseId != null
        ? PurchaseRef(purchaseId)
        : MoveRef(m.id);
    final title = view.title;
    SheetController.of(context).close();
    try {
      await repo.remove(entryRef);
      undoToast(
        toast,
        '$title silindi',
        () => repo.restore(entryRef),
        haptic: Haptic.warning,
      );
    } catch (_) {
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final move = ref.watch(moveProvider(widget.movementId)).value;
    final lookup = ref.watch(lookupProvider).value;
    if (move == null || lookup == null) return const SizedBox.shrink();

    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final view = moveView(move, lookup);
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
        ('Kategori', view.category?.name ?? '—'),
        ('Ekstre', longDate(move.date)),
        ('Alışveriş', purchase != null ? longDate(purchase.purchaseDate) : '—'),
        ('Ödeme', name(move.cardId)),
        ('Tür', 'Taksitli'),
      ] else if (move.kind == 'expense') ...[
        ('Kategori', view.category?.name ?? '—'),
        ('Tarih', longDate(move.date)),
        ('Ödeme', name(move.cardId ?? move.accountId)),
        ('Tür', _repeatKind(move)),
      ] else if (move.kind == 'income') ...[
        ('Kategori', view.category?.name ?? '—'),
        ('Tarih', longDate(move.date)),
        ('Hesap', name(move.accountId)),
        ('Tür', _repeatKind(move)),
      ] else if (move.kind == 'transfer') ...[
        (
          'Nereden → nereye',
          '${name(move.accountId)} → ${name(move.toAccountId)}',
        ),
        ('Tarih', longDate(move.date)),
        ('Tür', 'Aktarım'),
      ] else ...[
        ('Nereden → nereye', view.meta),
        ('Tarih', longDate(move.date)),
        ('Tür', view.title),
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
              _DetailTile(view.title),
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
            totalText: 'Toplam ${prefs.money(purchase.totalKurus)}',
          ),
        ],
        if (_confirmDelete && isInstallment && purchase != null) ...[
          const SizedBox(height: 14),
          FormNote(
            'Bu alışverişin ${purchase.installmentCount} taksidinin hepsi silinir.',
          ),
        ],
        if (editable && (archived || debtGone)) ...[
          const SizedBox(height: 14),
          FormNote(
            debtGone
                ? 'Bu ödemenin borcu kaldırılmış, bu yüzden düzenlenemez.'
                : 'Bu kaydın hesabı ya da kartı arşivde, '
                      'bu yüzden düzenlenemez.',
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
                    label: 'Düzenle',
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
                  label: _confirmDelete ? 'Hepsini sil' : 'Sil',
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

class _DetailTile extends StatelessWidget {
  const _DetailTile(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final trimmed = title.trim();
    final first = trimmed.isEmpty ? '?' : trimmed.characters.first;
    final letter = switch (first) {
      'i' => 'İ',
      'ı' => 'I',
      _ => first.toUpperCase(),
    };
    return ExcludeSemantics(
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          letter,
          style: walletText(
            context,
            22,
            weight: FontWeight.w600,
            color: context.colors.ink2,
          ),
        ),
      ),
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
        ? 'Son taksit.'
        : 'Kalan $remaining taksit. Her ay kendiliğinden yazılır.';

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
                    'Taksit $no/$count',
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
