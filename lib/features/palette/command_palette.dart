import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../app/web_shell.dart';
import '../../core/format/text.dart';
import '../../data/db/database.dart';
import '../../data/repos/moves_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../../domain/ledger.dart';
import '../../domain/quick_entry.dart';
import '../ledger/entry_sheet.dart';
import '../ledger/ledger_model.dart';
import '../ledger/save_entry.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';

final _openPalettes = Expando<bool>();

/// Opens the command palette, unless it already shows.
void openPalette(BuildContext context) {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_openPalettes[navigator] ?? false) return;
  _openPalettes[navigator] = true;
  unawaited(
    navigator
        .push<void>(_PaletteRoute())
        .whenComplete(() => _openPalettes[navigator] = false),
  );
}

class _PaletteRoute extends PopupRoute<void> {
  @override
  Color get barrierColor => const Color(0x73000000); // black at 45 %

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Kapat';

  @override
  Duration get transitionDuration => Motion.press;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => FadeTransition(
    opacity: animation,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 96, 16, 16),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: 'Komut paleti',
            child: const _Palette(),
          ),
        ),
      ),
    ),
  );
}

class _Command {
  const _Command(this.label, this.run, [this.keys]);

  final String label;

  /// Runs once the palette is gone, over the context it is given.
  final void Function(BuildContext) run;
  final String? keys;
}

/// A typed line that can be saved.
class _Quick {
  const _Quick({
    required this.entry,
    required this.draft,
    required this.category,
    required this.payee,
    required this.statementDay,
    required this.problem,
  });

  final QuickEntry entry;
  final EntryDraft draft;
  final Category category;
  final QuickPayee payee;
  final int? statementDay;
  final String? problem;
}

class _Palette extends ConsumerStatefulWidget {
  const _Palette();

  @override
  ConsumerState<_Palette> createState() => _PaletteState();
}

class _PaletteState extends ConsumerState<_Palette> {
  final _query = TextEditingController();
  int _selected = 0;

  /// Set once something ran, so a second Enter does nothing.
  bool _ran = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  _Quick? _quick(Wallet? wallet, List<Category>? categories) {
    if (wallet == null || categories == null) return null;
    final payees = [
      for (final c in wallet.cards)
        QuickPayee(
          key: PaymentRef(PaymentKind.card, c.card.id).encode(),
          name: c.card.name,
          isCard: true,
        ),
      for (final a in wallet.accounts)
        QuickPayee(
          key: PaymentRef(PaymentKind.account, a.account.id).encode(),
          name: a.account.name,
          isCard: false,
        ),
    ];
    final entry = parseQuickEntry(_query.text, payees);
    if (entry == null) return null;
    final key = entry.payeeKey ?? wallet.defaultPayment.encode();
    final payee = payees.where((p) => p.key == key).firstOrNull;
    final expense = [
      for (final c in categories)
        if (c.kind == EntryKind.expense.name) c,
    ];
    final category =
        guessCategory(entry.note, expense) ??
        expense.where((c) => c.isFallback).firstOrNull ??
        expense.firstOrNull;
    if (payee == null || category == null) return null;
    final payment = PaymentRef.parse(payee.key)!;
    return _Quick(
      entry: entry,
      category: category,
      payee: payee,
      statementDay: wallet.cards
          .where((c) => payee.isCard && c.card.id == payment.id)
          .firstOrNull
          ?.card
          .statementDay,
      problem: quickProblem(entry, payee),
      draft: EntryDraft(
        kind: EntryKind.expense,
        amountKurus: entry.amountKurus,
        date: ref.read(todayProvider),
        note: entry.note.isEmpty ? null : entry.note,
        categoryId: category.id,
        payment: payment,
        installments: entry.installments,
      ),
    );
  }

  List<_Command> _commands({required bool dark, required bool hidden}) {
    final prefs = ref.read(prefsProvider.notifier);
    return [
      for (final (path, label, _, key) in webPages)
        _Command(
          '$label sayfasına git',
          (context) => GoRouter.of(context).go(path),
          'G $key',
        ),
      _Command('Gider ekle', openEntry, 'N'),
      _Command(
        dark ? 'Açık temaya geç' : 'Koyu temaya geç',
        (_) => prefs.setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
      ),
      _Command(
        hidden ? 'Tutarları göster' : 'Tutarları gizle',
        (_) => prefs.setHideAmounts(!hidden),
      ),
    ];
  }

  void _run(_Command command) {
    if (_ran) return;
    _ran = true;
    final navigator = Navigator.of(context, rootNavigator: true);
    navigator.pop();
    command.run(navigator.context);
  }

