import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../features/quick_add/quick_add.dart';
import 'platform.dart';
import 'prefs.dart';
import 'web_shell.dart';
import '../l10n/l10n.dart';

/// The web's keyboard shortcuts: `1`–`6` for the pages in sidebar order,
/// `N`, `⌘K` or `Ctrl+K`. Number keys do not depend on the keyboard's
/// language. Nothing runs during the first launch or while a sheet or another
/// popup is open; single keys stay out of text fields.
class AppShortcuts extends ConsumerStatefulWidget {
  const AppShortcuts({
    super.key,
    required this.router,
    required this.child,
    this.onPalette,
  });

  final GoRouter router;
  final Widget child;

  /// Opens the command palette over the context it is given.
  final void Function(BuildContext)? onPalette;

  @override
  ConsumerState<AppShortcuts> createState() => _AppShortcutsState();
}

class _AppShortcutsState extends ConsumerState<AppShortcuts> {
  /// The number keys, top row and keypad, for the pages in order.
  static const _digits = [
    [LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1],
    [LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2],
    [LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3],
    [LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4],
    [LogicalKeyboardKey.digit5, LogicalKeyboardKey.numpad5],
    [LogicalKeyboardKey.digit6, LogicalKeyboardKey.numpad6],
    [LogicalKeyboardKey.digit7, LogicalKeyboardKey.numpad7],
  ];

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  static bool _covered(NavigatorState navigator) {
    Route<void>? top;
    // Looks at the top route without popping anything.
    navigator.popUntil((route) {
      top = route as Route<void>?;
      return true;
    });
    return top is PopupRoute;
  }

  static bool get _typing =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>() !=
      null;

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || ref.read(phoneProvider)) return false;
    if (ref.read(prefsProvider).onboarding) return false;
    final navigator = widget.router.routerDelegate.navigatorKey.currentState;
    if (navigator == null || _covered(navigator)) return false;
    final hardware = HardwareKeyboard.instance;
    final command = hardware.isMetaPressed || hardware.isControlPressed;
    if (command || hardware.isAltPressed) {
      // Only ⌘K and Ctrl+K are ours; the browser keeps the rest.
      final palette = widget.onPalette;
      if (palette == null ||
          hardware.isAltPressed ||
          hardware.isShiftPressed ||
          event.logicalKey != LogicalKeyboardKey.keyK) {
        return false;
      }
      palette(navigator.context);
      return true;
    }
    if (_typing) return false;
    for (final (i, keys) in _digits.indexed) {
      if (i < webPages.length && keys.contains(event.logicalKey)) {
        widget.router.go(webPages[i].$1);
        return true;
      }
    }
    final letter = (event.character ?? event.logicalKey.keyLabel).toLowerCase();
    if (letter == 'n') {
      openQuickAdd(navigator.context);
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The keys of the command palette as this computer writes them.
List<String> get paletteKeys =>
    defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS
    ? const ['⌘', 'K']
    : const ['Ctrl', 'K'];

/// Every web shortcut, listed from the sidebar.
SheetPage shortcutsPage() => SheetPage(
  titleOf: (l10n) => l10n.shortcutsTitle,
  builder: (context) {
    final c = context.colors;
    Widget row(Key key, String label, List<String> keys) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(fontSize: 14, color: c.text),
            ),
          ),
          const SizedBox(width: 12),
          KeyCaps(keys),
        ],
      ),
    );
    final rows = [
      for (final (i, (_, label, _)) in webPages.indexed)
        row(Key('shortcut-${i + 1}'), label(context.l10n), ['${i + 1}']),
      row(const Key('shortcut-N'), context.l10n.shortcutAddExpense, const [
        'N',
      ]),
      row(
        const Key('shortcut-palette'),
        context.l10n.shortcutCommands,
        paletteKeys,
      ),
    ];
    return MCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
            r,
          ],
        ],
      ),
    );
  },
);
