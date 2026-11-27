import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import 'router.dart';

/// Returns true when the current primary focus is inside an [EditableText].
bool isEditingText() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return false;
  if (ctx.widget is EditableText) return true;
  return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
}

class KeyboardShortcutsScope extends StatefulWidget {
  const KeyboardShortcutsScope({
    super.key,
    required this.child,
    required this.onGo,
    required this.onAddExpense,
    this.onCommandPalette,
  });

  final Widget child;
  final void Function(String path) onGo;
  final VoidCallback onAddExpense;
  final VoidCallback? onCommandPalette;

  @override
  State<KeyboardShortcutsScope> createState() => _KeyboardShortcutsScopeState();
}

class _KeyboardShortcutsScopeState extends State<KeyboardShortcutsScope> {
  static const Duration _goSequenceTimeout = Duration(milliseconds: 1500);

  bool _gArmed = false;
  Timer? _goTimer;

  @override
  void dispose() {
    _goTimer?.cancel();
    super.dispose();
  }

  void _armGo() {
    _goTimer?.cancel();
    _gArmed = true;
    _goTimer = Timer(_goSequenceTimeout, _disarmGo);
  }

  void _disarmGo() {
    _goTimer?.cancel();
    _goTimer = null;
    _gArmed = false;
  }

  bool _isModifierKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.shift ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.control ||
        key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.meta ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight ||
        key == LogicalKeyboardKey.alt ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.capsLock;
  }

  String _canonicalGoKey(String raw) {
    if (raw == 'İ' || raw == 'i' || raw == 'I') return 'I';
    return raw.toUpperCase();
  }

  String? _matchGoPath(KeyDownEvent event) {
    final char = event.character;
    final raw = (char != null && char.isNotEmpty)
        ? char
        : event.logicalKey.keyLabel;
    if (raw.length != 1) return null;
    final target = _canonicalGoKey(raw);
    for (final destination in allNavDestinations) {
      if (_canonicalGoKey(destination.goKey) == target) {
        return destination.path;
      }
    }
    return null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final keyboard = HardwareKeyboard.instance;
    final platform = Theme.of(context).platform;
    final isApple =
        platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;
    final isCommandModifier =
        keyboard.isMetaPressed || (!isApple && keyboard.isControlPressed);

    // Meta+K (or Ctrl+K on non-Apple platforms) works even inside text fields.
    if (event.logicalKey == LogicalKeyboardKey.keyK &&
        isCommandModifier &&
        !keyboard.isAltPressed) {
      if (widget.onCommandPalette != null) {
        _disarmGo();
        widget.onCommandPalette!();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (isEditingText()) {
      _disarmGo();
      return KeyEventResult.ignored;
    }

    if (_isModifierKey(event.logicalKey)) {
      return KeyEventResult.ignored;
    }

    final hasModifier =
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed;
    if (hasModifier) {
      _disarmGo();
      return KeyEventResult.ignored;
    }

    if (_gArmed) {
      _disarmGo();
      final path = _matchGoPath(event);
      if (path != null) {
        widget.onGo(path);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyG) {
      _armGo();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyN) {
      widget.onAddExpense();
      return KeyEventResult.handled;
    }

    final isQuestion =
        event.logicalKey == LogicalKeyboardKey.question ||
        (event.logicalKey == LogicalKeyboardKey.slash &&
            keyboard.isShiftPressed) ||
        event.character == '?';
    if (isQuestion) {
      showShortcutsDialog(context);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: widget.child,
    );
  }
}

void showShortcutsDialog(BuildContext context) {
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Kapat',
    barrierColor: Colors.black.withValues(alpha: 0.4),
    transitionDuration: Duration.zero,
    pageBuilder: (dialogContext, _, _) => const _ShortcutsDialog(),
  );
}

class _ShortcutEntry {
  const _ShortcutEntry({
    required this.keys,
    required this.description,
    this.separator,
  });

  final List<String> keys;
  final String description;
  final String? separator;
}

const List<_ShortcutEntry> _shortcutEntries = [
  _ShortcutEntry(keys: ['N'], description: 'Harcama gir'),
  _ShortcutEntry(keys: ['⌘K'], description: 'Komut paleti'),
  _ShortcutEntry(
    keys: ['G', 'O P B İ L'],
    separator: 'sonra',
    description: 'Bölüme git',
  ),
  _ShortcutEntry(keys: ['J / K'], description: 'Listede gezin'),
  _ShortcutEntry(keys: ['⏎'], description: 'Detayı aç'),
  _ShortcutEntry(keys: ['E'], description: 'Düzenle'),
  _ShortcutEntry(keys: ['⌫'], description: 'Sil'),
  _ShortcutEntry(keys: ['[ / ]'], description: 'Önceki / sonraki ay'),
  _ShortcutEntry(keys: ['Esc'], description: 'Kapat'),
];

class _ShortcutsDialog extends StatelessWidget {
  const _ShortcutsDialog();

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Dialog(
      backgroundColor: tokens.surf,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BerrakRadius.box),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Kısayollar',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: tokens.text,
                        ),
                      ),
                    ),
                    Pressable(
                      onTap: () => Navigator.of(context).pop(),
                      semanticLabel: 'Kapat',
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: PhIcon(Ph.x, size: 18, color: tokens.muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < _shortcutEntries.length; i++) ...[
                  _ShortcutRow(entry: _shortcutEntries[i]),
                  if (i < _shortcutEntries.length - 1)
                    Divider(height: 1, thickness: 1, color: tokens.line),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.entry});

  final _ShortcutEntry entry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              entry.description,
              style: TextStyle(fontSize: 14, color: tokens.text),
            ),
          ),
          const SizedBox(width: 12),
          for (var i = 0; i < entry.keys.length; i++) ...[
            if (i > 0 && entry.separator != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  entry.separator!,
                  style: TextStyle(fontSize: 12, color: tokens.muted),
                ),
              ),
            _ShortcutKeyChip(entry.keys[i]),
          ],
        ],
      ),
    );
  }
}

class _ShortcutKeyChip extends StatelessWidget {
  const _ShortcutKeyChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tokens.raised,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: tokens.line),
      ),
      child: KeyLabel(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: tokens.text,
        ),
      ),
    );
  }
}
