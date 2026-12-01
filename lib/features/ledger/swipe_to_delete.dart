import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../wallet/wallet_ui.dart';

/// A row that a leftward swipe deletes: it follows the finger, and leaves when
/// let go past a third of its width or flicked.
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
  static const _share = 1 / 3;
  static const _flingVelocity = 500.0;
  static const _flingDistance = 24.0;

  /// How far the row is moved, in pixels; never to the right.
  late final AnimationController _slide = AnimationController.unbounded(
    vsync: this,
  );

  double _finger = 0;
  bool _past = false;

  /// The row is on its way out; further swipes wait.
  bool _busy = false;

  /// The system took the pointer away, which an accepted drag reports like a
  /// lift.
  bool _taken = false;

  double get _width => context.size!.width;

  void _start(DragStartDetails _) {
    if (_busy) return;
    _taken = false;
    _slide.stop();
    _finger = _slide.value;
    _past = -_finger > _width * _share;
  }

  void _update(DragUpdateDetails details) {
    if (_busy) return;
    _finger += details.primaryDelta!;
    _slide.value = math.min(0, _finger);
    final past = -_slide.value > _width * _share;
    // A bump where letting go starts to delete.
    if (past && !_past) Haptics.play(Haptic.grab);
    _past = past;
  }

  void _end(DragEndDetails details) {
    if (_busy) return;
    if (_taken) return _to(0);
    final velocity = details.primaryVelocity ?? 0;
    final travelled = -_slide.value;
    final flicked = velocity <= -_flingVelocity && travelled >= _flingDistance;
    // Past the line but flicked back means the finger changed its mind.
    if (flicked || (_past && velocity < _flingVelocity)) {
      unawaited(_delete());
    } else {
      _to(0);
    }
  }

  void _cancel() {
    if (!_busy) _to(0);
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
    _to(0);
  }

  @override
  void dispose() {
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
          const CustomSemanticsAction(label: 'Sil'): () => unawaited(_delete()),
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
                child: ColoredBox(color: c.card, child: widget.child),
                builder: (context, row) => Stack(
                  children: [
                    Positioned.fill(
                      // The strip shows only under a moved row.
                      child: _slide.value < 0
                          ? ExcludeSemantics(
                              child: ColoredBox(
                                color: c.dangerBar,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 22),
                                    child: Text(
                                      'Sil',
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
                            )
                          : const SizedBox.shrink(),
                    ),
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
