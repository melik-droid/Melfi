import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/keypad.dart';
import '../../design/design.dart';
import '../ledger/entry_parts.dart';
import '../wallet/wallet_motion.dart';
import '../wallet/wallet_ui.dart';

/// An amount typed on the keypad that may start from a given figure. The first
/// digit replaces that figure; backspace edits it unless it is hidden.
class TypedAmount {
  TypedAmount([this._start]);

  int? _start;
  String? _typed;

  /// Nothing to save yet: no starting figure and no digit.
  bool get isEmpty => _typed?.isEmpty ?? _start == null;

  int get kurus => _typed == null ? _start ?? 0 : typedKurus(_typed!);

  void press(String key, {required bool hidden}) {
    final start = _start;
    final editsStart = key == 'del' && !hidden && start != null;
    final from = _typed ?? (editsStart ? typedFrom(start) : '');
    _typed = pressKey(from, key);
  }

  /// Starts over from a preset figure.
  void set(int kurus) {
    _start = kurus;
    _typed = null;
  }

  /// What the display shows; [hidden] covers a figure the user did not type.
  String display({required bool hidden}) {
    if (_typed case final typed?) return typedText(typed);
    final start = _start;
    if (start == null) return typedText('');
    return hidden ? '₺***' : typedText(typedFrom(start));
  }
}

/// A bottom-sheet body that takes one amount: a line saying what it is for,
/// the amount, presets, extra choices, a preview, the keypad and the button.
/// While [calendarOpen], [calendar] takes the place of the preview and keypad.
class AmountSheet extends StatelessWidget {
  const AmountSheet({
    super.key,
    required this.line,
    required this.display,
    required this.empty,
    required this.onKey,
    this.chips = const [],
    this.choices = const [],
    required this.rows,
    this.warning,
    this.calendar,
    this.calendarOpen = false,
    required this.button,
  });

  final String line;
  final String display;
  final bool empty;
  final ValueChanged<String> onKey;
  final List<Widget> chips;
  final List<Widget> choices;

  /// Label and value pairs.
  final List<(String, String)> rows;
  final String? warning;
  final Widget? calendar;
  final bool calendarOpen;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const side = EdgeInsets.symmetric(horizontal: 20);
    final note = warning;
    final days = calendar;

    return KeypadFocus(
      onKey: onKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: side,
            child: Text(
              line,
              textAlign: TextAlign.center,
              style: walletText(context, 13, color: c.muted),
            ),
          ),
          Padding(
            padding: side,
            child: AmountDisplay(
              text: display,
              empty: empty,
              size: 52,
              height: 70,
            ),
          ),
          if (chips.isNotEmpty)
            Padding(
              padding: side,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: chips,
              ),
            ),
          for (final choice in choices) Padding(padding: side, child: choice),
          const SizedBox(height: 10),
          Unfold(
            open: calendarOpen,
            child: days == null ? null : Padding(padding: side, child: days),
          ),
          Unfold(
            open: !calendarOpen,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (note != null)
                  Padding(
                    padding: side.copyWith(bottom: 8),
                    child: Text(
                      note,
                      textAlign: TextAlign.center,
                      style: walletText(context, 13, color: c.danger),
                    ),
                  ),
                Padding(
                  padding: side,
                  child: Container(
                    key: const Key('previewBox'),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        for (final (i, (label, value)) in rows.indexed) ...[
                          if (i > 0)
                            Divider(height: 1, thickness: 1, color: c.line),
                          PreviewRow(label: label, value: value),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Keypad(onKey: onKey, keyHeight: 46),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Padding(padding: side, child: button),
        ],
      ),
    );
  }
}

/// Hands the hardware keyboard's digits, comma and backspace to [onKey].
class KeypadFocus extends StatefulWidget {
  const KeypadFocus({super.key, required this.onKey, required this.child});

  final ValueChanged<String> onKey;
  final Widget child;

  @override
  State<KeypadFocus> createState() => _KeypadFocusState();
}

class _KeypadFocusState extends State<KeypadFocus> {
  final _focus = FocusNode(debugLabel: 'keypad');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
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
    widget.onKey(key);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    autofocus: true,
    onKeyEvent: _onKeyEvent,
    child: widget.child,
  );
}

/// A rounded choice among a few, filled while chosen.
class PickChip extends StatelessWidget {
  const PickChip({
    super.key,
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
          haptic: selected ? null : Haptic.select,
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

/// "What it will be": a label with its value at the right.
class PreviewRow extends StatelessWidget {
  const PreviewRow({super.key, required this.label, required this.value});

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
                maxLines: 2,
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
                  key: Key('preview-value-$label'),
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
