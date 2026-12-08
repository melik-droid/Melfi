import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/card_face.dart';
import 'package:melfi/features/wallet/card_stack.dart';

import '../../support/haptics.dart';
import '../../support/host.dart';

const ids = ['a', 'b', 'c'];
const five = ['a', 'b', 'c', 'd', 'e'];

CardFaceData face(String name) => CardFaceData(
  name: name,
  bank: 'Banka',
  theme: 0,
  art: 0,
  debtText: '₺0',
  debtLabel: 'borç',
  leftText: 'Kalan ₺0',
);

void main() {
  String? selected;
  final selections = <String?>[];

  Future<void> pump(
    WidgetTester t, {
    String? initial,
    bool reduceMotion = false,
    List<String> stack = ids,
    String? marked,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    selected = initial;
    selections.clear();
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) => CardStack(
            ids: stack,
            cards: [for (final id in stack) face(id)],
            selectedId: selected,
            markedId: marked,
            onSelect: (id) => setState(() {
              selected = id;
              selections.add(id);
            }),
          ),
        ),
        reduceMotion: reduceMotion,
      ),
    );
    await t.pumpAndSettle();
  }

  Finder card(String id) => find.byKey(Key('card-$id'));
  Offset at(WidgetTester t, String id) => t.getTopLeft(card(id));

  testWidgets('stacks 68 px apart', (t) async {
    await pump(t);
    expect(at(t, 'b') - at(t, 'a'), const Offset(0, 68));
    expect(at(t, 'c') - at(t, 'b'), const Offset(0, 68));
    expect(t.getSize(find.byType(CardStack)).height, 2 * 68 + 221);
  });

  testWidgets('selecting lays cards side by side', (t) async {
    await pump(t);
    await t.tap(find.text('b'));
    await t.pumpAndSettle();
    expect(selected, 'b');
    expect(at(t, 'b').dx, 20);
    expect(at(t, 'a').dy, at(t, 'b').dy);
    expect(at(t, 'c').dx, 20 + 322);
    expect(at(t, 'c').dx + 350 * 0.07, lessThan(390));
    expect(t.getSize(find.byType(CardStack)).height, 221);
  });

  testWidgets('selecting follows Motion.ui over Motion.fold', (t) async {
    await pump(t);
    await t.tap(find.text('b'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(
      at(t, 'c').dx,
      closeTo(20 + 322 * Motion.ui.transform(100 / 450), 3),
    );
    await t.pump(Motion.fold);
    expect(at(t, 'c').dx, closeTo(20 + 322, 0.5));
  });

  testWidgets('returning to the stack is the mirror of opening', (t) async {
    await pump(t, initial: 'b');
    await t.tap(find.text('b'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(
      at(t, 'c').dx,
      closeTo(20 + 322 * (1 - Motion.ui.transform(100 / 450)), 3),
    );
    await t.pump(Motion.fold);
    expect(at(t, 'c').dx, closeTo(20, 0.5));
  });

  testWidgets('a release settles over Motion.fly with Motion.fling', (t) async {
    await pump(t, initial: 'a');
    final g = await t.startGesture(t.getCenter(card('a')));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(-12, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    final start = at(t, 'a').dx;
    const end = 20.0 - 322;
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(
      at(t, 'a').dx,
      closeTo(start + (end - start) * Motion.fling.transform(50 / 500), 3),
    );
    await t.pump(const Duration(milliseconds: 50));
    expect(
      at(t, 'a').dx,
      closeTo(start + (end - start) * Motion.fling.transform(100 / 500), 3),
    );
    await t.pump(Motion.fly);
    expect(at(t, 'a').dx, closeTo(end, 0.5));
    expect(selected, 'b');
  });

  testWidgets('tapping the selected card returns to the stack', (t) async {
    await pump(t, initial: 'b');
    await t.tap(find.text('b'));
    await t.pumpAndSettle();
    expect(selected, isNull);
    expect(at(t, 'b') - at(t, 'a'), const Offset(0, 68));
  });

  testWidgets('tapping a neighbour selects it', (t) async {
    await pump(t, initial: 'a');
    await t.tapAt(Offset(380, t.getCenter(card('a')).dy));
    await t.pumpAndSettle();
    expect(selected, 'b');
  });

  testWidgets('a 100 px drag left moves to the next card', (t) async {
    await pump(t, initial: 'a');
    await t.drag(card('a'), const Offset(-100, 0));
    await t.pumpAndSettle();
    expect(selected, 'b');
  });

  testWidgets('a 30 px slow drag springs back', (t) async {
    await pump(t, initial: 'b');
    await t.timedDrag(
      card('b'),
      const Offset(-30, 0),
      const Duration(milliseconds: 600),
    );
    await t.pumpAndSettle();
    expect(selected, 'b');
    expect(selections, isEmpty);
    expect(at(t, 'b').dx, 20);
  });

  testWidgets('a fast 30 px fling moves', (t) async {
    await pump(t, initial: 'b');
    await t.fling(card('b'), const Offset(30, 0), 1000);
    await t.pumpAndSettle();
    expect(selected, 'a');
  });

  testWidgets('dragging past the last card resists', (t) async {
    await pump(t, initial: 'c');
    final g = await t.startGesture(t.getCenter(card('c')));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(-10, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(20 - at(t, 'c').dx, inInclusiveRange(1, 40));
    await g.up();
    await t.pumpAndSettle();
    expect(selected, 'c');
    expect(at(t, 'c').dx, 20);
  });

  testWidgets('a horizontal wheel steps once per 450 ms', (t) async {
    await pump(t, initial: 'a');
    final center = t.getCenter(card('a'));
    Future<void> wheel(int ms) async {
      t.binding.handlePointerEvent(
        PointerScrollEvent(
          position: center,
          scrollDelta: const Offset(60, 4),
          timeStamp: Duration(milliseconds: ms),
        ),
      );
      await t.pump();
    }

    await wheel(1000);
    await wheel(1100);
    expect(selections, ['b']);
    await wheel(1500);
    expect(selections, ['b', 'c']);
  });

  testWidgets('a vertical wheel does not step', (t) async {
    await pump(t, initial: 'a');
    t.binding.handlePointerEvent(
      PointerScrollEvent(
        position: t.getCenter(card('a')),
        scrollDelta: const Offset(30, 80),
      ),
    );
    await t.pump();
    expect(selections, isEmpty);
  });

  testWidgets('arrow keys step', (t) async {
    await pump(t, initial: 'a');
    await t.tap(find.text('a'));
    await t.pumpAndSettle();
    expect(selected, isNull);
    await t.tap(find.text('a'));
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(selected, 'b');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    expect(selected, 'a');
  });

  testWidgets('reduce motion: no intermediate positions', (t) async {
    await pump(t, reduceMotion: true);
    await t.tap(find.text('c'));
    await t.pump(const Duration(milliseconds: 16));
    expect(at(t, 'c').dx, 20);
    expect(at(t, 'c').dy, at(t, 'a').dy);
  });

  testWidgets('drag updates card position 1:1 and survives mid-flight catch', (
    t,
  ) async {
    await pump(t, initial: 'a');
    final g1 = await t.startGesture(t.getCenter(card('a')));
    // Cross horizontal touch slop, then drag 80 px left.
    await g1.moveBy(const Offset(-20, 0));
    await t.pump();
    final afterSlop = at(t, 'a').dx;
    await g1.moveBy(const Offset(-80, 0));
    await t.pump();
    expect(at(t, 'a').dx, closeTo(afterSlop - 80, 1));
    await g1.up();
    // Catch mid-flight before settling and drag right.
    await t.pump(const Duration(milliseconds: 40));
    final g2 = await t.startGesture(t.getCenter(find.byType(CardStack)));
    await g2.moveBy(const Offset(20, 0));
    await t.pump();
    final midDx = at(t, 'b').dx;
    await g2.moveBy(const Offset(20, 0));
    await t.pump();
    expect(at(t, 'b').dx, closeTo(midDx + 20, 2));
    await g2.up();
    await t.pumpAndSettle();
    expect(selected, 'b');
    expect(at(t, 'b').dx, 20);
  });

  group('which card lies on which while moving', () {
    /// The cards from bottom to top as they are painted.
    List<String> paintOrder(WidgetTester t) => [
      for (final w in t.widgetList<Positioned>(
        find.byWidgetPredicate(
          (w) =>
              w is Positioned &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('card-'),
        ),
      ))
        (w.key! as ValueKey<String>).value.substring(5),
    ];

    testWidgets('closing keeps the order of the stack the whole way', (
      t,
    ) async {
      await pump(t, initial: 'b');
      await t.tap(find.text('b'));
      await t.pump();
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 35));
        expect(paintOrder(t), [
          'a',
          'b',
          'c',
        ], reason: 'after ${35 * (i + 1)} ms');
      }
      await t.pumpAndSettle();
    });

    testWidgets('opening does too, until the row is nearly laid out', (
      t,
    ) async {
      await pump(t);
      await t.tap(find.text('b'));
      await t.pump();
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 35));
        expect(paintOrder(t), [
          'a',
          'b',
          'c',
        ], reason: 'after ${35 * (i + 1)} ms');
      }
      await t.pumpAndSettle();
    });

    testWidgets('in the row the card nearest the middle lies on top', (
      t,
    ) async {
      await pump(t, initial: 'b');
      expect(paintOrder(t).last, 'b');
    });
  });

  group('a tap right after the cards moved', () {
    testWidgets('on the card it landed on goes back to the stack', (t) async {
      await pump(t, initial: 'a', stack: five);
      await t.fling(card('a'), const Offset(-300, 0), 3000);
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      await t.tapAt(t.getCenter(find.byType(CardStack)));
      await t.pumpAndSettle();
      expect(selected, isNull);
      expect(at(t, 'b') - at(t, 'a'), const Offset(0, 68));
    });

    testWidgets('on a neighbour opens that one', (t) async {
      await pump(t, initial: 'a', stack: five);
      await t.timedDrag(
        card('a'),
        const Offset(-100, 0),
        const Duration(milliseconds: 600),
      );
      await t.pump(const Duration(milliseconds: 400));
      await t.tapAt(Offset(385, t.getCenter(card('b')).dy));
      await t.pumpAndSettle();
      expect(selected, 'c');
    });

    testWidgets('once settled it goes back too', (t) async {
      await pump(t, initial: 'a', stack: five);
      await t.fling(card('a'), const Offset(-300, 0), 3000);
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(find.byType(CardStack)));
      await t.pumpAndSettle();
      expect(selected, isNull);
    });
  });

  group('a flick', () {
    testWidgets('runs through several cards', (t) async {
      await pump(t, initial: 'a', stack: five);
      await t.fling(card('a'), const Offset(-300, 0), 3000);
      await t.pumpAndSettle();
      expect(selections, ['c']);
    });

    testWidgets('a slow drag still moves one card', (t) async {
      await pump(t, initial: 'a', stack: five);
      await t.timedDrag(
        card('a'),
        const Offset(-100, 0),
        const Duration(milliseconds: 600),
      );
      await t.pumpAndSettle();
      expect(selections, ['b']);
    });

    testWidgets('at the last card stays', (t) async {
      await pump(t, initial: 'e', stack: five);
      await t.fling(card('e'), const Offset(-300, 0), 3000);
      await t.pumpAndSettle();
      expect(selections, isEmpty);
      expect(at(t, 'e').dx, 20);
    });

    testWidgets('ticks once for each card it passes', (t) async {
      final log = recordHaptics(t);
      await pump(t, initial: 'a', stack: five);
      await t.fling(card('a'), const Offset(-300, 0), 3000);
      await t.pumpAndSettle();
      expect(selections, ['c']);
      expect(log.where((h) => h == 'selectionClick'), hasLength(2));
    });

    testWidgets('a touch while it settles stops it', (t) async {
      await pump(t, initial: 'a', stack: five);
      await t.fling(card('a'), const Offset(-300, 0), 3000);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      final g = await t.startGesture(t.getCenter(find.byType(CardStack)));
      final caught = at(t, 'b').dx;
      await t.pump(const Duration(milliseconds: 100));
      expect(at(t, 'b').dx, caught);
      await g.up();
      await t.pumpAndSettle();
      expect(at(t, 'c').dx, 20);
    });
  });

  group('a pull down on an open card', () {
    Future<void> pull(
      WidgetTester t,
      String id,
      double dy, {
      int steps = 10,
    }) async {
      final g = await t.startGesture(t.getCenter(card(id)));
      for (var i = 0; i < steps; i++) {
        await g.moveBy(Offset(0, dy / steps));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
    }

    testWidgets('a short pull reopens', (t) async {
      await pump(t, initial: 'b');
      await pull(t, 'b', 40);
      await t.pumpAndSettle();
      expect(selections, isEmpty);
      expect(at(t, 'b').dx, 20);
      expect(at(t, 'b').dy, at(t, 'a').dy);
    });

    testWidgets('a long pull goes back to the stack', (t) async {
      await pump(t, initial: 'b');
      await pull(t, 'b', 150, steps: 30);
      await t.pumpAndSettle();
      expect(selected, isNull);
      expect(at(t, 'b') - at(t, 'a'), const Offset(0, 68));
    });

    testWidgets('a fast short pull goes back too', (t) async {
      await pump(t, initial: 'b');
      await t.fling(card('b'), const Offset(0, 50), 3000);
      await t.pumpAndSettle();
      expect(selected, isNull);
    });

    testWidgets('follows the finger while it is down', (t) async {
      await pump(t, initial: 'b');
      final g = await t.startGesture(t.getCenter(card('b')));
      await g.moveBy(const Offset(0, 30));
      await t.pump();
      await g.moveBy(const Offset(0, 60));
      await t.pump();
      final mid = at(t, 'c').dy - at(t, 'a').dy;
      expect(mid, inExclusiveRange(0, 2 * 68));
      await g.up();
      await t.pumpAndSettle();
    });

    testWidgets('a finger catches it while it settles', (t) async {
      await pump(t, initial: 'b');
      await pull(t, 'b', 150, steps: 30);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      final g = await t.startGesture(t.getCenter(find.byType(CardStack)));
      final caught = at(t, 'c').dy;
      await t.pump(const Duration(milliseconds: 100));
      expect(at(t, 'c').dy, caught);
      await g.up();
      await t.pumpAndSettle();
      // The touch was a tap: it opened the card under the finger.
      expect(selected, isNotNull);
    });

    testWidgets('scrolled down, it scrolls the page instead', (t) async {
      final scroll = ScrollController(initialScrollOffset: 60);
      addTearDown(scroll.dispose);
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      selected = 'b';
      selections.clear();
      await t.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => ListView(
              controller: scroll,
              children: [
                CardStack(
                  ids: ids,
                  cards: [for (final id in ids) face(id)],
                  selectedId: selected,
                  onSelect: (id) => setState(() {
                    selected = id;
                    selections.add(id);
                  }),
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.drag(card('b'), const Offset(0, 40));
      await t.pumpAndSettle();
      expect(selections, isEmpty);
      expect(scroll.offset, lessThan(60));
    });

    testWidgets('reduced motion: follows, then ends at once', (t) async {
      await pump(t, initial: 'b', reduceMotion: true);
      await pull(t, 'b', 150, steps: 30);
      await t.pump();
      expect(selected, isNull);
      expect(at(t, 'b') - at(t, 'a'), const Offset(0, 68));
    });
  });

  testWidgets('a phone touch slop: a slow pull still beats the page', (
    t,
  ) async {
    // A phone has its own slop of 8 px; the page scrolls at that, so the pull must
    // too, or the page always gets there first.
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(392, 851),
            gestureSettings: DeviceGestureSettings(touchSlop: 8),
          ),
          child: ListView(
            children: [
              const SizedBox(height: 120),
              CardStack(
                ids: ids,
                cards: [for (final id in ids) face(id)],
                selectedId: null,
                onSelect: (_) {},
              ),
              const SizedBox(height: 900),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final g = await t.startGesture(at(t, 'a') + const Offset(100, 30));
    for (var i = 0; i < 40; i++) {
      await g.moveBy(const Offset(0, 3));
      await t.pump(const Duration(milliseconds: 8));
    }
    expect(at(t, 'b').dy - at(t, 'a').dy, greaterThan(150));
    await g.up();
    await t.pumpAndSettle();
  });

  group('pulling the stack apart', () {
    double gap(WidgetTester t) => at(t, 'b').dy - at(t, 'a').dy;

    // The second card travels 221 + 10 - 68 = 163 px from closed to open.
    const open = 231.0;

    Future<TestGesture> grab(
      WidgetTester t, {
      double dy = 80,
      String id = 'a',
    }) async {
      final g = await t.startGesture(at(t, id) + const Offset(100, 30));
      // The first move only crosses the touch slop.
      await g.moveBy(const Offset(0, 20));
      await t.pump();
      await g.moveBy(Offset(0, dy));
      await t.pump();
      return g;
    }

    Future<void> openIt(WidgetTester t, {List<String> stack = ids}) async {
      await pump(t, stack: stack);
      final g = await grab(t, dy: 100);
      await g.up();
      await t.pumpAndSettle();
    }

    testWidgets('opens the gap with the finger', (t) async {
      await pump(t);
      final g = await grab(t, dy: 60);
      expect(gap(t), closeTo(68 + 60, 1));
      expect(at(t, 'c').dy - at(t, 'b').dy, closeTo(68 + 60, 1));
      await g.up();
      await t.pumpAndSettle();
    });

    testWidgets('past the middle it rests open', (t) async {
      await openIt(t);
      expect(gap(t), open);
      expect(at(t, 'c').dy - at(t, 'b').dy, open);
      expect(selections, isEmpty);
    });

    testWidgets('short of the middle it closes again', (t) async {
      await pump(t);
      final g = await grab(t, dy: 60);
      await g.up();
      await t.pumpAndSettle();
      expect(gap(t), 68);
    });

    testWidgets('a quick flick down opens it even short of the middle', (
      t,
    ) async {
      await pump(t);
      await t.fling(card('a'), const Offset(0, 60), 3000);
      await t.pumpAndSettle();
      expect(gap(t), open);
    });

    testWidgets('settles over Motion.fly with Motion.fling', (t) async {
      await pump(t);
      final g = await grab(t, dy: 100);
      final from = gap(t);
      expect(from, closeTo(168, 1));
      await g.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(
        gap(t),
        closeTo(from + (open - from) * Motion.fling.transform(100 / 500), 3),
      );
      await t.pumpAndSettle();
    });

    testWidgets('only the first two cards lie whole, the rest stay stacked', (
      t,
    ) async {
      await openIt(t, stack: five);
      expect(at(t, 'b').dy - at(t, 'a').dy, open);
      expect(at(t, 'c').dy - at(t, 'a').dy, 2 * open);
      expect(at(t, 'd').dy - at(t, 'c').dy, 68);
      expect(at(t, 'e').dy - at(t, 'd').dy, 68);
    });

    testWidgets('ticks exactly at the middle, each way', (t) async {
      final log = recordHaptics(t);
      await pump(t);
      final g = await t.startGesture(at(t, 'a') + const Offset(100, 30));
      await g.moveBy(const Offset(0, 20));
      await t.pump();
      Future<void> to(double pull, double from) async {
        await g.moveBy(Offset(0, pull - from));
        await t.pump();
      }

      await to(70, 0);
      expect(log.where((h) => h == 'selectionClick'), isEmpty);
      await to(95, 70);
      expect(log.where((h) => h == 'selectionClick'), hasLength(1));
      await to(110, 95);
      expect(log.where((h) => h == 'selectionClick'), hasLength(1));
      await to(60, 110);
      expect(log.where((h) => h == 'selectionClick'), hasLength(2));
      await g.up();
      await t.pumpAndSettle();
    });

    group('when it rests open', () {
      testWidgets('an upward drag past the middle closes it', (t) async {
        await openIt(t);
        final g = await grab(t, dy: -100);
        await g.up();
        await t.pumpAndSettle();
        expect(gap(t), 68);
      });

      testWidgets('a short upward drag leaves it open', (t) async {
        await openIt(t);
        final g = await grab(t, dy: -40);
        await g.up();
        await t.pumpAndSettle();
        expect(gap(t), open);
      });

      testWidgets('opening a card closes the stack behind it', (t) async {
        await openIt(t);
        await t.tapAt(at(t, 'b') + const Offset(100, 30));
        await t.pumpAndSettle();
        expect(selected, 'b');
        await t.tap(find.text('b'));
        await t.pumpAndSettle();
        expect(selected, isNull);
        expect(gap(t), 68);
      });

      testWidgets('the page scrolls first while it can scroll up', (t) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          host(
            ListView(
              controller: scroll,
              children: [
                CardStack(
                  ids: ids,
                  cards: [for (final id in ids) face(id)],
                  selectedId: null,
                  onSelect: (_) {},
                ),
                const SizedBox(height: 300),
              ],
            ),
          ),
        );
        await t.pumpAndSettle();
        var g = await grab(t, dy: 100);
        await g.up();
        await t.pumpAndSettle();
        expect(gap(t), open);
        // The page has room to scroll: an upward drag scrolls it.
        await t.drag(card('a'), const Offset(0, -80));
        await t.pumpAndSettle();
        expect(gap(t), open);
        expect(scroll.offset, greaterThan(0));
        // At the bottom of the page the same drag closes the stack.
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await t.pump();
        g = await t.startGesture(at(t, 'b') + const Offset(100, 30));
        await g.moveBy(const Offset(0, -20));
        await t.pump();
        await g.moveBy(const Offset(0, -100));
        await t.pump();
        await g.up();
        await t.pumpAndSettle();
        expect(gap(t), 68);
      });
    });

    testWidgets('scrolled down, the page scrolls instead', (t) async {
      final scroll = ScrollController(initialScrollOffset: 60);
      addTearDown(scroll.dispose);
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        host(
          ListView(
            controller: scroll,
            children: [
              CardStack(
                ids: ids,
                cards: [for (final id in ids) face(id)],
                selectedId: null,
                onSelect: (_) {},
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.drag(card('a'), const Offset(0, 80));
      await t.pumpAndSettle();
      expect(gap(t), 68);
      expect(scroll.offset, lessThan(60));
    });

    testWidgets('a tap still opens a card', (t) async {
      await pump(t);
      await t.tap(find.text('b'));
      await t.pumpAndSettle();
      expect(selected, 'b');
    });

    testWidgets('reduced motion: rests at once', (t) async {
      await pump(t, reduceMotion: true);
      final g = await grab(t, dy: 100);
      expect(gap(t), closeTo(168, 1));
      await g.up();
      await t.pump();
      expect(gap(t), open);
    });

    testWidgets('beside the details there is no spread', (t) async {
      await pump(t, marked: 'a');
      final g = await grab(t, dy: 100);
      expect(gap(t), 68);
      await g.up();
      await t.pumpAndSettle();
    });

    testWidgets('one card has nothing to pull apart', (t) async {
      final log = recordHaptics(t);
      await pump(t, stack: const ['a']);
      final g = await t.startGesture(at(t, 'a') + const Offset(100, 30));
      await g.moveBy(const Offset(0, 20));
      await g.moveBy(const Offset(0, 150));
      await t.pump();
      await g.up();
      await t.pumpAndSettle();
      expect(log, isEmpty);
    });
  });
}
