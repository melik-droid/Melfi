import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/wallet/card_face.dart';
import 'package:melfi/features/wallet/card_stack.dart';

import '../../support/host.dart';

const ids = ['a', 'b', 'c'];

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
            ids: ids,
            cards: [for (final id in ids) face(id)],
            selectedId: selected,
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
}
