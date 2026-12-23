import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../tokens.dart';
import 'pressable.dart';

enum MButtonKind { primary, outline, soft, danger, ghost }

class MButton extends StatelessWidget {
  const MButton({
    super.key,
    required this.label,
    this.onPressed,
    this.kind = MButtonKind.primary,
    this.icon,
    this.expand = true,
    this.wrap = false,
    this.haptic,
  });

  final String label;
  final VoidCallback? onPressed;
  final MButtonKind kind;
  final IconData? icon;

  /// Fill the available width.
  final bool expand;

  /// Let a long label take more lines instead of cutting it, where every word
  /// of it counts.
  final bool wrap;

  /// See [Pressable.haptic].
  final Haptic? haptic;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, foreground) = switch (kind) {
      MButtonKind.primary => (c.accent, c.onAccent),
      MButtonKind.outline => (c.card, c.text),
      MButtonKind.soft => (c.surface, c.text),
      MButtonKind.danger => (c.dangerSoft, c.danger),
      MButtonKind.ghost => (Colors.transparent, c.accent),
    };
    const radius = BorderRadius.all(Radius.circular(Radii.button));
    final primary = kind == MButtonKind.primary;

    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Pressable(
        onTap: onPressed,
        haptic: haptic,
        borderRadius: radius,
        child: Container(
          constraints: BoxConstraints(minHeight: primary ? 50 : 46),
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: radius,
            border: kind == MButtonKind.outline
                ? Border.all(color: c.line)
                : null,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: wrap ? null : 1,
                  overflow: wrap ? null : TextOverflow.ellipsis,
                  textAlign: wrap ? TextAlign.center : null,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: foreground,
                    fontSize: 15,
                    fontWeight: primary ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A square 44×44 button with only an icon; [label] names it for screen readers.
class MIconButton extends StatelessWidget {
  const MIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.bordered = true,
    this.haptic,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool bordered;

  /// See [Pressable.haptic].
  final Haptic? haptic;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(Radii.field));

    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Pressable(
        onTap: onPressed,
        haptic: haptic,
        semanticLabel: label,
        borderRadius: radius,
        child: Container(
          width: 44,
          height: 44,
          decoration: bordered
              ? BoxDecoration(
                  color: c.card,
                  borderRadius: radius,
                  border: Border.all(color: c.line),
                )
              : null,
          child: Icon(icon, size: 20, color: c.text),
        ),
      ),
    );
  }
}
