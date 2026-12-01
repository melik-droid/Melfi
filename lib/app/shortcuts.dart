import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/ledger/entry_sheet.dart';
import 'platform.dart';
import 'web_shell.dart';

/// The web's keyboard shortcuts: `N`, `G` then a page letter, `⌘K` or
/// `Ctrl+K`. Nothing runs while a sheet or another popup is open; single keys
/// stay out of text fields.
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
  /// How long the key after `G` is awaited.
  static const _chordWait = Duration(milliseconds: 1500);

  Timer? _afterG;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _afterG?.cancel();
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

  void _endChord() {
    _afterG?.cancel();
    _afterG = null;
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || ref.read(phoneProvider)) return false;
    final navigator = widget.router.routerDelegate.navigatorKey.currentState;
    if (navigator == null || _covered(navigator)) {
      _endChord();
      return false;
    }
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
      _endChord();
      palette(navigator.context);
      return true;
    }
    if (_typing) {
      _endChord();
      return false;
    }
    final letter = (event.character ?? event.logicalKey.keyLabel).toLowerCase();
    if (_afterG != null) {
      _endChord();
      for (final (path, _, _, key) in webPages) {
        if (key.toLowerCase() == letter) {
          widget.router.go(path);
          return true;
        }
      }
      return false;
    }
    switch (letter) {
      case 'g':
        _afterG = Timer(_chordWait, _endChord);
        return true;
      case 'n':
        openEntry(navigator.context);
        return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
