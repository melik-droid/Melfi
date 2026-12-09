import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import 'card_face.dart';
import 'card_stack_math.dart';
import 'card_stack_reorder.dart';
import 'top_pull.dart';
import '../../l10n/l10n.dart';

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
    this.onReorder,
  });

  final List<String> ids;
  final List<CardFaceData> cards;
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  /// A card to outline while the deck stays a deck: the web layout shows its
  /// details beside the stack.
  final String? markedId;

  /// Called with the new order of [ids] when a card was held and moved. Null
  /// turns reordering off.
  final ValueChanged<List<String>>? onReorder;

  static const step = 68.0;
  static const rowStep = 322.0;

  @override
  State<CardStack> createState() => _CardStackState();
}

class _CardStackState extends State<CardStack> with TickerProviderStateMixin {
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

  /// The selection that is about to change comes from a finger letting go, so
  /// the cards settle like something released, not like a tap.
  bool _released = false;

  /// A finger stopped the cards while they were settling; when it lets go
  /// without dragging they finish settling.
  bool _caught = false;

  /// The card the position is nearest to, to tick each time it changes.
  int _lastRound = 0;

  /// The mode controller is held by a finger or running out a release, so it
  /// is read as it is, not through the fold curve.
  bool _driven = false;

  /// A finger is down in a pull.
  bool _pulling = false;

  /// The pull ends by closing the row: the selection is about to be cleared.
  bool _returning = false;

  /// A finger stopped the mode while it was running out a release.
  bool _caughtMode = false;

  /// The card held to move it, and the clock that scrolls the page while it
  /// is held near an edge.
  late final CardHold _hold;
  late final Ticker _scrollTicker;
  double _fingerY = 0;

  /// How far the stack is pulled apart: 0 stacked, 1 open. It rests at either
  /// end. A finger is down in that pull; one stopped it while it settled.
  late final AnimationController _spreadController;
  bool _spreading = false;
  bool _caughtSpread = false;

  /// The stack rests open (or is settling to it).
  bool _open = false;

  /// Where the pull stands before the rubber band, and which side of the
  /// middle it is on: crossing the middle is where the stack changes its mind.
  double _spreadRaw = 0;
  bool _spreadUpper = false;
  double _spreadSpan = 163;

  /// The top edge of every card as last drawn, for picking one up.
  List<double> _tops = const [];

  /// How far the open row had already gone back when the pull began, 0 to 1.
  double _pullBase = 0;

