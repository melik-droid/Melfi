import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'card_stack.dart';

/// The pure rules of the card gestures, kept apart from the widget so they
/// can be tested without a screen.
abstract final class CardStackMath {
  /// What a pull past its limit still moves: the rubber band.
  static const double resistance = 0.35;

  /// The most cards one flick can run through.
  static const int maxFlingCards = 7;

  /// How far ahead, in seconds, a release's speed looks.
  static const double projection = 0.25;

  /// The space between two cards that lie whole when the stack is open.
  static const double openGap = 10;

  /// How many cards lie whole when the stack is open; the rest stay stacked
  /// under them.
  static const int wholeCards = 2;

  /// How far the second card travels from closed to open. The finger follows
  /// it one to one, so this many pixels of pull open the stack.
  static double spreadSpan(double height) => height + openGap - CardStack.step;

  /// The top edge of every card in a stack of [count] cards of [height], with
  /// the stack [open] from 0 (stacked, [CardStack.step] apart) to 1 (the first
  /// [wholeCards] lie whole, the rest stacked under). Past 0 and 1 it keeps
  /// going: a rubber band.
  static List<double> deckTops(int count, double height, double open) => [
    for (var i = 0; i < count; i++)
      lerpDouble(
        i * CardStack.step,
        i < wholeCards
            ? i * (height + openGap)
            : wholeCards * (height + openGap) +
                  (i - wholeCards) * CardStack.step,
        open,
      )!,
  ];

  /// What [raw] (finger travel over [spreadSpan]) shows: itself between 0
  /// and 1, and [resistance] of the rest beyond either end.
  static double spreadProgress(double raw) => raw < 0
      ? raw * resistance
      : raw > 1
      ? 1 + (raw - 1) * resistance
      : raw;

  /// Whether letting go at [raw] with [velocity] px/s (down is positive)
  /// leaves the stack open. Past the middle, unless flicked back.
  static bool opens(double raw, double velocity) {
    if (velocity >= 800 && raw > 0.15) return true;
    if (velocity <= -800 && raw < 0.85) return false;
    return raw > 0.5;
  }

  /// The card a release settles on. A negative [dragPx] or [velocityPx] goes
  /// forward. It moves only past 60 px of drag or at 400 px/s, by as many
  /// cards as the speed carries, at least one.
  static int flingTarget({
    required int selected,
    required double dragPx,
    required double velocityPx,
    required double stepPx,
    required int count,
  }) {
    final forward = dragPx < -60 || velocityPx <= -400;
    final back = dragPx > 60 || velocityPx >= 400;
    final dir = forward ? 1 : (back ? -1 : 0);
    if (dir == 0) return selected;
    final along = velocityPx * -dir > 0 ? velocityPx.abs() : 0.0;
    final cards = math.min(
      maxFlingCards,
      math.max(1, (along * projection / stepPx).round()),
    );
    return (selected + dir * cards).clamp(0, count - 1);
  }

  /// The slot whose top is closest to [top].
  static int nearestSlot(double top, List<double> tops) {
    var best = 0;
    for (var i = 1; i < tops.length; i++) {
      if ((tops[i] - top).abs() < (tops[best] - top).abs()) best = i;
    }
    return best;
  }

  /// Whether letting go of a pull-down that is [progress] of the way (0 to 1)
  /// at [velocity] px/s goes back to the stack.
  static bool returns(double progress, double velocity) =>
      progress > 0.5 || (velocity >= 800 && progress > 0.1);
}
