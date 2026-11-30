import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../core/format/keypad.dart';
import '../../data/db/database.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'entry_parts.dart';

/// Transfer money between two accounts inside a bottom sheet.
SheetPage transferPage({String? fromId, Movement? editing}) => SheetPage(
  title: editing == null ? 'Aktar' : 'Aktarımı düzenle',
  padded: false,
  builder: (_) => _TransferSheet(initialFromId: fromId, editing: editing),
);

/// Opens the transfer bottom sheet.
void openTransfer(BuildContext context, {String? fromId}) =>
    showMelfiSheet<void>(context, transferPage(fromId: fromId));

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet({required this.initialFromId, required this.editing});

  final String? initialFromId;
  final Movement? editing;

  @override
  ConsumerState<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<_TransferSheet> {
  final _sheetFocus = FocusNode(debugLabel: 'transferSheet');

  late String? _fromId;
  late String? _toId;
  late String _typed;
  late bool _hiddenAmount;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editing;
    final hideAmounts = ref.read(prefsProvider).hideAmounts;
    _fromId = edit?.accountId ?? widget.initialFromId;
    _toId = edit?.toAccountId;
    _hiddenAmount = edit != null && hideAmounts;
    _typed = edit == null || _hiddenAmount ? '' : typedFrom(edit.amountKurus);
  }

  @override
  void dispose() {
    _sheetFocus.dispose();
    super.dispose();
  }

  int get _amountKurus =>
      _hiddenAmount ? widget.editing!.amountKurus : typedKurus(_typed);

  void _onKey(String key) {
    setState(() {
      if (_hiddenAmount) {
        _hiddenAmount = false;
        _typed = pressKey('', key);
      } else {
        _typed = pressKey(_typed, key);
      }
    });
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed || hw.isMetaPressed || hw.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final mapped = _mapHardwareKey(event);
    if (mapped == null) return KeyEventResult.ignored;
    _onKey(mapped);
    return KeyEventResult.handled;
  }

  ({AccountView? from, AccountView? to}) _resolveAccounts(
    List<AccountView> accounts,
  ) {
    if (accounts.isEmpty) return (from: null, to: null);
    final from =
        accounts.where((a) => a.account.id == _fromId).firstOrNull ??
        accounts.where((a) => !a.isCash).firstOrNull ??
        accounts.first;
    final others = [
      for (final a in accounts)
        if (a.account.id != from.account.id) a,
    ];
    if (others.isEmpty) return (from: from, to: null);
    final to =
        others.where((a) => a.account.id == _toId).firstOrNull ??
        (!from.isCash
            ? others.where((a) => a.isCash).firstOrNull ?? others.first
            : others.first);
    return (from: from, to: to);
  }

  void _pickFrom(String id, AccountView currentFrom, AccountView? currentTo) {
    if (id == currentFrom.account.id) return;
    setState(() {
      _fromId = id;
      _toId = currentTo != null && id == currentTo.account.id
          ? currentFrom.account.id
          : currentTo?.account.id;
    });
  }

  void _pickTo(String id, AccountView currentFrom) {
    setState(() {
      _fromId = currentFrom.account.id;
      _toId = id;
    });
  }

  /// Balance of [a] with the edited transfer taken back first.
  int _baseBalance(AccountView a) {
    var balance = a.balanceKurus;
    final old = widget.editing;
    if (old != null) {
      if (a.account.id == old.accountId) balance += old.amountKurus;
      if (a.account.id == old.toAccountId) balance -= old.amountKurus;
    }
    return balance;
  }

  Future<void> _save({
    required AccountView from,
    required AccountView to,
  }) async {
    if (_saving) return;
    final amount = _amountKurus;
    if (amount <= 0) return;

    setState(() => _saving = true);

    final repo = ref.read(movesRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final prefs = ref.read(prefsProvider);
    final today = ref.read(todayProvider);
    final sheet = SheetController.of(context);
    final editing = widget.editing;
    final date = editing == null ? today : dateOnly(editing.date);
    final draft = TransferDraft(
      fromId: from.account.id,
      toId: to.account.id,
      amountKurus: amount,
      date: date,
    );

    try {
      if (editing == null) {
        final added = await repo.add(draft);
        undoToast(
          toast,
          '${prefs.money(amount)} aktarıldı',
          () => repo.remove(added),
        );
      } else {
        final oldRef = MoveRef(editing.id);
        final added = await repo.replace(oldRef, draft);
        undoToast(
          toast,
          'Değişiklik kaydedildi',
          () => repo.undoReplace(added, oldRef),
        );
      }
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    final wallet = ref.watch(walletProvider).value;
    final accounts = wallet?.accounts ?? const <AccountView>[];
    final (:from, :to) = _resolveAccounts(accounts);
    final toAccounts = [
      for (final a in accounts)
        if (from != null && a.account.id != from.account.id) a,
    ];
    final amount = _amountKurus;
    final canSave = amount > 0 && from != null && to != null;
    final labelStyle = walletText(context, 12, color: c.muted);

    return Focus(
      focusNode: _sheetFocus,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AmountDisplay(
              text: _hiddenAmount ? '₺•••' : typedText(_typed),
              empty: !_hiddenAmount && _typed.isEmpty,
              size: 52,
              height: 80,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Nereden', textAlign: TextAlign.center, style: labelStyle),
                const SizedBox(height: 4),
                Wrap(
                  key: const Key('transferFrom'),
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 0,
                  children: [
                    for (final a in accounts)
                      _AccountChip(
                        label: a.account.name,
                        selected:
                            from != null && a.account.id == from.account.id,
                        onTap: from == null
                            ? null
                            : () => _pickFrom(a.account.id, from, to),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Nereye', textAlign: TextAlign.center, style: labelStyle),
                const SizedBox(height: 4),
                Wrap(
                  key: const Key('transferTo'),
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 0,
                  children: [
                    for (final a in toAccounts)
                      _AccountChip(
                        label: a.account.name,
                        selected: to != null && a.account.id == to.account.id,
                        onTap: from == null
                            ? null
                            : () => _pickTo(a.account.id, from),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (from != null && to != null) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                key: const Key('transferPreview'),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _PreviewRow(
                      label: '${from.account.name} şu olacak',
                      value: prefs.money(_baseBalance(from) - amount),
                    ),
                    Divider(height: 1, thickness: 1, color: c.line),
                    _PreviewRow(
                      label: '${to.account.name} şu olacak',
                      value: prefs.money(_baseBalance(to) + amount),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 2),
          Keypad(onKey: _onKey, keyHeight: 46),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: MButton(
              label: 'Aktar',
              onPressed: _saving || !canSave
                  ? null
                  : () => _save(from: from, to: to),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          semanticLabel: label,
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Center(
              widthFactor: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: selected ? c.text : c.card,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: selected ? c.text : c.line),
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(
                      context,
                      13,
                      weight: FontWeight.w500,
                      color: selected ? c.bg : c.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: walletText(context, 14, color: c.muted),
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  value,
                  maxLines: 1,
                  style: walletText(context, 14, weight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final Map<LogicalKeyboardKey, String> _hardwareDigits = {
  LogicalKeyboardKey.digit0: '0',
  LogicalKeyboardKey.digit1: '1',
  LogicalKeyboardKey.digit2: '2',
  LogicalKeyboardKey.digit3: '3',
  LogicalKeyboardKey.digit4: '4',
  LogicalKeyboardKey.digit5: '5',
  LogicalKeyboardKey.digit6: '6',
  LogicalKeyboardKey.digit7: '7',
  LogicalKeyboardKey.digit8: '8',
  LogicalKeyboardKey.digit9: '9',
  LogicalKeyboardKey.numpad0: '0',
  LogicalKeyboardKey.numpad1: '1',
  LogicalKeyboardKey.numpad2: '2',
  LogicalKeyboardKey.numpad3: '3',
  LogicalKeyboardKey.numpad4: '4',
  LogicalKeyboardKey.numpad5: '5',
  LogicalKeyboardKey.numpad6: '6',
  LogicalKeyboardKey.numpad7: '7',
  LogicalKeyboardKey.numpad8: '8',
  LogicalKeyboardKey.numpad9: '9',
};

String? _mapHardwareKey(KeyEvent event) {
  final k = event.logicalKey;
  if (k == LogicalKeyboardKey.backspace) return 'del';
  if (k == LogicalKeyboardKey.comma ||
      k == LogicalKeyboardKey.period ||
      k == LogicalKeyboardKey.numpadComma ||
      k == LogicalKeyboardKey.numpadDecimal) {
    return ',';
  }
  final digit = _hardwareDigits[k];
  if (digit != null) return digit;
  final ch = event.character;
  if (ch == ',' || ch == '.') return ',';
  if (ch != null && ch.length == 1) {
    final code = ch.codeUnitAt(0);
    if (code >= 0x30 && code <= 0x39) return ch;
  }
  return null;
}
