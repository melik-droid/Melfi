import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  late StateSetter set;
  late List<String> items;
  Object? identity;

  Future<void> pump(
    WidgetTester t,
    List<String> first, {
    bool reduceMotion = false,
  }) async {
    items = first;
    identity = 'one';
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return Align(
              alignment: Alignment.topCenter,
              child: AnimatedRows<String>(
                items: items,
                keyOf: (item) => item,
                identity: identity,
                builder: (context, item, first) => SizedBox(
                  key: Key('row-$item'),
                  height: 40,
                  width: 200,
                  child: Text(first ? '$item first' : item),
                ),
              ),
            );
          },
        ),
        reduceMotion: reduceMotion,
      ),
    );
  }

  Future<void> change(
    WidgetTester t,
    List<String> next, {
    Object? to,
    int ms = 0,
  }) async {
    set(() {
      items = next;
      if (to != null) identity = to;
    });
    await t.pump();
    if (ms > 0) await t.pump(Duration(milliseconds: ms));
  }

  double top(WidgetTester t, String item) =>
      t.getTopLeft(find.byKey(Key('row-$item'))).dy;
  double height(WidgetTester t) =>
      t.getSize(find.byType(AnimatedRows<String>)).height;

  testWidgets('first build does not animate', (t) async {
    await pump(t, ['a', 'b']);
    expect(height(t), 80);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('a new row opens and pushes the rest', (t) async {
    await pump(t, ['a', 'b']);
    final before = top(t, 'b') - top(t, 'a');
    await change(t, ['a', 'n', 'b'], ms: 100);
    expect(height(t), greaterThan(80));
    expect(height(t), lessThan(120));
    expect(top(t, 'b') - top(t, 'a'), greaterThan(before));
    await t.pumpAndSettle();
    expect(height(t), 120);
  });

  testWidgets('a removed row closes then is gone', (t) async {
    await pump(t, ['a', 'b', 'c']);
    await change(t, ['a', 'c'], ms: 100);
    expect(find.text('b'), findsOneWidget);
    expect(height(t), lessThan(120));
    expect(height(t), greaterThan(80));
    await t.pumpAndSettle();
    expect(find.text('b'), findsNothing);
    expect(height(t), 80);
  });

  testWidgets('a closing row takes no taps and has no semantics', (t) async {
    await pump(t, ['a', 'b']);
    await change(t, ['a'], ms: 100);
    T above<T extends Widget>(String row) => t.widget<T>(
      find.ancestor(of: find.text(row), matching: find.byType(T)).first,
    );
    expect(above<IgnorePointer>('b').ignoring, isTrue);
    expect(above<ExcludeSemantics>('b').excluding, isTrue);
    expect(above<IgnorePointer>('a first').ignoring, isFalse);
    expect(above<ExcludeSemantics>('a first').excluding, isFalse);
  });

  testWidgets('removed and put back while closing shows once', (t) async {
    await pump(t, ['a', 'b', 'c']);
    await change(t, ['a', 'c'], ms: 100);
    await change(t, ['a', 'b', 'c'], ms: 50);
    expect(t.takeException(), isNull);
    await t.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
    expect(height(t), 120);
    expect(top(t, 'a'), lessThan(top(t, 'b')));
    expect(top(t, 'b'), lessThan(top(t, 'c')));
  });

  testWidgets('two removals in a row settle right', (t) async {
    await pump(t, ['a', 'b', 'c', 'd']);
    await change(t, ['a', 'c', 'd'], ms: 100);
    await change(t, ['a', 'd'], ms: 100);
    expect(top(t, 'b'), lessThan(top(t, 'c')));
    await t.pumpAndSettle();
    expect(find.text('a first'), findsOneWidget);
    expect(find.text('d'), findsOneWidget);
    expect(height(t), 80);
  });

  testWidgets('the first row to stay becomes first', (t) async {
    await pump(t, ['a', 'b']);
    await change(t, ['b']);
    await t.pumpAndSettle();
    expect(find.text('b first'), findsOneWidget);
  });

  testWidgets('identity change swaps at once', (t) async {
    await pump(t, ['a', 'b']);
    await change(t, ['x'], to: 'two');
    expect(find.text('a first'), findsNothing);
    expect(height(t), 40);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('reorder does not animate', (t) async {
    await pump(t, ['a', 'b']);
    await change(t, ['b', 'a']);
    expect(height(t), 80);
    expect(top(t, 'b'), lessThan(top(t, 'a')));
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion is instant', (t) async {
    await pump(t, ['a', 'b'], reduceMotion: true);
    await change(t, ['b', 'n']);
    expect(find.text('a first'), findsNothing);
    expect(height(t), 80);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('emptied and refilled', (t) async {
    await pump(t, ['a']);
    await change(t, [], ms: 100);
    await change(t, ['a', 'b'], ms: 100);
    await t.pumpAndSettle();
    expect(height(t), 80);
    await change(t, []);
    await t.pumpAndSettle();
    expect(height(t), 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('reduced motion keeps the rows that stay', (t) async {
    await pump(t, ['a', 'b'], reduceMotion: true);
    Element row(String item) => t.element(find.byKey(Key('row-$item')));
    final a = row('a'), b = row('b');
    await change(t, ['a', 'b']);
    expect(row('a'), same(a));
    await change(t, ['n', 'b']);
    expect(row('b'), same(b));
    expect(find.byKey(const Key('row-a')), findsNothing);
    expect(height(t), 80);
  });
}
