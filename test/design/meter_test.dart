import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  final hostKey = GlobalKey<EntranceHostState>();

  Widget inIntro(Widget child, {EntranceMode mode = EntranceMode.lively}) =>
      host(
        EntranceHost(
          key: hostKey,
          mode: mode,
          child: Enter(order: 0, child: child),
        ),
      );

  Future<void> play(WidgetTester t, int ms) async {
    hostKey.currentState!.play();
    await t.pump();
    await t.pump(Duration(milliseconds: ms));
  }

  T painter<T>(WidgetTester t, Type meter) =>
      t
              .widget<CustomPaint>(
                find
                    .descendant(
                      of: find.byType(meter),
                      matching: find.byType(CustomPaint),
                    )
                    .first,
              )
              .painter!
          as T;

  double ring(WidgetTester t) =>
      painter<MeterRingPainter>(t, MeterRing).shownShare;

  const red = Color(0xFFFF0000);

  testWidgets('a ring sweeps in from zero', (t) async {
    await t.pumpWidget(inIntro(const MeterRing(share: 0.6, color: red)));
    expect(ring(t), 0.6);
    await play(t, 100);
    expect(ring(t), 0);
    await t.pump(const Duration(milliseconds: 360));
    expect(ring(t), inExclusiveRange(0, 0.6));
    await t.pumpAndSettle();
    expect(ring(t), 0.6);
  });

  testWidgets('a ring shows its share at once with the setting off', (t) async {
    await t.pumpWidget(
      inIntro(const MeterRing(share: 0.6, color: red), mode: EntranceMode.fade),
    );
    await play(t, 100);
    expect(ring(t), 0.6);
    await t.pumpAndSettle();
  });

  testWidgets('a share change moves over fold', (t) async {
    await t.pumpWidget(host(const MeterRing(share: 0.2, color: red)));
    await t.pumpWidget(host(const MeterRing(share: 0.8, color: red)));
    await t.pump();
    await t.pump(Motion.fold ~/ 2);
    expect(ring(t), inExclusiveRange(0.2, 0.8));
    await t.pumpAndSettle();
    expect(ring(t), 0.8);
  });

  testWidgets('an empty share draws only the track', (t) async {
    await t.pumpWidget(host(const MeterRing(share: 0, color: red)));
    expect(ring(t), 0);
    await t.pumpWidget(host(const MeterRing(share: 1.7, color: red)));
    await t.pumpAndSettle();
    expect(ring(t), 1);
  });

  testWidgets('a bar fills in', (t) async {
    await t.pumpWidget(
      inIntro(
        const SizedBox(width: 100, child: MeterBar(share: 0.5, color: red)),
      ),
    );
    await play(t, 100);
    expect(painter<MeterBarPainter>(t, MeterBar).shownShare, 0);
    await t.pumpAndSettle();
    expect(painter<MeterBarPainter>(t, MeterBar).shownShare, 0.5);
  });

  testWidgets('split parts keep their order and skip zeros', (t) async {
    const blue = Color(0xFF0000FF);
    const green = Color(0xFF00FF00);
    await t.pumpWidget(
      host(
        const SizedBox(
          width: 104,
          child: SplitBar(parts: [3, 0, 1], colors: [red, blue, green]),
        ),
      ),
    );
    final segments = painter<SplitBarPainter>(
      t,
      SplitBar,
    ).segments(const Size(104, 8));
    expect([for (final s in segments) s.$3], [red, green]);
    // 104 px less one 2 px gap, split 3 : 1.
    expect(segments[0].$2 - segments[0].$1, closeTo(76.5, 0.01));
    expect(segments[1].$1, closeTo(78.5, 0.01));
    expect(segments[1].$2, closeTo(104, 0.01));
  });
}