  Future<void> _save(_Quick quick) async {
    if (_ran || quick.problem != null) return;
    _ran = true;
    final toast = ref.read(toastProvider.notifier);
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = ModalRoute.of(context);
    try {
      await saveEntry(ref, quick.draft, statementDay: quick.statementDay);
    } catch (_) {
      _ran = false;
      failedToast(toast);
      return;
    }
    // Escape may have closed the palette while the record was written.
    if (route != null && route.isCurrent) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    ref.watch(todayProvider);
    final quick = _quick(
      ref.watch(walletProvider).value,
      ref.watch(categoriesProvider).value,
    );
    final all = _commands(
      dark: Theme.of(context).brightness == Brightness.dark,
      hidden: prefs.hideAmounts,
    );
    final wanted = trLower(_query.text.trim());
    final commands = quick != null
        ? all
        : [
            for (final command in all)
              if (trLower(command.label).contains(wanted)) command,
          ];
    final selected = commands.isEmpty
        ? 0
        : _selected.clamp(0, commands.length - 1);

    void submit() {
      if (quick != null) {
        unawaited(_save(quick));
      } else if (commands.isNotEmpty) {
        _run(commands[selected]);
      }
    }

    KeyEventResult onKey(FocusNode node, KeyEvent event) {
      if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
        return KeyEventResult.ignored;
      }
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.arrowUp) {
        final by = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
        if (commands.isNotEmpty) {
          setState(
            () => _selected = (selected + by).clamp(0, commands.length - 1),
          );
        }
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        // A row reached with Tab runs itself, and only itself.
        if (buttonHasFocus) return KeyEventResult.ignored;
        if (event is KeyDownEvent) submit();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    return Material(
      key: const Key('palette'),
      color: c.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: c.line),
      ),
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: onKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: TextField(
                controller: _query,
                autofocus: true,
                style: walletText(context, 16),
                textInputAction: TextInputAction.done,
                // The keys above act; this keeps the focus in the field.
                onEditingComplete: submit,
                onChanged: (_) => setState(() => _selected = 0),
                decoration: InputDecoration(
                  hintText: 'Ara veya yaz: 450 migros',
                  hintStyle: walletText(context, 16, color: c.muted),
                  border: InputBorder.none,
                ),
              ),
            ),
            Divider(height: 1, thickness: 1, color: c.line),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(8),
                children: [
                  if (quick != null) ...[
                    _QuickBlock(
                      quick: quick,
                      amount: prefs.money(quick.entry.amountKurus),
                      onSave: () => unawaited(_save(quick)),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (commands.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      child: Text(
                        'Git ve yap',
                        style: walletText(context, 12, color: c.muted),
                      ),
                    ),
                    for (final (i, command) in commands.indexed)
                      _CommandRow(
                        command: command,
                        // Enter saves the typed line while there is one.
                        selected: quick == null && i == selected,
                        onTap: () => _run(command),
                      ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Eşleşen komut yok.',
                        style: walletText(context, 14, color: c.muted),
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

/// What Enter would save, or why it cannot.
class _QuickBlock extends StatelessWidget {
  const _QuickBlock({
    required this.quick,
    required this.amount,
    required this.onSave,
  });

  final _Quick quick;
  final String amount;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final problem = quick.problem;
    final count = quick.entry.installments;
    final note = quick.entry.note;
    return Pressable(
      onTap: problem == null ? onSave : null,
      insetRing: true,
      borderRadius: BorderRadius.circular(Radii.field),
      child: Container(
        key: const Key('quickPreview'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(Radii.field),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hızlı giriş', style: walletText(context, 12, color: c.muted)),
            const SizedBox(height: 4),
            Text(
              amount,
              style: walletText(context, 24, weight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in [
                  if (note.isNotEmpty) note,
                  quick.category.name,
                  quick.payee.name,
                  if (count > 1) '$count taksit',
                ])
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.line),
                    ),
                    child: Text(tag, style: walletText(context, 12)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              problem ?? 'Enter ile kaydet',
              style: walletText(
                context,
                12,
                color: problem == null ? c.muted : c.dangerBar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommandRow extends StatelessWidget {
  const _CommandRow({
    required this.command,
    required this.selected,
    required this.onTap,
  });

  final _Command command;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          insetRing: true,
          borderRadius: BorderRadius.circular(Radii.field),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? c.accentSoft : null,
              borderRadius: BorderRadius.circular(Radii.field),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(command.label, style: walletText(context, 14)),
                ),
                if (command.keys case final keys?)
                  Text(keys, style: walletText(context, 11, color: c.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
