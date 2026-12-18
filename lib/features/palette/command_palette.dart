import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../app/web_shell.dart';
import '../../core/format/text.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../ledger/entry_sheet.dart';
import '../quick_add/quick_add.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';
import '../savings/savings_sheets.dart';

final _openPalettes = Expando<bool>();

/// Opens the command palette, unless it already shows.
void openPalette(BuildContext context) {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_openPalettes[navigator] ?? false) return;
  _openPalettes[navigator] = true;
  unawaited(
    navigator
        .push<void>(_PaletteRoute(context.l10n.actionClose))
        .whenComplete(() => _openPalettes[navigator] = false),
  );
}

class _PaletteRoute extends PopupRoute<void> {
  _PaletteRoute(this.closeLabel);

  final String closeLabel;

  @override
  Color get barrierColor => const Color(0x73000000); // black at 45 %

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => closeLabel;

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
            label: context.l10n.commandPalette,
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
  final List<String>? keys;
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

  List<_Command> _commands({required bool dark, required bool hidden}) {
    final prefs = ref.read(prefsProvider.notifier);
    final l10n = context.l10n;
    return [
      for (final (i, (path, label, _)) in webPages.indexed)
        _Command(
          l10n.commandGoTo(label(l10n)),
          (context) => GoRouter.of(context).go(path),
          ['${i + 1}'],
        ),
      _Command(l10n.addExpense, openQuickAdd, const ['N']),
      _Command(
        l10n.addIncome,
        (context) => openEntry(context, kind: EntryKind.income),
      ),
      _Command(l10n.savingsAddWish, openAddWish),
      _Command(l10n.savingsAddGoal, openAddGoal),
      _Command(
        dark ? l10n.commandLightTheme : l10n.commandDarkTheme,
        (_) => prefs.setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
      ),
      _Command(
        hidden ? l10n.showAmounts : l10n.hideAmounts,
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    ref.watch(todayProvider);
    final all = _commands(
      dark: Theme.of(context).brightness == Brightness.dark,
      hidden: prefs.hideAmounts,
    );
    final wanted = trLower(_query.text.trim());
    final commands = [
      for (final command in all)
        if (trLower(command.label).contains(wanted)) command,
    ];
    final selected = commands.isEmpty
        ? 0
        : _selected.clamp(0, commands.length - 1);

    void submit() {
      if (commands.isNotEmpty) _run(commands[selected]);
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
                  hintText: context.l10n.searchCommands,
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
                  if (commands.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      child: Text(
                        context.l10n.commandGoAndDo,
                        style: walletText(context, 12, color: c.muted),
                      ),
                    ),
                    for (final (i, command) in commands.indexed)
                      _CommandRow(
                        command: command,
                        selected: i == selected,
                        onTap: () => _run(command),
                      ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        context.l10n.commandNoMatch,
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
                if (command.keys case final keys?) KeyCaps(keys),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
