import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// One key of a shortcut, drawn as a small key top.
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {super.key, this.onAccent = false});

  final String label;

  /// Sits on an accent fill, such as the add button.
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = onAccent ? c.onAccent : c.muted;
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: onAccent ? c.onAccent.withValues(alpha: 0.16) : c.inner,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: onAccent ? c.onAccent.withValues(alpha: 0.32) : c.line,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontSize: 11,
          height: 1.2,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
    );
  }
}

/// The keys of one shortcut side by side, such as ⌘ and K.
class KeyCaps extends StatelessWidget {
  const KeyCaps(this.keys, {super.key, this.onAccent = false});

  final List<String> keys;
  final bool onAccent;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, k) in keys.indexed) ...[
          if (i > 0) const SizedBox(width: 3),
          KeyCap(k, onAccent: onAccent),
        ],
      ],
    ),
  );
}
