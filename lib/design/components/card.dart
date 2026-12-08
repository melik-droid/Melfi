import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A bordered surface.
class MCard extends StatelessWidget {
  const MCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Instead of the card colour, for a surface that warns.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: color ?? c.card,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: c.line),
      ),
      // Clipped inside the border: a row that paints its own background must
      // not cover the rounded corners.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card - 1),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
