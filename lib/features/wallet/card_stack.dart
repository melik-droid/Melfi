import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import 'card_face.dart';

/// The wallet: cards stacked 68 px apart, or side by side once one is
/// selected. Side by side, it tracks the finger 1:1 and finishes with a
/// velocity-seeded spring, or moves with a sideways wheel or the arrow keys.
class CardStack extends StatefulWidget {
  const CardStack({
    super.key,
    required this.ids,
    required this.cards,
    required this.selectedId,
    required this.onSelect,
    this.markedId,
  });

  final List<String> ids;
  final List<CardFaceData> cards;
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  /// A card to outline while the deck stays a deck: the web layout shows its
  /// details beside the stack.
  final String? markedId;

  static const step = 68.0;
  static const rowStep = 322.0;
  static const duration = Duration(milliseconds: 420);

  @override
  State<CardStack> createState() => _CardStackState();
}

class _CardStackState extends State<CardStack> with TickerProviderStateMixin {
  static const _swipeSpring = SpringDescription(
    mass: 1,
    stiffness: 320,
    damping: 30,
  );
  static const _snapBackSpring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 32,
  );
  static const _selectSpring = SpringDescription(
    mass: 1,
    stiffness: 290,
    damping: 34,
  );

  final _focus = FocusNode(debugLabel: 'cardStack');

  /// `0` = stacked deck, `1` = horizontal carousel.
  late final AnimationController _modeController;

  /// Continuous card-index position in carousel mode (`0`..`n - 1`).
  late final AnimationController _posController;

  /// Current scaled horizontal pitch between cards in carousel mode.
  double _stepPx = CardStack.rowStep;

  /// Drag tracking state (1:1 track phase).
  double _raw = 0;
  double _dragStartPos = 0;
  bool _dragging = false;

  /// Velocity handed from a drag release into `didUpdateWidget` when the
  /// parent updates `selectedId`.
  double? _pendingVelocity;

  /// Event times of the drag's first and latest move, for a short flick the
  /// recognizer does not count as a fling.
  Duration? _startTime;
  Duration? _lastTime;
  Duration? _lastWheel;

  int get _selected =>
      widget.selectedId == null ? -1 : widget.ids.indexOf(widget.selectedId!);

  @override
  void initState() {
    super.initState();
    final sel = _selected;
    _modeController = AnimationController(
      vsync: this,
      value: sel >= 0 ? 1 : 0,
      duration: CardStack.duration,
    );
    _posController = AnimationController.unbounded(
      vsync: this,
      value: sel >= 0 ? sel.toDouble() : 0,
    )..addStatusListener(_onPosStatus);
  }

  void _onPosStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_dragging && _selected >= 0) {
      final target = _selected.toDouble();
      if (_posController.value != target) {
        _posController.value = target;
      }
    }
  }

  @override
  void didUpdateWidget(CardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSel = oldWidget.selectedId == null
        ? -1
        : oldWidget.ids.indexOf(oldWidget.selectedId!);
    final newSel = _selected;
    final reduce = context.reduceMotion;

    final maxPos = math.max(0, widget.ids.length - 1).toDouble();

    if (oldSel < 0 && newSel >= 0) {
      // Deck -> Carousel: anchor carousel at the tapped card so siblings fan
      // out symmetrically from the deck.
      _posController.stop();
      _posController.value = newSel.toDouble();
      _pendingVelocity = null;
      if (reduce) {
        _modeController.value = 1;
      } else {
        _modeController.forward();
      }
    } else if (oldSel >= 0 && newSel < 0) {
      // Carousel -> Deck: fold back along the exact path.
      _pendingVelocity = null;
      if (reduce) {
        _modeController.value = 0;
      } else {
        _modeController.reverse();
      }
    } else if (newSel >= 0 && oldSel != newSel) {
      // Card A -> Card B inside carousel.
      final vel = _pendingVelocity;
      _pendingVelocity = null;
      if (reduce) {
        _posController.stop();
        _posController.value = newSel.toDouble();
      } else {
        _springTo(
          newSel.toDouble(),
          spring: vel != null ? _swipeSpring : _selectSpring,
          velocity: vel ?? 0,
        );
      }
    } else if (_posController.value > maxPos && !_dragging) {
      _posController.value = maxPos;
    }
  }

  void _springTo(
    double target, {
    required SpringDescription spring,
    double velocity = 0,
  }) {
    final sim = SpringSimulation(
      spring,
      _posController.value,
      target,
      velocity.clamp(-12.0, 12.0),
    );
    _posController.animateWith(sim);
  }

  @override
  void dispose() {
    _posController.removeStatusListener(_onPosStatus);
    _posController.dispose();
    _modeController.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _step(int by, {double? releaseVelocity}) {
    final i = _selected;
    if (i < 0 || by == 0) return;
    final next = (i + by).clamp(0, widget.ids.length - 1);
    if (next != i) {
      _pendingVelocity = releaseVelocity;
      Haptics.play(Haptic.select);
      widget.onSelect(widget.ids[next]);
    } else if (releaseVelocity != null) {
      _snapBack(releaseVelocity);
    }
  }

  void _snapBack(double velocity) {
    final target = _selected.toDouble();
    if (context.reduceMotion) {
      _posController.value = target;
    } else {
      _springTo(target, spring: _snapBackSpring, velocity: velocity);
    }
  }

  double _rubberBand(double rawPos) {
    final maxPos = math.max(0, widget.ids.length - 1).toDouble();
    if (rawPos < 0) return rawPos * 0.35;
    if (rawPos > maxPos) return maxPos + (rawPos - maxPos) * 0.35;
    return rawPos;
  }

  void _dragStart(DragStartDetails d) {
    _posController.stop();
    _dragging = true;
    _raw = 0;
    _dragStartPos = _posController.value;
    _startTime = d.sourceTimeStamp;
    _lastTime = null;
  }

  void _dragUpdate(DragUpdateDetails d) {
    _raw += d.delta.dx;
    _lastTime = d.sourceTimeStamp;
    final rawPos = _dragStartPos - _raw / _stepPx;
    _posController.value = _rubberBand(rawPos);
  }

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
    final velIndex = -v / _stepPx;
    _dragging = false;
    _raw = 0;
    if (by != 0) {
      _step(by, releaseVelocity: velIndex);
    } else {
      _snapBack(velIndex);
    }
  }

  void _dragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _raw = 0;
    _snapBack(0);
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
    final reduce = context.reduceMotion;

    return LayoutBuilder(
      builder: (context, box) {
        final w = math.min(box.maxWidth, CardFace.designSize.width);
        final k = w / CardFace.designSize.width;
        final h = w * CardFace.designSize.height / CardFace.designSize.width;
        final left0 = (box.maxWidth - w) / 2;
        _stepPx = CardStack.rowStep * k;
        final stackHeight = (n - 1) * CardStack.step + h;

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
              onHorizontalDragCancel: sel < 0 ? null : _dragCancel,
              child: AnimatedBuilder(
                animation: Listenable.merge([_modeController, _posController]),
                builder: (context, _) {
                  final modeT = reduce
                      ? (sel >= 0 ? 1.0 : 0.0)
                      : Motion.curve.transform(_modeController.value);
                  final pos = reduce && sel >= 0
                      ? sel.toDouble()
                      : _posController.value;
                  final height = lerpDouble(stackHeight, h, modeT)!;

                  // Later cards lie on top in the deck; in the carousel, the
                  // card nearest center sits on top even mid-drag.
                  final order = List<int>.generate(n, (i) => i);
                  if (modeT > 0.05) {
                    order.sort((a, b) {
                      final da = (a - pos).abs();
                      final db = (b - pos).abs();
                      return db.compareTo(da);
                    });
                  }

                  Widget positioned(int i) {
                    final id = widget.ids[i];
                    final on = i == sel;
                    final signed = i - pos;
                    final dist = signed.abs().clamp(0.0, 1.0);

                    final rowLeft = left0 + signed * _stepPx;
                    final left = lerpDouble(left0, rowLeft, modeT)!;
                    final top = lerpDouble(i * CardStack.step, 0.0, modeT)!;

                    final rowScale = lerpDouble(0.93, 0.86, dist)!;
                    final scale = lerpDouble(1.0, rowScale, modeT)!;

                    final rowOpacity = lerpDouble(1.0, 0.84, dist)!;
                    final opacity = lerpDouble(1.0, rowOpacity, modeT)!;

                    final rowElevation = lerpDouble(1.18, 0.35, dist)!;
                    final elevation = lerpDouble(0.95, rowElevation, modeT)!;

                    // Subtle 3D turn on off-center cards; centered card stays
                    // completely flat and sharp.
                    final yaw = reduce
                        ? 0.0
                        : -signed.clamp(-1.0, 1.0) * 0.055 * modeT;

                    final transform = Matrix4.identity()
                      ..setEntry(3, 2, 0.0008)
                      ..rotateY(yaw)
                      ..scaleByDouble(scale, scale, 1.0, 1.0);

                    return Positioned(
                      key: Key('card-$id'),
                      left: left,
                      top: top,
                      width: w,
                      height: h,
                      child: Transform(
                        alignment: Alignment.center,
                        transform: transform,
                        child: Opacity(
                          opacity: opacity,
                          child: Pressable(
                            borderRadius: BorderRadius.circular(Radii.hero),
                            onTap: () {
                              _focus.requestFocus();
                              Haptics.play(Haptic.select);
                              widget.onSelect(on ? null : id);
                            },
                            child: _Marked(
                              marked: id == widget.markedId,
                              child: CardFace(
                                data: widget.cards[i],
                                width: w,
                                elevation: elevation,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  return SizedBox(
                    height: height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [for (final i in order) positioned(i)],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Draws the accent outline of the marked card over its face.
class _Marked extends StatelessWidget {
  const _Marked({required this.marked, required this.child});

  final bool marked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!marked) return child;
    return Semantics(
      selected: true,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.hero),
          border: Border.all(color: context.colors.accent, width: 3),
        ),
        child: child,
      ),
    );
  }
}
