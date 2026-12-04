import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/features/wallet/card_stack_math.dart';

void main() {
  group('the stack pulled apart', () {
    test('deckTops: closed, open and in between', () {
      expect(CardStackMath.deckTops(3, 221, 0), [0, 68, 136]);
      // Open, the first two cards lie whole: the next starts below the second.
      expect(CardStackMath.deckTops(3, 221, 1), [0, 231, 462]);
      expect(CardStackMath.deckTops(5, 221, 1), [0, 231, 462, 530, 598]);
      expect(CardStackMath.deckTops(1, 221, 1), [0]);
      expect(CardStackMath.deckTops(3, 221, 0.5), [0, 149.5, 299]);
    });

    test('spreadSpan is how far the second card travels', () {
      expect(CardStackMath.spreadSpan(221), 163);
    });

    test('spreadProgress follows, then resists at both ends', () {
      expect(CardStackMath.spreadProgress(0.4), 0.4);
      expect(CardStackMath.spreadProgress(1.5), closeTo(1 + 0.5 * 0.35, 1e-9));
      expect(CardStackMath.spreadProgress(-0.4), closeTo(-0.4 * 0.35, 1e-9));
    });

    test('opens: past the middle, or flicked the way', () {
      expect(CardStackMath.opens(0.6, 0), isTrue);
      expect(CardStackMath.opens(0.4, 0), isFalse);
      expect(CardStackMath.opens(0.3, 1000), isTrue);
      expect(CardStackMath.opens(0.05, 3000), isFalse);
      expect(CardStackMath.opens(0.7, -1000), isFalse);
      expect(CardStackMath.opens(0.95, -3000), isTrue);
    });
  });

  group('flingTarget', () {
    int target({
      int selected = 1,
      double drag = 0,
      double velocity = 0,
      int count = 6,
    }) => CardStackMath.flingTarget(
      selected: selected,
      dragPx: drag,
      velocityPx: velocity,
      stepPx: 322,
      count: count,
    );

    test('a slow 100 px drag moves one card', () {
      expect(target(drag: -100), 2);
      expect(target(drag: 100), 0);
    });

    test('a slow 30 px drag stays', () {
      expect(target(drag: -30), 1);
    });

    test('speed carries it further', () {
      expect(target(velocity: -2000), 3);
      expect(target(selected: 0, velocity: -5000), 4);
      expect(target(selected: 5, velocity: 2000, count: 9), 3);
    });

    test('never more than seven cards', () {
      expect(target(selected: 0, velocity: -50000, count: 20), 7);
    });

    test('clamped at both ends', () {
      expect(target(selected: 5, velocity: -5000), 5);
      expect(target(selected: 0, velocity: 5000), 0);
      expect(target(selected: 4, velocity: -50000), 5);
    });

    test('a drag against the flick still moves one card the drag way', () {
      expect(target(drag: -100, velocity: 450), 2);
    });
  });

  test('nearestSlot picks the slot whose top is closest', () {
    const closed = [0.0, 68.0, 136.0];
    expect(CardStackMath.nearestSlot(0, closed), 0);
    expect(CardStackMath.nearestSlot(40, closed), 1);
    expect(CardStackMath.nearestSlot(33, closed), 0);
    expect(CardStackMath.nearestSlot(-50, closed), 0);
    expect(CardStackMath.nearestSlot(900, closed), 2);
    expect(CardStackMath.nearestSlot(300, const [0.0, 231.0, 462.0]), 1);
  });

  test(
    'returns past half, or fast after a small pull, not a tiny slow one',
    () {
      expect(CardStackMath.returns(0.6, 0), isTrue);
      expect(CardStackMath.returns(0.3, 900), isTrue);
      expect(CardStackMath.returns(0.3, 100), isFalse);
      expect(CardStackMath.returns(0.05, 2000), isFalse);
    },
  );
}
