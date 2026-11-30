import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  const thumb = Key('segmentedThumb');
  final changes = <int>[];

  Widget years({int initial = 2024, bool reduceMotion = false}) {
    changes.clear();
    var value = initial;
    return host(
      SizedBox(
        width: 330,
        child: StatefulBuilder(
          builder: (context, setState) => MSegmented<int>(
            segments: const [
              MSegment(2024, '2024'),
              MSegment(2025, '2025'),
              MSegment(2026, '2026'),
            ],
            value: value,
            onChanged: (v) {
              changes.add(v);
              setState(() => value = v);
            },
          ),
        ),
      ),
      reduceMotion: reduceMotion,
    );
  }

  double thumbX(WidgetTester t) => t.getCenter(find.byKey(thumb)).dx;
  double labelX(WidgetTester t, String s) => t.getCenter(find.text(s)).dx;

  testWidgets('thumb sits under the selected segment', (t) async {
    await t.pumpWidget(years(initial: 2025));
    expect(thumbX(t), closeTo(labelX(t, '2025'), 1));
    expect(t.getSize(find.byType(MSegmented<int>)).height, 44);
  });

  testWidgets('thumb slides', (t) async {
    await t.pumpWidget(years());
    final start = thumbX(t);
    await t.tap(find.text('2026'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    final middle = thumbX(t);
    await t.pumpAndSettle();
    final end = thumbX(t);
    expect(end, closeTo(labelX(t, '2026'), 1));
    expect(middle, greaterThan(start + 1));
    expect(middle, lessThan(end - 1));
  });

  testWidgets('reduce motion jumps', (t) async {
    await t.pumpWidget(years(reduceMotion: true));
    await t.tap(find.text('2026'));
    await t.pump();
    await t.pump();
    expect(thumbX(t), closeTo(labelX(t, '2026'), 1));
  });

  testWidgets('unknown value hides the thumb', (t) async {
    await t.pumpWidget(years(initial: 1999));
    expect(find.byKey(thumb), findsNothing);
  });

  testWidgets('selected segment is announced as selected', (t) async {
    await t.pumpWidget(years(initial: 2025));
    expect(
      t.getSemantics(find.text('2025')),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(t.getSemantics(find.text('2024')), isSemantics(isSelected: false));
  });

  testWidgets('tapping the selected segment does nothing', (t) async {
    await t.pumpWidget(years(initial: 2025));
    await t.tap(find.text('2025'));
    await t.pumpAndSettle();
    expect(changes, isEmpty);
  });

  testWidgets('six segments fit 320 px at text scale 1.6', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        MSegmented<int>(
          segments: const [
            MSegment(1, 'Tek'),
            MSegment(2, '2 taksit'),
            MSegment(3, '3 taksit'),
            MSegment(6, '6 taksit'),
            MSegment(9, '9 taksit'),
            MSegment(12, '12 taksit'),
          ],
          value: 1,
          onChanged: (_) {},
        ),
        textScale: 1.6,
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
