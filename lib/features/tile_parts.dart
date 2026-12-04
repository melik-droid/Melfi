import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import 'wallet/wallet_ui.dart';

/// A tile's title in 13 px muted at the top-left, with [trailing] at the
/// right.
class TileHead extends StatelessWidget {
  const TileHead(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final trailing = this.trailing;
    final head = Semantics(
      header: true,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: walletText(context, 13, color: c.muted),
      ),
    );
    if (trailing == null) {
      return Align(alignment: AlignmentDirectional.centerStart, child: head);
    }
    // The trailing part, often an amount, keeps what it needs up to three
    // quarters of the row and sits at the right edge; the title takes the
    // rest. Its LayoutBuilder keeps a head with [trailing] out of a TilePair.
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(child: head),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.75),
            child: trailing,
          ),
        ],
      ),
    );
  }
}

/// A short accent link, 44 px tall to tap.
class TileLink extends StatelessWidget {
  const TileLink(this.label, {super.key, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
      child: Center(
        widthFactor: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: walletText(
              context,
              13,
              weight: FontWeight.w600,
              color: context.colors.accent,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A full-width button at the bottom of a tile.
class TileButton extends StatelessWidget {
  const TileButton(this.label, {super.key, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(12));
    return Pressable(
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: c.surface, borderRadius: radius),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: walletText(context, 14, weight: FontWeight.w600),
        ),
      ),
    );
  }
}
