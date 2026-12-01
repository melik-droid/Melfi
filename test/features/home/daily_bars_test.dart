import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/home/home_parts.dart';

import '../../support/host.dart';

void main() {
  const line = Key('barsHairline');
  late int picked;

  Future<void> pump(WidgetTester t, {bool reduceMotion = false}) async {
    picked = 1;
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 297,
            child: DailyBars(
              daily: [for (var i = 0; i < 30; i++) i * 100],
              selected: picked,
              onPick: (day) => setState(() => picked = day),
              valueText: (day) => '$day',
            ),
          ),
        ),
        reduceMotion: reduceMotion,
      ),
    );
  }

  Offset day(WidgetTester t, int n) =>
      t.getCenter(find.byKey(ValueKey('bar$n')));

  testWidgets('no line at rest or after a tap', (t) async {
    await pump(t);
    expect(find.byKey(line), findsNothing);
    await t.tapAt(day(t, 12));
    await t.pumpAndSettle();
    expect(picked, 12);
    expect(find.byKey(line), findsNothing);
  });

  testWidgets('line follows the drag to the picked bar', (t) async {
    await pump(t);
    final finger = await t.startGesture(day(t, 5));
    await finger.moveBy(const Offset(40, 0));
    await t.pumpAndSettle();
    for (final to in [14, 25]) {
      await finger.moveTo(day(t, to));
      await t.pumpAndSettle();
      expect(picked, to);
      expect(
        t.getCenter(find.byKey(line)).dx,
        moreOrLessEquals(day(t, to).dx, epsilon: 0.5),
      );
    }
    final bars = t.getRect(find.byKey(const Key('dailyBars')));
    final rect = t.getRect(find.byKey(line));
    expect(rect.width, 1);
    expect(rect.top, bars.top - 4);
    expect(rect.bottom, bars.bottom + 2);
    await finger.up();
  });

  testWidgets('line moves over time', (t) async {
    await pump(t);
    final finger = await t.startGesture(day(t, 2));
    await finger.moveBy(const Offset(40, 0));
    await t.pumpAndSettle();
    final from = t.getCenter(find.byKey(line)).dx;
    await finger.moveTo(day(t, 25));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final mid = t.getCenter(find.byKey(line)).dx;
    expect(mid, greaterThan(from));
    expect(mid, lessThan(day(t, 25).dx - 1));
    await finger.up();
  });

  testWidgets('reduced motion puts the line there at once', (t) async {
    await pump(t, reduceMotion: true);
    final finger = await t.startGesture(day(t, 2));
    await finger.moveBy(const Offset(40, 0));
    await t.pump();
    await finger.moveTo(day(t, 25));
    await t.pump();
    await t.pump();
    expect(
      t.getCenter(find.byKey(line)).dx,
      moreOrLessEquals(day(t, 25).dx, epsilon: 0.5),
    );
    await finger.up();
  });

  testWidgets('line goes when the finger lifts', (t) async {
    await pump(t);
    final finger = await t.startGesture(day(t, 5));
    await finger.moveBy(const Offset(40, 0));
    await t.pump();
    expect(find.byKey(line), findsOneWidget);
    await finger.up();
    await t.pumpAndSettle();
    expect(find.byKey(line), findsNothing);
  });

  testWidgets('line goes when the drag is cancelled', (t) async {
    await pump(t);
    final finger = await t.startGesture(day(t, 5));
    await finger.moveBy(const Offset(40, 0));
    await t.pump();
    await finger.cancel();
    await t.pumpAndSettle();
    expect(find.byKey(line), findsNothing);
  });
}
