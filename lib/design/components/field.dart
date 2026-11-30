import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A labelled text field.
class MTextField extends StatelessWidget {
  const MTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.keyboardType,
    this.onChanged,
    this.errorText,
    this.autofocus = false,
    this.maxLength,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final bool autofocus;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          borderSide: BorderSide(color: color, width: width),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The field below carries the label for screen readers.
        ExcludeSemantics(
          child: Text(label, style: text.bodySmall!.copyWith(color: c.muted)),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            onChanged: onChanged,
            autofocus: autofocus,
            maxLength: maxLength,
            style: text.bodyLarge,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: text.bodyLarge!.copyWith(color: c.muted),
              counterText: '',
              errorText: errorText,
              errorMaxLines: 3,
              errorStyle: text.bodySmall!.copyWith(color: c.danger),
              filled: true,
              fillColor: c.card,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              enabledBorder: border(c.line),
              focusedBorder: border(c.accent, 2),
              errorBorder: border(c.danger),
              focusedErrorBorder: border(c.danger, 2),
            ),
          ),
        ),
      ],
    );
  }
}
