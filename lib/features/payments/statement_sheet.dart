import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/repos/statements_repo.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../../domain/card_due.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'amount_parts.dart';
import '../../l10n/l10n.dart';

/// The amount written on a card's last statement.
SheetPage statementPage(String cardId) => SheetPage(
  titleOf: (l10n) => l10n.statementTitle,
  padded: false,
  placement: SheetPlacement.panel,
  builder: (_) => _Statement(cardId),
);

void openStatement(BuildContext context, String cardId) =>
    showMelfiSheet<void>(context, statementPage(cardId));

class _Statement extends ConsumerStatefulWidget {
  const _Statement(this.cardId);

  final String cardId;

  @override
  ConsumerState<_Statement> createState() => _StatementState();
}

class _StatementState extends ConsumerState<_Statement> {
  /// The period as the sheet opened: a new cut or the saved amount arriving
  /// does not change what is being typed.
  CardDue? _due;
  TypedAmount? _amount;
  bool _saving = false;

  /// When the sheet opened. The statement may not have existed then, so there
  /// is no row to compare with.
  late final Future<EditMark> _opened;

  @override
  void initState() {
    super.initState();
    _opened = ref.read(userEditsProvider).mark()..ignore();
  }

  Future<void> _save(String name, DateTime cut, int amount) async {
    if (_saving) return;
    setState(() => _saving = true);
    final repo = ref.read(statementsRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final sheet = SheetController.of(context);
    final cardId = widget.cardId;
    try {
      final previous = await edits.since(
        _opened,
        () => repo.save(cardId, cut, amount),
      );
      undoToast(
        toast,
        l10n.statementSaved(name),
        () => repo.undoSave(cardId, cut, previous),
      );
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final v = ref
        .watch(walletProvider)
        .value
        ?.cards
        .where((c) => c.card.id == widget.cardId)
        .firstOrNull;
    if (v == null) return const SizedBox.shrink();
    final card = v.card;
    final due = _due ??= v.due;
    final typed = _amount ??= TypedAmount(due.statementKurus);
    final amount = typed.kurus;
    final name = card.last4 == null
        ? card.name
        : '${card.name} ••${card.last4}';

    return SubmitOnEnter(
      onSubmit: _saving || typed.isEmpty
          ? null
          : () => _save(card.name, due.cut, amount),
      child: AmountSheet(
        line: context.l10n.statementLine(
          name,
          context.l10n.shortDate(due.cut, today: today),
        ),
        display: typed.display(hidden: prefs.hideAmounts),
        empty: typed.isEmpty,
        onKey: (key) =>
            setState(() => typed.press(key, hidden: prefs.hideAmounts)),
        chips: [
          if (v.debtKurus > 0)
            PickChip(
              label: context.l10n.statementAllDebt,
              selected: !typed.isEmpty && amount == v.debtKurus,
              onTap: () => setState(() => typed.set(v.debtKurus)),
            ),
        ],
        rows: [
          (
            context.l10n.tileDue,
            context.l10n.dueDistanceAndDate(
              context.l10n.shortDate(due.due, today: today),
              context.l10n.dayDistance(due.due, today),
            ),
          ),
          (context.l10n.statementPaidAfter, prefs.money(due.paidKurus)),
          (
            context.l10n.statementToPay,
            prefs.money(math.max(0, amount - due.paidKurus)),
          ),
        ],
        button: MButton(
          label: context.l10n.statementSave,
          onPressed: _saving || typed.isEmpty
              ? null
              : () => _save(card.name, due.cut, amount),
        ),
      ),
    );
  }
}
