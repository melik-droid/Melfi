import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A text field, optionally compact and without a visible label above it.
class MTextField extends StatelessWidget {
  const MTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.autofocus = false,
    this.maxLength,
    this.autocorrect = true,
    this.autofillHints = const [],
    this.showLabel = true,
    this.compact = false,
  });

  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final bool autofocus;
  final int? maxLength;

  /// Off for what is no word, such as an address. Turns suggestions off too.
  final bool autocorrect;

  /// What the system may offer to fill in.
  final Iterable<String> autofillHints;
  final bool showLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final style = compact
        ? text.bodyMedium!.copyWith(fontSize: 15)
        : text.bodyLarge!;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          borderSide: BorderSide(color: color, width: width),
        );

    final field = Semantics(
      label: label,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        autofocus: autofocus,
        maxLength: maxLength,
        autocorrect: autocorrect,
        enableSuggestions: autocorrect,
        autofillHints: autofillHints,
        style: style,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: style.copyWith(color: c.muted),
          counterText: '',
          errorText: errorText,
          errorMaxLines: 3,
          errorStyle: text.bodySmall!.copyWith(color: c.danger),
          filled: true,
          fillColor: c.card,
          isDense: true,
          constraints: compact ? const BoxConstraints(minHeight: 42) : null,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: compact ? 10.5 : 14,
          ),
          enabledBorder: border(c.line),
          focusedBorder: border(c.accent, 2),
          errorBorder: border(c.danger),
          focusedErrorBorder: border(c.danger, 2),
        ),
      ),
    );

    if (!showLabel) return field;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The field below carries the label for screen readers.
        ExcludeSemantics(
          child: Text(label, style: text.bodySmall!.copyWith(color: c.muted)),
        ),
        const SizedBox(height: 6),
        field,
      ],
    );
  }
}
