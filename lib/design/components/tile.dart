import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../entrance.dart';
import '../tokens.dart';

enum TileKind {
  /// A white tile.
  plain,

  /// A grey tile that holds [InnerCard]s.
  tray,

  /// A soft accent strip: what waits for the user.
  accent,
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
        color: switch (kind) {
          TileKind.plain => c.card,
          TileKind.tray => c.tray,
          TileKind.accent => c.accentSoft,
        },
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
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Instead of the inner colour, for a card that warns.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    final radius = BorderRadius.circular(Radii.inner);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? c.inner,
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

/// Two half tiles side by side, as tall as the taller. With one side missing,
/// the other takes the row.
class TilePair extends StatelessWidget {
  const TilePair({super.key, required this.start, required this.end});

  final Widget? start;
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final start = this.start;
    final end = this.end;
    if (start == null || end == null) return start ?? end ?? const SizedBox();
    return _EqualRow(
      gap: Gaps.tile(context),
      textDirection: Directionality.of(context),
      children: [start, end],
    );
  }
}

/// Lays out its children in equal widths, then again at the tallest one's
/// height. Unlike `IntrinsicHeight`, a child may use a `LayoutBuilder`.
class _EqualRow extends MultiChildRenderObjectWidget {
  const _EqualRow({
    required this.gap,
    required this.textDirection,
    required super.children,
  });

  final double gap;
  final TextDirection textDirection;

  @override
  _RenderEqualRow createRenderObject(BuildContext context) =>
      _RenderEqualRow(gap, textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderEqualRow row) => row
    ..gap = gap
    ..textDirection = textDirection;
}

class _EqualRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualRowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualRowData> {
  _RenderEqualRow(this._gap, this._textDirection);

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualRowData) child.parentData = _EqualRowData();
  }

  List<RenderBox> get _children {
    final list = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      list.add(child);
      child = childAfter(child);
    }
    return list;
  }

  double _cell(double width) =>
      math.max(0, (width - _gap * (childCount - 1)) / childCount);

  @override
  double computeMinIntrinsicHeight(double width) => _children.fold(
    0.0,
    (h, c) => math.max(h, c.getMinIntrinsicHeight(_cell(width))),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _children.fold(
    0.0,
    (h, c) => math.max(h, c.getMaxIntrinsicHeight(_cell(width))),
  );

  // The cells are equal: each is as wide as the widest needs.
  @override
  double computeMinIntrinsicWidth(double height) =>
      _children.fold(
            0.0,
            (w, c) => math.max(w, c.getMinIntrinsicWidth(height)),
          ) *
          childCount +
      _gap * math.max(0, childCount - 1);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _children.fold(
            0.0,
            (w, c) => math.max(w, c.getMaxIntrinsicWidth(height)),
          ) *
          childCount +
      _gap * math.max(0, childCount - 1);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final cell = _cell(constraints.maxWidth);
    final height = _children.fold(
      0.0,
      (h, c) => math.max(
        h,
        c.getDryLayout(BoxConstraints.tightFor(width: cell)).height,
      ),
    );
    return constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final cell = _cell(width);
    final children = _children;
    var height = 0.0;
    for (final c in children) {
      c.layout(BoxConstraints.tightFor(width: cell), parentUsesSize: true);
      height = math.max(height, c.size.height);
    }
    height = constraints.constrainHeight(height);
    for (final (i, c) in children.indexed) {
      // At least the shared height, but not tight: a tight child would stop
      // its own later growth from reaching the pair.
      c.layout(
        BoxConstraints(minWidth: cell, maxWidth: cell, minHeight: height),
        parentUsesSize: true,
      );
      final slot = _textDirection == TextDirection.ltr
          ? i
          : children.length - 1 - i;
      (c.parentData! as _EqualRowData).offset = Offset(slot * (cell + _gap), 0);
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
