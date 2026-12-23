import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

const _length = 6;
const double _boxWidth = 46;
const double _boxHeight = 56;
const double _gap = 8;

/// A six digit code in six boxes. The boxes are only drawn: one unseen text
/// field lies over them, so typing, the system's paste menu, the keyboard's
/// code suggestion and screen readers work as in any other field.
class CodeField extends StatefulWidget {
  const CodeField({
    super.key,
    required this.onDone,
    required this.label,
    this.onChanged,
    this.error = false,
    this.enabled = true,
    this.autofocus = false,
    this.clearCount = 0,
    this.maxBoxWidth = _boxWidth,
    this.fill,
    this.line,
  });

  /// Called with the six digits when the last one arrives.
  final ValueChanged<String> onDone;

  /// Called with the digits so far whenever the user edits them.
  final ValueChanged<String>? onChanged;

  /// What screen readers call the field.
  final String label;

  /// Marks the boxes until the digits are edited. The next digit typed starts
  /// the code over.
  final bool error;

  /// Off while a code is being checked. The keyboard stays where it is.
  final bool enabled;
  final bool autofocus;

  /// The field empties whenever this changes.
  final int clearCount;

  /// The boxes narrow together where there is less room.
  final double maxBoxWidth;

  /// The boxes' colours where the usual ones would not show.
  final Color? fill, line;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  final _controller = TextEditingController();

  /// The code last handed to [CodeField.onDone], until the digits change.
  String? _sent;

  /// The digits were edited since [CodeField.error] last changed.
  bool _edited = false;

  bool get _marked => widget.error && !_edited;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_keepCursorAtEnd);
  }

  @override
  void didUpdateWidget(CodeField old) {
    super.didUpdateWidget(old);
    if (old.error != widget.error || old.enabled != widget.enabled) {
      _edited = false;
    }
    if (old.clearCount != widget.clearCount) {
      _controller.clear();
      _sent = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The boxes show no cursor, so a tap in the middle must not move it.
  void _keepCursorAtEnd() {
    final selection = _controller.selection;
    final end = _controller.text.length;
    if (selection.isValid &&
        selection.isCollapsed &&
        selection.baseOffset != end) {
      _controller.selection = TextSelection.collapsed(offset: end);
    }
  }

  void _changed(String code) {
    setState(() => _edited = true);
    widget.onChanged?.call(code);
    if (code == _sent) return;
    _sent = code.length == _length ? code : null;
    if (_sent != null) widget.onDone(code);
  }

  TextEditingValue _format(TextEditingValue old, TextEditingValue value) {
    if (!widget.enabled) return old;
    // Spaces and letters go first, the length after: "482 915" is six digits.
    final added = _added(old, value.text);
    // A whole code pasted into a half typed one, among other words perhaps.
    final pasted = RegExp(r'(?<!\d)\d{3}[\s-]?\d{3}(?!\d)')
        .firstMatch(added)?[0];
    var digits = _digits(pasted ?? value.text);
    if (pasted == null && _marked && _digits(added).isNotEmpty) {
      digits = _digits(added);
    }
    if (digits.length > _length) digits = digits.substring(0, _length);
    if (digits == value.text) return value;
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }

  /// What [text] has in the place of [old]'s selection, or nothing when
  /// something was only taken out.
  static String _added(TextEditingValue old, String text) {
    final selection = old.selection;
    if (!selection.isValid) return text;
    final before = selection.textBefore(old.text);
    final after = selection.textAfter(old.text);
    if (text.length < before.length + after.length) return '';
    // The keyboard may also replace everything, as a code suggestion does.
    if (!text.startsWith(before) || !text.endsWith(after)) return text;
    return text.substring(before.length, text.length - after.length);
  }

  static String _digits(String text) => text.replaceAll(RegExp(r'\D'), '');

  @override
  Widget build(BuildContext context) {
    final input = TextSelectionTheme(
      // The text is unseen; its selection and handles must be too.
      data: const TextSelectionThemeData(
        selectionColor: Colors.transparent,
        selectionHandleColor: Colors.transparent,
      ),
      child: TextField(
        controller: _controller,
        autofocus: widget.autofocus,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [TextInputFormatter.withFunction(_format)],
        onChanged: _changed,
        // The keyboard's done key must not close it over a half typed code.
        onEditingComplete: () {},
        showCursor: false,
        magnifierConfiguration: TextMagnifierConfiguration.disabled,
        style: const TextStyle(color: Colors.transparent),
        decoration: null,
      ),
    );

    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        // Narrower than this, the boxes shrink together.
        constraints: BoxConstraints(
          maxWidth: _length * widget.maxBoxWidth + (_length - 1) * _gap,
        ),
        child: SizedBox(
          height: _boxHeight,
          child: Stack(
            children: [
              // The field above says what is in them.
              ExcludeSemantics(
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => _boxes(context),
                ),
              ),
              Positioned.fill(
                child: MergeSemantics(
                  child: Semantics(
                    label: widget.label,
                    enabled: widget.enabled,
                    child: IgnorePointer(
                      ignoring: !widget.enabled,
                      child: input,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _boxes(BuildContext context) {
    final c = context.colors;
    final code = _controller.text;
    final style = Theme.of(context).textTheme.bodyLarge!.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      color: _marked
          ? c.danger
          : widget.enabled
          ? c.text
          : c.muted,
    );
    Color line(int i) => _marked
        ? c.danger
        : i == code.length && widget.enabled
        ? c.accent
        : widget.line ?? c.line;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: [
        for (var i = 0; i < _length; i++)
          Expanded(
            child: DecoratedBox(
              key: ValueKey('codeBox$i'),
              decoration: BoxDecoration(
                color: widget.fill ?? c.bg,
                border: Border.all(color: line(i), width: 1.5),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Padding(
                padding: const EdgeInsets.all(2),
                // Large text shrinks to the box instead of being cut off.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(i < code.length ? code[i] : '', style: style),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
