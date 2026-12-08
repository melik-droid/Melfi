import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// A mouse or a pen counts movement from its first pixel, so a click or tap
/// that wobbles would turn into a drag and lose the tap. This holds back the
/// first [preciseSlop] pixels of such a press until the drag is accepted.
mixin PreciseSlop on VerticalDragGestureRecognizer {
  static const double preciseSlop = 8;

  double _wobble = 0;
  bool _begun = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _wobble = 0;
    _begun = false;
    super.addAllowedPointer(event);
  }

  @override
  void acceptGesture(int pointer) {
    _begun = true;
    super.acceptGesture(pointer);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (!_begun &&
        event is PointerMoveEvent &&
        event.kind != PointerDeviceKind.touch) {
      _wobble += event.delta.dy;
      if (_wobble.abs() < preciseSlop) return;
    }
    super.handleEvent(event);
  }
}

/// A vertical drag the page has no use for: down while the page is at its
/// top, up while [up] says the stack may take an upward drag (it is open and
/// the page is at its bottom). Any other drag is the page's own scrolling,
/// which it never takes away: it declines at once when the page is scrolled,
/// and at the first move that goes the wrong way.
class TopPullRecognizer extends VerticalDragGestureRecognizer with PreciseSlop {
  TopPullRecognizer({
    required this.atTop,
    required this.up,
    super.debugOwner,
    super.supportedDevices,
  });

  final bool Function() atTop;
  final bool Function() up;

  int? _pointer;
  double _moved = 0;
  bool _accepted = false;
  bool _canDown = false;
  bool _canUp = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _canDown = atTop();
    _canUp = up();
    if (!_canDown && !_canUp) return;
    _pointer = event.pointer;
    _moved = 0;
    _accepted = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (!_accepted && event is PointerMoveEvent && event.pointer == _pointer) {
      _moved += event.delta.dy;
      if ((_moved < -2 && !_canUp) || (_moved > 2 && !_canDown)) {
        resolvePointer(event.pointer, GestureDisposition.rejected);
        return;
      }
    }
    super.handleEvent(event);
  }

  @override
  void acceptGesture(int pointer) {
    _accepted = true;
    super.acceptGesture(pointer);
  }
}

/// Whether the page around [context] is scrolled to its top, or does not
/// scroll at all.
bool pageAtTop(BuildContext context) {
  final position = Scrollable.maybeOf(context)?.position;
  return position == null || position.pixels <= position.minScrollExtent + 0.5;
}

/// Whether the page around [context] is scrolled to its bottom, or does not
/// scroll at all.
bool pageAtBottom(BuildContext context) {
  final position = Scrollable.maybeOf(context)?.position;
  return position == null || position.pixels >= position.maxScrollExtent - 0.5;
}
