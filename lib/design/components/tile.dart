import 'package:material_ui/material_ui.dart';

import '../entrance.dart';
import '../tokens.dart';

enum TileKind {
  /// A white tile.
  plain,

  /// A grey tile that holds [InnerCard]s.
  tray,
}

const _tileShadow = [
  BoxShadow(color: Color(0x0D16171B), offset: Offset(0, 1), blurRadius: 2),
  BoxShadow(color: Color(0x0D16171B), offset: Offset(0, 8), blurRadius: 24),
];

const _innerShadow = [
  BoxShadow(color: Color(0x0F16171B), offset: Offset(0, 1), blurRadius: 2),
];

/// A bento tile. It never reacts to hover itself; only what is inside it
/// does.
class Tile extends StatelessWidget {
  const Tile({
    super.key,
    required this.child,
    this.kind = TileKind.plain,
    this.padding = const EdgeInsets.all(18),
    this.half = false,
    this.order,
  });

  final Widget child;
  final TileKind kind;
  final EdgeInsetsGeometry padding;

  /// Half a phone row wide: a slightly smaller radius.
  final bool half;

  /// Where the tile comes in the page's intro, top to bottom, left to right.
  final int? order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    final radius = BorderRadius.circular(half ? Radii.tileHalf : Radii.tile);
    final plain = kind == TileKind.plain;
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        color: plain ? c.card : c.tray,
        borderRadius: radius,
        boxShadow: plain && light ? _tileShadow : null,
        border: plain && !light ? Border.all(color: c.tileLine) : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Padding(padding: padding, child: child),
      ),
    );
    final order = this.order;
    return order == null ? tile : Enter(order: order, child: tile);
  }
}

/// A white card inside a tray tile.
class InnerCard extends StatelessWidget {
  const InnerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    final radius = BorderRadius.circular(Radii.inner);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.inner,
        borderRadius: radius,
        boxShadow: light ? _innerShadow : null,
        border: light ? null : Border.all(color: c.tileLine),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
