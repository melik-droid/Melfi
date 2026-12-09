import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

/// A row that a leftward swipe slides aside, uncovering a "Sil" strip. The row
/// stays there once let go past half of the strip; pressing the strip deletes.
class SwipeToDelete extends StatefulWidget {
  const SwipeToDelete({super.key, required this.child, required this.onDelete});

  final Widget child;

  /// Deletes the row's record. False brings the row back.
  final Future<bool> Function() onDelete;

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete>
    with SingleTickerProviderStateMixin {
  /// How wide the strip is, and so how far the row stays open.
  static const _reveal = 88.0;
  static const _flingVelocity = 500.0;

  /// How much of a finger's travel past the strip the row follows.
  static const _stretch = 0.25;

  /// How far the row is moved, in pixels; never to the right.
  late final AnimationController _slide = AnimationController.unbounded(
    vsync: this,
  );

  /// Where the finger would have the row, without the strip's resistance.
  double _finger = 0;
  bool _past = false;

  /// The row rests open.
  bool _open = false;

  /// The row is on its way out; further swipes wait.
  bool _busy = false;

  /// The system took the pointer away, which an accepted drag reports like a
  /// lift.
  bool _taken = false;

  double get _width => context.size!.width;

  static double _resisted(double finger) =>
      finger >= -_reveal ? finger : -_reveal + (finger + _reveal) * _stretch;

  static double _unresisted(double slide) =>
      slide >= -_reveal ? slide : -_reveal + (slide + _reveal) / _stretch;

  void _start(DragStartDetails _) {
    if (_busy) return;
    _taken = false;
    _slide.stop();
    _finger = _unresisted(_slide.value);
    _past = -_slide.value > _reveal / 2;
  }

  void _update(DragUpdateDetails details) {
    if (_busy) return;
    _finger = math.min(0, _finger + details.primaryDelta!);
    _slide.value = _resisted(_finger);
    final past = -_slide.value > _reveal / 2;
    // A bump where letting go leaves the strip open.
    if (past != _past) Haptics.play(Haptic.grab);
    _past = past;
  }

  void _end(DragEndDetails details) {
    if (_busy) return;
    if (_taken) return _settle(open: false);
    final velocity = details.primaryVelocity ?? 0;
    _settle(
      open: velocity <= -_flingVelocity
          ? true
          : velocity >= _flingVelocity
          ? false
          : _past,
    );
  }

  void _cancel() {
    if (!_busy) _settle(open: _open);
  }

  /// Rests the row open on the strip, or closed.
  void _settle({required bool open}) {
    if (open != _open) {
      _open = open;
      setState(() {});
      final router = GestureBinding.instance.pointerRouter;
      if (open) {
        router.addGlobalRoute(_onPointer);
      } else {
        router.removeGlobalRoute(_onPointer);
      }
    }
    _to(open ? -_reveal : 0);
  }

  /// A touch anywhere else puts the row back.
  void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent || _busy || !mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    if (!(Offset.zero & box.size).contains(box.globalToLocal(event.position))) {
      _settle(open: false);
    }
  }

  void _to(double target) {
    if (context.reduceMotion) {
      _slide.value = target;
    } else {
      _slide.animateTo(target, duration: Motion.fly, curve: Motion.fling);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    _busy = true;
    _to(-_width);
    final deleted = await widget.onDelete();
    if (!mounted || deleted) return;
    _busy = false;
    _settle(open: false);
  }

  @override
  void dispose() {
    if (_open) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    }
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Screen readers get a named action on the row. The drag itself stays
    // out of the semantics: its "scroll" would swipe the record away.
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: context.l10n.actionDelete): () =>
              unawaited(_delete()),
        },
        child: Listener(
          // Reaches here before the drag hears of it.
          onPointerCancel: (_) => _taken = true,
          child: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragStart: _start,
            onHorizontalDragUpdate: _update,
            onHorizontalDragEnd: _end,
            onHorizontalDragCancel: _cancel,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _slide,
                child: GestureDetector(
                  // An open row only closes; its own tap waits.
                  onTap: _open && !_busy ? () => _settle(open: false) : null,
                  child: AbsorbPointer(
                    absorbing: _open,
                    child: ColoredBox(color: c.card, child: widget.child),
                  ),
                ),
                builder: (context, row) => Stack(
                  children: [
                    // The strip shows only under a moved row.
                    if (_slide.value < 0) ...[
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: 0,
                        width: -_slide.value,
                        child: ColoredBox(color: c.dangerBar),
                      ),
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: 0,
                        width: _reveal,
                        child: ExcludeSemantics(
                          child: GestureDetector(
                            key: const Key('swipeDelete'),
                            behavior: HitTestBehavior.opaque,
                            onTap: _open ? () => unawaited(_delete()) : null,
                            child: Center(
                              child: Text(
                                context.l10n.actionDelete,
                                style: walletText(
                                  context,
                                  15,
                                  weight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    Transform.translate(
                      offset: Offset(_slide.value, 0),
                      child: row,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
