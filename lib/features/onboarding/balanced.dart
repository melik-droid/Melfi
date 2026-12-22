import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Centres its text, or begins at the [start], and makes it as narrow as it gets without another line, so
/// the lines are about as long as each other and no word is left alone.
class Balanced extends SingleChildRenderObjectWidget {
  const Balanced({super.key, this.start = false, required Text super.child});

  final bool start;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBalanced(start);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderBalanced).start = start;
}

class _RenderBalanced extends RenderShiftedBox {
  _RenderBalanced(this._start) : super(null);

  bool _start;
  set start(bool value) {
    if (value == _start) return;
    _start = value;
    markNeedsLayout();
  }

  /// What the text may take: the full width, or the narrowest that needs no
  /// more height.
  BoxConstraints _narrowed(BoxConstraints constraints) {
    final loose = constraints.loosen();
    if (!loose.hasBoundedWidth) return loose;
    final height = child!.getDryLayout(loose).height;
    var wide = loose.maxWidth;
    // Never so narrow that a word would be broken.
    var narrow = math.min(
      child!.getMinIntrinsicWidth(double.infinity).ceilToDouble(),
      wide,
    );
    while (wide - narrow > 1) {
      final middle = (narrow + wide) / 2;
      final size = child!.getDryLayout(loose.copyWith(maxWidth: middle));
      if (size.height > height) {
        narrow = middle;
      } else {
        wide = middle;
      }
    }
    return loose.copyWith(maxWidth: wide);
  }

  Size _sizeFor(BoxConstraints constraints, Size text) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : text.width,
      text.height,
    ),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _sizeFor(constraints, child!.getDryLayout(_narrowed(constraints)));

  @override
  void performLayout() {
    child!.layout(_narrowed(constraints), parentUsesSize: true);
    size = _sizeFor(constraints, child!.size);
    (child!.parentData! as BoxParentData).offset = Offset(
      _start ? 0 : (size.width - child!.size.width) / 2,
      0,
    );
  }
}
