import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/keypad.dart';
import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';
import '../../design/design.dart';
import '../ledger/entry_parts.dart';
import '../ledger/move_detail.dart';
import '../wallet/wallet_ui.dart';
import 'recurring_model.dart';
import '../../l10n/l10n.dart';

/// A record waiting to be confirmed with its real amount, or skipped.
SheetPage pendingPage(String movementId) => SheetPage(
  titleOf: (l10n) => l10n.pendingTitle,
  padded: false,
  placement: SheetPlacement.panel,
  builder: (_) => _Pending(movementId),
);

void openPending(BuildContext context, String movementId) =>
    showMelfiSheet<void>(context, pendingPage(movementId));

/// Opens the right sheet for [m]: confirmation while it waits, else details.
void openRecord(BuildContext context, Movement m) => m.status == 'pending'
    ? openPending(context, m.id)
    : openMove(context, m.id);

class _Pending extends ConsumerStatefulWidget {
  const _Pending(this.movementId);

  final String movementId;

  @override
  ConsumerState<_Pending> createState() => _PendingState();
}

class _PendingState extends ConsumerState<_Pending> {
  final _focus = FocusNode(debugLabel: 'pendingSheet');

  /// Null until a key is pressed: the record's own amount stands.
  String? _typed;
  bool _answered = false;

  /// Kept while the sheet leaves, after the record stopped waiting.
  Movement? _last;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  /// The first digit starts a new amount; backspace edits the estimate.
  void _onKey(Movement m, String key) {
    final editsEstimate = key == 'del' && !ref.read(prefsProvider).hideAmounts;
    final start = _typed ?? (editsEstimate ? typedFrom(m.amountKurus) : '');
    setState(() => _typed = pressKey(start, key));
  }

  Future<void> _answer(
    Movement m,
    String message,
    Future<void> Function(RecurringRepo repo) change, {
    Haptic haptic = Haptic.success,
  }) async {
    if (_answered) return;
    setState(() => _answered = true);
    final repo = ref.read(recurringRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final sheet = SheetController.of(context);
    try {
      await change(repo);
      undoToast(
        toast,
        message,
        () => repo.reopen(m.id, m.amountKurus),
        haptic: haptic,
      );
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _answered = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = ref
        .watch(pendingProvider)
        .value
        ?.where((m) => m.id == widget.movementId)
        .firstOrNull;
    final m = _last = waiting ?? (_answered ? _last : null);
    if (m == null) return const SizedBox.shrink();

    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final typed = _typed;
    final amount = typed == null ? m.amountKurus : typedKurus(typed);
    final hidden = typed == null && prefs.hideAmounts;
    final display = hidden ? '₺***' : typedText(typed ?? typedFrom(amount));
    final name = m.note ?? '—';

    return SubmitOnEnter(
      onSubmit: _answered || amount <= 0
          ? null
          : () => _answer(
              m,
              context.l10n.pendingPosted(name),
              (repo) => repo.approve(m.id, amount),
            ),
      focusNode: _focus,
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          final hardware = HardwareKeyboard.instance;
          if (hardware.isControlPressed ||
              hardware.isMetaPressed ||
              hardware.isAltPressed) {
            return KeyEventResult.ignored;
          }
          final key = mapHardwareKeypadKey(event);
          if (key == null) return KeyEventResult.ignored;
          _onKey(m, key);
          return KeyEventResult.handled;
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 16, weight: FontWeight.w600),
                  ),
                  Text(
                    context.l10n.longDate(m.date),
                    style: walletText(context, 13, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            AmountDisplay(text: display, empty: !hidden && amount <= 0),
            const SizedBox(height: 2),
            Keypad(onKey: (key) => _onKey(m, key), keyHeight: 46),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: MButton(
                      label: context.l10n.pendingSkip,
                      kind: MButtonKind.outline,
                      onPressed: _answered
                          ? null
                          : () => _answer(
                              m,
                              context.l10n.pendingSkipped(name),
                              (repo) => repo.skip(m.id),
                              haptic: Haptic.warning,
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: MButton(
                      label: amount <= 0
                          ? context.l10n.pendingEnterAmount
                          : context.l10n.pendingApproveAmount(
                              hidden ? '₺***' : prefs.money(amount),
                            ),
                      onPressed: _answered || amount <= 0
                          ? null
                          : () => _answer(
                              m,
                              context.l10n.pendingPosted(name),
                              (repo) => repo.approve(m.id, amount),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
