import 'package:material_ui/material_ui.dart';

import '../icons.dart';

/// Text for a keyboard key hint, e.g. "N", "G O" or "⌘K".
///
/// Geist has no "⌘" glyph, so that character is drawn with the Phosphor
/// command icon at the text's size and colour; the rest stays text.
class KeyLabel extends StatelessWidget {
  const KeyLabel(this.label, {super.key, required this.style});

  final String label;
  final TextStyle style;

  static const _command = '⌘';

  @override
  Widget build(BuildContext context) {
    if (!label.contains(_command)) {
      return Text(label, style: style, maxLines: 1, softWrap: false);
    }
    final size = style.fontSize ?? 12;
    final parts = label.split(_command);
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(
              Ph.command,
              size: size,
              color: style.color,
              semanticLabel: 'Command',
            ),
          ),
        );
      }
      if (parts[i].isNotEmpty) spans.add(TextSpan(text: parts[i]));
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: 1,
      softWrap: false,
    );
  }
}
