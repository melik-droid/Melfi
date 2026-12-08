import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import 'card_stack_math.dart';

/// A card held and moved up and down inside the deck: where it is, where the
/// others make room, and the order it ends in.
///
/// Every distance is in the deck's own coordinates (0 at the top card's top
/// edge). The deck draws what [topOf] says and calls [begin], [move], [drop]
/// and [cancel] from its gestures.
class CardHold extends ChangeNotifier {
  CardHold({
    required TickerProvider vsync,
    required this.onDrop,
    required this.reduceMotion,
  }) : lift = AnimationController(vsync: vsync, duration: Motion.press),
       _reflow = AnimationController(vsync: vsync, duration: Motion.fold),
       _drop = AnimationController(vsync: vsync),
       _pendingTimer = AnimationController(
         vsync: vsync,
         duration: const Duration(seconds: 2),
       ) {
    lift.addListener(notifyListeners);
    _reflow.addListener(notifyListeners);
    _drop
      ..addListener(notifyListeners)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _dropping) _finish();
      });
    _pendingTimer.addStatusListener((status) {
      if (status == AnimationStatus.completed) _forget();
    });
  }

  /// Called with the new order when a drop changed it.
  final ValueChanged<List<String>> onDrop;
  final bool Function() reduceMotion;

  /// 0 at rest, 1 while the card is lifted: its scale and shadow follow it.
  final AnimationController lift;
  final AnimationController _reflow;
  final AnimationController _drop;
  final AnimationController _pendingTimer;

  /// How far the held card has risen, 0 to 1, over the shared curve: the
  /// mirror of it on the way down.
  double get lifted => lift.status == AnimationStatus.reverse
      ? Motion.ui.flipped.transform(lift.value)
      : Motion.ui.transform(lift.value);

  /// The card held, or null.
  String? id;

  /// Ids in slot order while a card is held.
  List<String> _order = const [];
  List<String> _start = const [];
  final _from = <String, double>{};
  final _to = <String, double>{};
  double _top = 0;
  double _grab = 0;
  double _dropFrom = 0;
  bool _dropping = false;
  List<double> _tops = const [];

  /// The order just dropped, drawn until the new order arrives from outside.
  List<String>? _pending;

  /// Whether a card is held and still follows a finger.
  bool get dragging => id != null && !_dropping;
  bool get active => id != null;

  /// The ids in the order the deck is drawn: the held order, the order just
  /// dropped, or [ids].
  List<String> layout(List<String> ids) =>
      id != null ? _order : (_pending ?? ids);

  /// Picks up [held] by the point [localY] of the deck, whose slots have
  /// their top edges at [tops] (one per card, top to bottom).
  void begin(
    String held,
    List<String> ids, {
    required double localY,
    required List<double> tops,
  }) {
    if (id != null) return;
    _forget();
    id = held;
    _dropping = false;
    _tops = List.of(tops);
    _start = List.of(ids);
    _order = List.of(ids);
    _top = _tops[_order.indexOf(held)];
    _grab = localY - _top;
    _from.clear();
    _to.clear();
    for (final (i, other) in _order.indexed) {
      _from[other] = _to[other] = _tops[i];
    }
    _reflow.value = 1;
    if (reduceMotion()) {
      lift.value = 1;
    } else {
      lift.forward(from: 0);
    }
    Haptics.play(Haptic.grab);
    notifyListeners();
  }

  /// The finger is at [localY]; the card follows and the others make room.
  void move(double localY) {
    if (!dragging) return;
    _top = (localY - _grab).clamp(0.0, _tops.last);
    final slot = CardStackMath.nearestSlot(_top, _tops);
    if (slot != _order.indexOf(id!)) {
      for (final other in _order) {
        if (other != id) _from[other] = _drawnTop(other);
      }
      _order
        ..remove(id)
        ..insert(slot, id!);
      for (final (i, other) in _order.indexed) {
        if (other != id) _to[other] = _tops[i];
      }
      if (reduceMotion()) {
        _reflow.value = 1;
      } else {
        _reflow.forward(from: 0);
      }
      Haptics.play(Haptic.select);
    }
    notifyListeners();
  }

  /// The finger let go: the card settles into its slot, then the new order is
  /// reported if it changed.
  void drop() {
    if (!dragging) return;
    _dropping = true;
    _dropFrom = _top;
    if (reduceMotion()) {
      lift.value = 0;
      _finish();
    } else {
      lift.reverse();
      _drop
        ..value = 0
        ..animateTo(1, duration: Motion.fly, curve: Motion.fling);
    }
  }

  /// The deck changed under the finger: the card goes back where it was drawn
  /// and nothing is reported.
  void cancel() {
    if (id == null) return;
    _drop.stop();
    id = null;
    _dropping = false;
    lift.value = 0;
    notifyListeners();
  }

  /// [ids] is what the deck now shows: the order just dropped has arrived, or
  /// the set changed, so the remembered order is no use.
  void arrived(List<String> ids) {
    final pending = _pending;
    if (pending == null) return;
    if (listEquals(pending, ids) || !setEquals(pending.toSet(), ids.toSet())) {
      _forget();
    }
  }

  void _forget() {
    if (_pending == null) return;
    _pending = null;
    _pendingTimer.stop();
    notifyListeners();
  }

  void _finish() {
    final done = List.of(_order);
    final changed = !listEquals(done, _start);
    id = null;
    _dropping = false;
    lift.value = 0;
    if (changed) {
      _pending = done;
      _pendingTimer.forward(from: 0);
      onDrop(done);
    }
    notifyListeners();
  }

  double _drawnTop(String other) => lerpDouble(
    _from[other]!,
    _to[other]!,
    Motion.ui.transform(_reflow.value),
  )!;

  /// The top edge of [card] while a card is held, or while the deck is
  /// settling it.
  double topOf(String card) {
    if (card == id) {
      return _dropping
          ? lerpDouble(_dropFrom, _tops[_order.indexOf(card)], _drop.value)!
          : _top;
    }
    return _drawnTop(card);
  }

  @override
  void dispose() {
    lift.dispose();
    _reflow.dispose();
    _drop.dispose();
    _pendingTimer.dispose();
    super.dispose();
  }
}