  /// Pixels the finger has pulled down in this pull, and how many make the
  /// whole way back to the stack.
  double _pullDy = 0;
  double _pullSpan = 150;
  double _pullFrom = 0;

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
      duration: Motion.fold,
    );
    _posController = AnimationController.unbounded(
      vsync: this,
      value: sel >= 0 ? sel.toDouble() : 0,
    )..addStatusListener(_onPosStatus);
    _spreadController = AnimationController.unbounded(vsync: this, value: 0);
    _hold = CardHold(
      vsync: this,
      onDrop: (order) => widget.onReorder?.call(order),
      reduceMotion: () => context.reduceMotion,
    );
    _scrollTicker = createTicker(_autoScroll);
    _lastRound = _posController.value.round();
    _posController.addListener(_onPos);
    _modeController.addStatusListener(_onModeStatus);
  }

  void _onModeStatus(AnimationStatus status) {
    final rest =
        status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed;
    if (rest && !_pulling) _driven = false;
  }

  /// A tick for every card the position passes, whether a finger or the
  /// settling moves it.
  void _onPos() {
    final round = _posController.value.round();
    if (round == _lastRound) return;
    _lastRound = round;
    if (_selected >= 0) Haptics.play(Haptic.select);
  }

  /// Puts the position on [target] without a tick: the cards were not passed,
  /// the row was laid out around them.
  void _place(double target) {
    _lastRound = target.round();
    _posController.value = target;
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
    if (!listEquals(oldWidget.ids, widget.ids) || widget.onReorder == null) {
      // A card held while the deck changes is let go where it was drawn.
      if (_hold.active) {
        _hold.cancel();
        _scrollTicker.stop();
      }
      _hold.arrived(widget.ids);
    }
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
      _place(newSel.toDouble());
      _released = false;
      _driven = false;
      _spreadSettle(false);
      if (reduce) {
        _modeController.value = 1;
      } else {
        _modeController.forward();
      }
    } else if (oldSel >= 0 && newSel < 0) {
      // Carousel -> Deck: fold back along the exact path.
      _released = false;
      final returning = _returning;
      _returning = false;
      if (reduce) {
        _modeController.value = 0;
      } else if (returning) {
        // A pull let go of: it finishes like anything released.
        _driven = true;
        _settleMode(0);
      } else {
        _driven = false;
        _modeController.reverse();
      }
    } else if (newSel >= 0 && oldSel != newSel) {
      // Card A -> Card B inside carousel.
      final released = _released;
      _released = false;
      if (reduce) {
        _posController.stop();
        _posController.value = newSel.toDouble();
      } else if (released) {
        _settle(newSel.toDouble());
      } else {
        _posController.animateTo(
          newSel.toDouble(),
          duration: Motion.fold,
          curve: Motion.ui,
        );
      }
    } else if (_posController.value > maxPos && !_dragging) {
      _place(maxPos);
    }
  }

  /// Where a released finger leaves the cards: they go to [target] over the
  /// shared release values.
  void _settle(double target) {
    if (context.reduceMotion) {
      _posController.value = target;
    } else {
      _posController.animateTo(
        target,
        duration: Motion.fly,
        curve: Motion.fling,
      );
    }
  }

  @override
  void dispose() {
    _posController.removeStatusListener(_onPosStatus);
    _posController.removeListener(_onPos);
    _modeController.removeStatusListener(_onModeStatus);
    _posController.dispose();
    _modeController.dispose();
    _spreadController.dispose();
    _scrollTicker.dispose();
    _hold.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _step(int by) {
    final i = _selected;
    if (i < 0 || by == 0) return;
    final next = (i + by).clamp(0, widget.ids.length - 1);
    if (next != i) widget.onSelect(widget.ids[next]);
  }

  /// A finger touching the cards while they settle stops them where they are.
  /// What a screen reader can do to move a card without holding it.
  Map<CustomSemanticsAction, VoidCallback> _moveActions(
    List<String> shown,
    String id,
    String name,
  ) {
    if (!_canReorder) return const {};
    final slot = shown.indexOf(id);
    void move(int by) {
      final next = List.of(shown)
        ..removeAt(slot)
        ..insert(slot + by, id);
      widget.onReorder!(next);
      SemanticsService.sendAnnouncement(
        View.of(context),
        context.l10n.cardMovedTo(name, '${slot + by + 1}'),
        TextDirection.ltr,
      );
    }

    return {
      if (slot > 0)
        CustomSemanticsAction(label: context.l10n.cardMoveUp): () => move(-1),
      if (slot < shown.length - 1)
        CustomSemanticsAction(label: context.l10n.cardMoveDown): () => move(1),
    };
  }

  /// Whether a held card can be moved: a deck of two or more cards, closed.
  bool get _canReorder =>
      widget.onReorder != null && widget.ids.length >= 2 && _selected < 0;

  double _localY(double globalY) => (context.findRenderObject()! as RenderBox)
      .globalToLocal(Offset(0, globalY))
      .dy;

  void _holdStart(double localY, double globalY) {
    if (!_canReorder) return;
    final shown = _hold.layout(widget.ids);
    if (_tops.length != shown.length) return;
    // The card on top where the finger is: the last one that starts above it.
    final i = _tops
        .lastIndexWhere((top) => top <= localY)
        .clamp(0, shown.length - 1);
    _fingerY = globalY;
    _hold.begin(shown[i], List.of(shown), localY: localY, tops: _tops);
    _scrollTicker.start();
  }

  void _holdMove(double globalY) {
    _fingerY = globalY;
    _hold.move(_localY(globalY));
  }

  void _holdEnd() {
    _scrollTicker.stop();
    _hold.drop();
  }

  /// While a card is held within a thumb's width of the page's top or bottom
  /// edge, the page scrolls toward it.
  void _autoScroll(Duration _) {
    if (!_hold.dragging) return;
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;
    final view = scrollable.context.findRenderObject()! as RenderBox;
    final top = view.localToGlobal(Offset.zero).dy;
    final bottom = top + view.size.height;
    const edge = 56.0;
    var by = 0.0;
    if (_fingerY < top + edge) {
      by = -(top + edge - _fingerY) / edge * 12;
    } else if (_fingerY > bottom - edge) {
      by = (_fingerY - (bottom - edge)) / edge * 12;
    }
    if (by == 0) return;
    final position = scrollable.position;
    final to = (position.pixels + by).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to == position.pixels) return;
    position.jumpTo(to);
    _hold.move(_localY(_fingerY));
  }

  void _catch(PointerDownEvent _) {
    if (_dragging || _pulling || _spreading || _hold.active) return;
    if (_spreadController.isAnimating) {
      _spreadController.stop();
      _caughtSpread = true;
    }
    if (_driven && _modeController.isAnimating) {
      _modeController.stop();
      _caughtMode = true;
    }
    if (_selected >= 0 && _posController.isAnimating) {
      _posController.stop();
      _caught = true;
    }
  }

  void _letGo(PointerEvent _) {
    if (_caughtSpread) {
      _caughtSpread = false;
      if (!_spreading) _spreadSettle(_open);
    }
    if (_caughtMode) {
      _caughtMode = false;
      if (!_pulling) _settleMode(_selected >= 0 ? 1 : 0);
    }
    if (_caught) {
      _caught = false;
      if (!_dragging) _settle(_selected.toDouble());
    }
  }

  /// How far the deck has opened into a row: the controller through the
  /// shared curve, mirrored when it closes.
  double get _modeT => _driven
      ? _modeController.value
      : _modeController.status == AnimationStatus.reverse
      ? Motion.ui.flipped.transform(_modeController.value)
      : Motion.ui.transform(_modeController.value);

  /// Where a released pull leaves the row: open ([target] 1) or the stack (0).
  void _settleMode(double target) {
    if (context.reduceMotion) {
      _modeController.value = target;
    } else {
      _modeController.animateTo(
        target,
        duration: Motion.fly,
        curve: Motion.fling,
      );
    }
  }

  /// Where a released stack rests: [open], or stacked. It settles over the
  /// release values.
  void _spreadSettle(bool open) {
    _open = open;
    final target = open ? 1.0 : 0.0;
    if (context.reduceMotion) {
      _spreadController.value = target;
    } else if (_spreadController.value != target) {
      _spreadController.animateTo(
        target,
        duration: Motion.fly,
        curve: Motion.fling,
      );
    }
  }

  void _pullStart(DragStartDetails _) {
    if (_selected < 0) {
      // Beside the details the deck stays shut, and one card has nothing to
      // pull apart.
      if (widget.markedId != null || widget.ids.length < 2) return;
      _spreadController.stop();
      _caughtSpread = false;
      _spreading = true;
      _spreadRaw = _spreadController.value.clamp(0.0, 1.0);
      _spreadUpper = _spreadRaw > 0.5;
      _pullDy = 0;
      _pullFrom = _spreadRaw;
      return;
    }
    _modeController.stop();
    _caughtMode = false;
    _driven = true;
    _pulling = true;
    _returning = false;
    _pullBase = 1 - _modeController.value;
    _pullDy = 0;
  }

  void _pullUpdate(DragUpdateDetails d) {
    if (_spreading) {
      _pullDy += d.delta.dy;
      _spreadRaw = _pullFrom + _pullDy / _spreadSpan;
      _spreadController.value = CardStackMath.spreadProgress(_spreadRaw);
      // The tick sits exactly where letting go would change its mind.
      final upper = _spreadRaw > 0.5;
      if (upper != _spreadUpper) {
        _spreadUpper = upper;
        Haptics.play(Haptic.select);
      }
      return;
    }
    if (!_pulling) return;
    _pullDy += d.delta.dy;
    final progress = (_pullBase + _pullDy / _pullSpan).clamp(0.0, 1.0);
    _modeController.value = 1 - progress;
  }

  void _pullEnd(DragEndDetails d) {
    if (_spreading) {
      _spreading = false;
      _spreadSettle(CardStackMath.opens(_spreadRaw, d.primaryVelocity ?? 0));
      return;
    }
    if (!_pulling) return;
    _pulling = false;
    final progress = 1 - _modeController.value;
    if (CardStackMath.returns(progress, d.primaryVelocity ?? 0)) {
      _returning = true;
      widget.onSelect(null);
      // If the parent kept the card, the row opens again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_returning) return;
        _returning = false;
        _settleMode(_selected >= 0 ? 1 : 0);
      });
    } else {
      _settleMode(1);
    }
  }

  void _pullCancel() {
    if (_spreading) {
      _spreading = false;
      _spreadSettle(_open);
      return;
    }
    if (!_pulling) return;
    _pulling = false;
    _settleMode(1);
  }

  double _rubberBand(double rawPos) {
    final maxPos = math.max(0, widget.ids.length - 1).toDouble();
    if (rawPos < 0) return rawPos * 0.35;
    if (rawPos > maxPos) return maxPos + (rawPos - maxPos) * 0.35;
    return rawPos;
  }

  void _dragStart(DragStartDetails d) {
    _posController.stop();
    _caught = false;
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
    final target = CardStackMath.flingTarget(
      selected: _selected,
      dragPx: _raw,
      velocityPx: _velocity(d),
      stepPx: _stepPx,
      count: widget.ids.length,
    );
    _dragging = false;
    _raw = 0;
    if (target != _selected) {
      _released = true;
      widget.onSelect(widget.ids[target]);
    } else {
      _settle(_selected.toDouble());
    }
  }

  void _dragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _raw = 0;
    _settle(_selected.toDouble());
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
        _pullSpan = h * 0.6;
        _spreadSpan = CardStackMath.spreadSpan(h);
        // The recognizers must feel the page's own touch slop, or the page's
        // scrolling gets there first.
        final settings = MediaQuery.maybeGestureSettingsOf(context);

        return Focus(
          focusNode: _focus,
          onKeyEvent: _key,
          child: Listener(
            onPointerDown: _catch,
            onPointerUp: _letGo,
            onPointerCancel: _letGo,
            onPointerSignal: _signal,
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: {
                if (sel >= 0)
                  HorizontalDragGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        HorizontalDragGestureRecognizer
                      >(
                        HorizontalDragGestureRecognizer.new,
                        (r) => r
                          ..gestureSettings = settings
                          ..onStart = _dragStart
                          ..onUpdate = _dragUpdate
                          ..onEnd = _dragEnd
                          ..onCancel = _dragCancel,
                      ),
                TopPullRecognizer:
                    GestureRecognizerFactoryWithHandlers<TopPullRecognizer>(
                      () => TopPullRecognizer(
                        atTop: () => pageAtTop(context),
                        // An open stack closes with an upward drag once the
                        // page has nothing left to scroll that way.
                        up: () => _open && pageAtBottom(context),
                        supportedDevices: _fingers,
                      ),
                      (r) => r
                        ..gestureSettings = settings
                        ..onStart = _pullStart
                        ..onUpdate = _pullUpdate
                        ..onEnd = _pullEnd
                        ..onCancel = _pullCancel,
                    ),
                if (_canReorder) ...{
                  // A finger holds; a mouse needs no waiting.
                  LongPressGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        LongPressGestureRecognizer
                      >(
                        () => LongPressGestureRecognizer(
                          supportedDevices: _fingers,
                        ),
                        (r) => r
                          ..gestureSettings = settings
                          ..onLongPressStart = ((d) => _holdStart(
                            d.localPosition.dy,
                            d.globalPosition.dy,
                          ))
                          ..onLongPressMoveUpdate = ((d) =>
                              _holdMove(d.globalPosition.dy))
                          ..onLongPressEnd = ((_) => _holdEnd())
                          ..onLongPressCancel = _holdEnd,
                      ),
                  _MouseReorder:
                      GestureRecognizerFactoryWithHandlers<_MouseReorder>(
                        _MouseReorder.new,
                        (r) => r
                          ..gestureSettings = settings
                          ..onStart = ((d) => _holdStart(
                            d.localPosition.dy,
                            d.globalPosition.dy,
                          ))
                          ..onUpdate = ((d) => _holdMove(d.globalPosition.dy))
                          ..onEnd = ((_) => _holdEnd())
                          ..onCancel = _holdEnd,
                      ),
                },
              },
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _modeController,
                  _posController,
                  _spreadController,
                  _hold,
                ]),
                builder: (context, _) {
                  final modeT = reduce && !_driven
                      ? (sel >= 0 ? 1.0 : 0.0)
                      : _modeT;
                  final pos = reduce && sel >= 0
                      ? sel.toDouble()
                      : _posController.value;
                  // Where each card's top edge lies: stacked, or pulled apart.
                  final tops = CardStackMath.deckTops(
                    n,
                    h,
                    _spreadController.value,
                  );
                  _tops = tops;
                  final height = lerpDouble(tops.last + h, h, modeT)!;

                  // Later cards lie on top in the deck; in the carousel, the
                  // card nearest center sits on top even mid-drag.
                  final shown = _hold.layout(widget.ids);
                  final order = List<int>.generate(n, (i) => i);
                  // The row's order only once the cards no longer overlap: switched
                  // earlier, a card jumps through another on its way.
                  if (modeT > 0.97) {
                    order.sort((a, b) {
                      final da = (a - pos).abs();
                      final db = (b - pos).abs();
                      return db.compareTo(da);
                    });
                  } else {
                    // In the deck the lower slot lies under, the held card on
                    // top of all.
                    int slot(int i) => widget.ids[i] == _hold.id
                        ? n
                        : shown.indexOf(widget.ids[i]);
                    order.sort((a, b) => slot(a).compareTo(slot(b)));
                  }

                  Widget positioned(int i) {
                    final id = widget.ids[i];
                    final on = i == sel;
                    final signed = i - pos;
                    final dist = signed.abs().clamp(0.0, 1.0);

                    final rowLeft = left0 + signed * _stepPx;
                    final left = lerpDouble(left0, rowLeft, modeT)!;
                    final deckTop = _hold.active
                        ? _hold.topOf(id)
                        : tops[shown.indexOf(id)];
                    final top = lerpDouble(deckTop, 0.0, modeT)!;
                    // The held card rises: bigger, with a deeper shadow.
                    final lifted = id == _hold.id ? _hold.lifted : 0.0;

                    final rowScale = lerpDouble(0.93, 0.86, dist)!;
                    final scale =
                        lerpDouble(1.0, rowScale, modeT)! *
                        (reduce ? 1.0 : 1 + 0.03 * lifted);

                    final rowOpacity = lerpDouble(1.0, 0.84, dist)!;
                    final opacity = lerpDouble(1.0, rowOpacity, modeT)!;

                    final rowElevation = lerpDouble(1.18, 0.35, dist)!;
                    final elevation =
                        lerpDouble(0.95, rowElevation, modeT)! + 0.6 * lifted;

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
                          child: MergeSemantics(
                            child: Semantics(
                              customSemanticsActions: _moveActions(
                                shown,
                                id,
                                widget.cards[i].name,
                              ),
                              child: Pressable(
                                borderRadius: BorderRadius.circular(Radii.hero),
                                onTap: () {
                                  _focus.requestFocus();
                                  // Between cards, the position's own ticks speak.
                                  if (sel < 0 || on) {
                                    Haptics.play(Haptic.select);
                                  }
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

/// The devices that hold a card and pull the stack: fingers and pens. A mouse
/// has no hold and no pull; it drags a card at once.
final _fingers = PointerDeviceKind.values.toSet()
  ..remove(PointerDeviceKind.mouse);

/// A mouse press that moves a card up or down without waiting.
class _MouseReorder extends VerticalDragGestureRecognizer with PreciseSlop {
  _MouseReorder() : super(supportedDevices: {PointerDeviceKind.mouse});
}
