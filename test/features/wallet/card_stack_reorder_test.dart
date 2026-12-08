import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/card_face.dart';
import 'package:melfi/features/wallet/card_stack.dart';

import '../../support/haptics.dart';
import '../../support/host.dart';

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
  final reports = <List<String>>[];
  late List<String> current;
  String? selected;
  late void Function(void Function()) rebuild;
  ScrollController? scroll;

  Future<void> pump(
    WidgetTester t, {
    List<String> ids = const ['a', 'b', 'c'],
    bool reorderable = true,
    bool reduceMotion = false,
    bool inList = false,
    double above = 0,
    String? open,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    reports.clear();
    current = ids;
    selected = open;
    scroll = ScrollController();
    addTearDown(scroll!.dispose);
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            final stack = CardStack(
              ids: current,
              cards: [for (final id in current) face(id)],
              selectedId: selected,
              onSelect: (id) => setState(() => selected = id),
              onReorder: reorderable ? reports.add : null,
            );
            return inList
                ? ListView(
                    controller: scroll,
                    children: [
                      SizedBox(height: above),
                      stack,
                      const SizedBox(height: 2000),
                    ],
                  )
                : stack;
          },
        ),
        reduceMotion: reduceMotion,
      ),
    );
    await t.pumpAndSettle();
  }

  Finder card(String id) => find.byKey(Key('card-$id'));
  Offset at(WidgetTester t, String id) => t.getTopLeft(card(id));

  /// A card's top edge counted from the top of the deck.
  double top(WidgetTester t, String id) =>
      at(t, id).dy - t.getTopLeft(find.byType(CardStack)).dy;

  /// A point on the visible strip of a stacked card.
  Offset strip(WidgetTester t, String id, {PointerDeviceKind? kind}) =>
      at(t, id) + const Offset(100, 30);

  final hold = kLongPressTimeout + Duration(milliseconds: 60);

  double scaleOf(WidgetTester t, String id) => t
      .widget<Transform>(
        find.descendant(of: card(id), matching: find.byType(Transform)).first,
      )
      .transform
      .getMaxScaleOnAxis();

  Future<TestGesture> held(WidgetTester t, String id) async {
    final g = await t.startGesture(strip(t, id));
    await t.pump(hold);
    return g;
  }

  testWidgets('holding lifts the card with a grab haptic', (t) async {
    final log = recordHaptics(t);
    await pump(t);
    final g = await held(t, 'a');
    await t.pump(const Duration(milliseconds: 200));
    expect(log, contains('mediumImpact'));
    expect(scaleOf(t, 'a'), closeTo(1.03, 0.005));
    await g.up();
    await t.pumpAndSettle();
    expect(scaleOf(t, 'a'), 1);
  });

  testWidgets('the lift follows Motion.ui over Motion.press', (t) async {
    await pump(t);
    final g = await held(t, 'a');
    // held() has let the 120 ms lift finish; drop and lift again to sample.
    await g.up();
    await t.pumpAndSettle();
    final g2 = await t.startGesture(strip(t, 'a'));
    await t.pump(kLongPressTimeout);
    await t.pump(const Duration(milliseconds: 60));
    expect(
      scaleOf(t, 'a'),
      closeTo(1 + 0.03 * Motion.ui.transform(60 / 120), 0.002),
    );
    await g2.up();
    await t.pumpAndSettle();
  });

  testWidgets('a tap does not lift', (t) async {
    final log = recordHaptics(t);
    await pump(t);
    await t.tapAt(strip(t, 'a'));
    await t.pumpAndSettle();
    expect(log, isNot(contains('mediumImpact')));
    expect(selected, 'a');
  });

  testWidgets('dragging past the next card makes room and clicks once', (
    t,
  ) async {
    final log = recordHaptics(t);
    await pump(t);
    final g = await held(t, 'a');
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, 10));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(top(t, 'a'), closeTo(80, 1));
    await t.pump(Motion.fold);
    expect(top(t, 'b'), closeTo(0, 0.5));
    expect(top(t, 'c'), closeTo(136, 0.5));
    expect(log.where((h) => h == 'selectionClick'), hasLength(1));
    await g.up();
    await t.pumpAndSettle();
  });

  testWidgets('dropping reports the new order once', (t) async {
    await pump(t);
    final g = await held(t, 'a');
    await g.moveBy(const Offset(0, 80));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect(reports, [
      ['b', 'a', 'c'],
    ]);
  });

  testWidgets('dropping on the same slot reports nothing', (t) async {
    await pump(t);
    final g = await held(t, 'b');
    await g.moveBy(const Offset(0, 20));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect(reports, isEmpty);
    expect(top(t, 'b'), 68);
  });

  testWidgets('in the open stack a card drops into the nearest slot', (
    t,
  ) async {
    await pump(t);
    final pull = await t.startGesture(strip(t, 'a'));
    await pull.moveBy(const Offset(0, 20));
    await t.pump();
    await pull.moveBy(const Offset(0, 100));
    await t.pump();
    await pull.up();
    await t.pumpAndSettle();
    expect(top(t, 'b'), 231);
    final g = await held(t, 'a');
    await g.moveBy(const Offset(0, 200));
    await t.pump();
    await t.pump(Motion.fold);
    expect(top(t, 'a'), closeTo(200, 1));
    expect(top(t, 'b'), closeTo(0, 0.5));
    expect(top(t, 'c'), closeTo(462, 0.5));
    await g.up();
    await t.pumpAndSettle();
    expect(reports, [
      ['b', 'a', 'c'],
    ]);
  });

  testWidgets('the dropped card settles over Motion.fly', (t) async {
    await pump(t);
    final g = await held(t, 'a');
    await g.moveBy(const Offset(0, 80));
    await t.pump();
    await g.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // From 80 toward the slot at 68.
    expect(
      top(t, 'a'),
      closeTo(80 + (68 - 80) * Motion.fling.transform(100 / 500), 1),
    );
    await t.pumpAndSettle();
  });

  testWidgets('a mouse drag starts after the slop without waiting', (t) async {
    await pump(t);
    final g = await t.startGesture(
      strip(t, 'a'),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(0, 20));
    await t.pump();
    await g.moveBy(const Offset(0, 80));
    await t.pump();
    expect(top(t, 'a'), closeTo(80, 1));
    await g.up();
    await t.pumpAndSettle();
    expect(reports, [
      ['b', 'a', 'c'],
    ]);
  });

  testWidgets('a mouse click that wobbles a little still opens the card', (
    t,
  ) async {
    await pump(t);
    final g = await t.startGesture(
      strip(t, 'a'),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(0, 3));
    await g.up();
    await t.pumpAndSettle();
    expect(selected, 'a');
    expect(reports, isEmpty);
  });

  testWidgets('a pen tap that jitters still opens the card', (t) async {
    await pump(t);
    final g = await t.startGesture(
      strip(t, 'a'),
      kind: PointerDeviceKind.stylus,
    );
    await g.moveBy(const Offset(0, 3));
    await g.up();
    await t.pumpAndSettle();
    expect(selected, 'a');
  });

  testWidgets('moving before the hold time scrolls the page instead', (
    t,
  ) async {
    final log = recordHaptics(t);
    await pump(t, inList: true);
    final g = await t.startGesture(strip(t, 'a'));
    await g.moveBy(const Offset(0, -40));
    await t.pump(const Duration(milliseconds: 16));
    await g.moveBy(const Offset(0, -40));
    await t.pump(hold);
    await g.up();
    await t.pumpAndSettle();
    expect(scroll!.offset, greaterThan(0));
    expect(log, isNot(contains('mediumImpact')));
    expect(reports, isEmpty);
  });

  testWidgets('the page scrolls at the edge while a card is held', (t) async {
    await pump(t, inList: true, above: 480);
    final g = await held(t, 'c');
    await g.moveBy(const Offset(0, 160));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(scroll!.offset, greaterThan(0));
    await g.up();
    await t.pumpAndSettle();
  });

  testWidgets('the list changing mid-drag ends the drag without a report', (
    t,
  ) async {
    await pump(t);
    final g = await held(t, 'a');
    await g.moveBy(const Offset(0, 80));
    await t.pump();
    rebuild(() => current = ['c', 'b', 'a']);
    await t.pump();
    await t.pump(Motion.fold);
    expect(top(t, 'a'), 136);
    expect(scaleOf(t, 'a'), 1);
    await g.up();
    await t.pumpAndSettle();
    expect(reports, isEmpty);
  });

  group('there is nothing to reorder', () {
    testWidgets('without onReorder', (t) async {
      final log = recordHaptics(t);
      await pump(t, reorderable: false);
      final g = await held(t, 'a');
      await g.moveBy(const Offset(0, 80));
      await t.pump();
      expect(top(t, 'a'), 0);
      expect(log, isNot(contains('mediumImpact')));
      await g.up();
      await t.pumpAndSettle();
    });

    testWidgets('with one card', (t) async {
      final log = recordHaptics(t);
      await pump(t, ids: const ['a']);
      final g = await held(t, 'a');
      await g.moveBy(const Offset(0, 80));
      await t.pump();
      expect(log, isNot(contains('mediumImpact')));
      await g.up();
      await t.pumpAndSettle();
      expect(reports, isEmpty);
    });

    testWidgets('side by side', (t) async {
      final log = recordHaptics(t);
      await pump(t, open: 'b');
      final g = await t.startGesture(t.getCenter(card('b')));
      await t.pump(hold);
      expect(log, isNot(contains('mediumImpact')));
      await g.up();
      await t.pumpAndSettle();
      expect(reports, isEmpty);
    });
  });

  testWidgets('reduced motion: no lift, the others move at once', (t) async {
    await pump(t, reduceMotion: true);
    final g = await held(t, 'a');
    expect(scaleOf(t, 'a'), 1);
    await g.moveBy(const Offset(0, 80));
    await t.pump();
    expect(top(t, 'b'), closeTo(0, 0.5));
    await g.up();
    await t.pump();
    expect(top(t, 'a'), 68);
    expect(reports, [
      ['b', 'a', 'c'],
    ]);
    await t.pumpAndSettle();
  });

  group('for a screen reader', () {
    Finder pressable(String id) =>
        find.descendant(of: card(id), matching: find.byType(Pressable));

    Set<String> actionsOf(WidgetTester t, String id) {
      final data = t.getSemantics(pressable(id)).getSemanticsData();
      return {
        for (final label in ['Yukarı taşı', 'Aşağı taşı'])
          if (data.customSemanticsActionIds!.contains(
            CustomSemanticsAction.getIdentifier(
              CustomSemanticsAction(label: label),
            ),
          ))
            label,
      };
    }

    testWidgets('a card moves up or down, and the ends have one way', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await pump(t);
      expect(actionsOf(t, 'a'), {'Aşağı taşı'});
      expect(actionsOf(t, 'b'), {'Yukarı taşı', 'Aşağı taşı'});
      expect(actionsOf(t, 'c'), {'Yukarı taşı'});
      final node = t.getSemantics(pressable('b'));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Aşağı taşı'),
        ),
      );
      await t.pumpAndSettle();
      expect(reports, [
        ['a', 'c', 'b'],
      ]);
      handle.dispose();
    });

    testWidgets('none without onReorder', (t) async {
      final handle = t.ensureSemantics();
      await pump(t, reorderable: false);
      expect(actionsOf(t, 'b'), isEmpty);
      handle.dispose();
    });
  });
}
