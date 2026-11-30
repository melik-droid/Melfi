import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import 'card_face.dart';

/// The wallet: cards stacked 68 px apart, or side by side once one is
/// selected. Side by side, it moves with a drag, a sideways wheel or the arrow
/// keys.
class CardStack extends StatefulWidget {
  const CardStack({
    super.key,
    required this.ids,
    required this.cards,
    required this.selectedId,
    required this.onSelect,
  });

  final List<String> ids;
  final List<CardFaceData> cards;
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  static const step = 68.0;
  static const rowStep = 322.0;
  static const duration = Duration(milliseconds: 420);

  @override
  State<CardStack> createState() => _CardStackState();
}

class _CardStackState extends State<CardStack> {
  final _focus = FocusNode(debugLabel: 'cardStack');

  /// The drag so far, before edge resistance.
  double _raw = 0;
  bool _dragging = false;

  /// Event times of the drag's first and latest move, for a short flick the
  /// recognizer does not count as a fling.
  Duration? _startTime;
  Duration? _lastTime;
  Duration? _lastWheel;

  int get _selected =>
      widget.selectedId == null ? -1 : widget.ids.indexOf(widget.selectedId!);

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _step(int by) {
    final i = _selected;
    if (i < 0 || by == 0) return;
    final next = (i + by).clamp(0, widget.ids.length - 1);
    if (next != i) widget.onSelect(widget.ids[next]);
  }

  double get _dx {
    final i = _selected;
    final atEdge =
        (i == 0 && _raw > 0) || (i == widget.ids.length - 1 && _raw < 0);
    return atEdge ? _raw * 0.35 : _raw;
  }

  void _dragStart(DragStartDetails d) => setState(() {
    _dragging = true;
    _raw = 0;
    _startTime = d.sourceTimeStamp;
    _lastTime = null;
  });

  void _dragUpdate(DragUpdateDetails d) => setState(() {
    _raw += d.delta.dx;
    _lastTime = d.sourceTimeStamp;
  });

  /// The faster of the recognizer's velocity and the drag's average speed,
  /// in px/s.
  double _velocity(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond.dx;
    final start = _startTime, last = _lastTime;
    if (start == null || last == null || last <= start) return v;
    final average = _raw / (last - start).inMicroseconds * 1e6;
    return average.abs() > v.abs() ? average : v;
  }

  void _dragEnd(DragEndDetails d) {
    final v = _velocity(d);
    final by = _raw < -60 || v <= -400
        ? 1
        : _raw > 60 || v >= 400
        ? -1
        : 0;
    setState(() {
      _dragging = false;
      _raw = 0;
    });
    _step(by);
  }

  void _signal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || _selected < 0) return;
    final d = e.scrollDelta;
    if (d.dx.abs() < 24 || d.dx.abs() <= d.dy.abs()) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      final last = _lastWheel;
      if (last != null &&
          e.timeStamp - last < const Duration(milliseconds: 450)) {
        return;
      }
      _lastWheel = e.timeStamp;
      _step(d.dx > 0 ? 1 : -1);
    });
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (_selected < 0 || e is KeyUpEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
      _step(1);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _step(-1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final sel = _selected;
    final n = widget.ids.length;
    final instant = _dragging || context.reduceMotion;
    final duration = instant ? Duration.zero : CardStack.duration;

    return LayoutBuilder(
      builder: (context, box) {
        final w = math.min(box.maxWidth, CardFace.designSize.width);
        final k = w / CardFace.designSize.width;
        final h = w * CardFace.designSize.height / CardFace.designSize.width;
        final left0 = (box.maxWidth - w) / 2;
        final height = sel < 0 ? (n - 1) * CardStack.step + h : h;

        Widget positioned(int i) {
          final id = widget.ids[i];
          final on = i == sel;
          return AnimatedPositioned(
            key: Key('card-$id'),
            duration: duration,
            curve: Motion.curve,
            left: sel < 0
                ? left0
                : left0 + (i - sel) * CardStack.rowStep * k + _dx,
            top: sel < 0 ? i * CardStack.step : 0,
            width: w,
            height: h,
            child: AnimatedScale(
              duration: duration,
              curve: Motion.curve,
              scale: sel < 0 ? 1 : (on ? 0.93 : 0.86),
              child: Pressable(
                borderRadius: BorderRadius.circular(Radii.hero),
                onTap: () {
                  _focus.requestFocus();
                  widget.onSelect(on ? null : id);
                },
                child: CardFace(data: widget.cards[i], width: w),
              ),
            ),
          );
        }

        // Later cards lie on top in the stack; the selected one on top in the
        // row.
        final order = [
          for (var i = 0; i < n; i++)
            if (i != sel) i,
          if (sel >= 0) sel,
        ];

        return Focus(
          focusNode: _focus,
          onKeyEvent: _key,
          child: Listener(
            onPointerSignal: _signal,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: sel < 0 ? null : _dragStart,
              onHorizontalDragUpdate: sel < 0 ? null : _dragUpdate,
              onHorizontalDragEnd: sel < 0 ? null : _dragEnd,
              onHorizontalDragCancel: sel < 0
                  ? null
                  : () => setState(() {
                      _dragging = false;
                      _raw = 0;
                    }),
              child: AnimatedContainer(
                duration: context.reduceMotion
                    ? Duration.zero
                    : CardStack.duration,
                curve: Motion.curve,
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [for (final i in order) positioned(i)],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
