import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  final hostKey = GlobalKey<EntranceHostState>();

  Widget tiles(EntranceMode mode, {VoidCallback? onTap, String label = 'a'}) =>
      EntranceHost(
        key: hostKey,
        mode: mode,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Enter(
                order: i,
                child: GestureDetector(
                  onTap: i == 2 ? onTap : null,
                  child: SizedBox(
                    key: Key('t$i'),
                    width: 100,
                    height: 50,
                    child: Text('$label$i'),
                  ),
                ),
              ),
          ],
        ),
      );

  Future<List<Rect>> rest(WidgetTester t, EntranceMode mode) async {
    await t.pumpWidget(host(tiles(mode)));
    return [for (var i = 0; i < 3; i++) t.getRect(find.byKey(Key('t$i')))];
  }

  Future<void> play(WidgetTester t, [int ms = 0]) async {
    hostKey.currentState!.play();
    await t.pump();
    if (ms > 0) await t.pump(Duration(milliseconds: ms));
  }

  double opacity(WidgetTester t, int i) {
    final found = find.ancestor(
      of: find.byKey(Key('t$i')),
      matching: find.descendant(
        of: find.byType(Enter),
        matching: find.byType(Opacity),
      ),
    );
    return found.evaluate().isEmpty ? 1 : t.widget<Opacity>(found).opacity;
  }

  final animating = find.descendant(
    of: find.byType(Enter),
    matching: find.byWidgetPredicate((w) => w is Opacity || w is Transform),
  );

  test('mode follows the setting and reduced motion', () {
    expect(
      entranceModeOf(lively: true, reduceMotion: false),
      EntranceMode.lively,
    );
    expect(
      entranceModeOf(lively: false, reduceMotion: false),
      EntranceMode.fade,
    );
    expect(entranceModeOf(lively: true, reduceMotion: true), EntranceMode.off);
    expect(entranceModeOf(lively: false, reduceMotion: true), EntranceMode.off);
  });

  testWidgets('lively tiles enter one after another', (t) async {
    final rects = await rest(t, EntranceMode.lively);
    await play(t, 100);
    expect(opacity(t, 0), greaterThan(0));
    expect(opacity(t, 2), 0);
    // 140 ms wait for tile 2, then 100 ms into its spring.
    await t.pump(const Duration(milliseconds: 140));
    final dy = t.getRect(find.byKey(const Key('t2'))).top - rects[2].top;
    expect(dy, greaterThan(0));
    expect(dy, lessThan(17));
  });

  testWidgets('a lively tile overshoots then rests', (t) async {
    final rects = await rest(t, EntranceMode.lively);
    await play(t, 303);
    final scale = t.getRect(find.byKey(const Key('t0'))).width / 100;
    expect(scale, closeTo(0.965 + 0.035 * 1.124, 0.005));
    await t.pumpAndSettle();
    expect(animating, findsNothing);
    expect(t.getRect(find.byKey(const Key('t2'))), rects[2]);
  });

  testWidgets('fade mode fades all at once without moving', (t) async {
    final rects = await rest(t, EntranceMode.fade);
    await play(t, 100);
    final first = opacity(t, 0);
    expect(first, greaterThan(0));
    expect(first, lessThan(1));
    expect(opacity(t, 1), first);
    expect(opacity(t, 2), first);
    for (var i = 0; i < 3; i++) {
      expect(t.getRect(find.byKey(Key('t$i'))), rects[i]);
    }
    await t.pump(const Duration(milliseconds: 260));
    expect(opacity(t, 2), 1);
  });

  testWidgets('off mode shows tiles as they are', (t) async {
    await rest(t, EntranceMode.off);
    await play(t, 1);
    expect(animating, findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(animating, findsNothing);
  });

  testWidgets('a tile takes taps while it enters', (t) async {
    var taps = 0;
    await t.pumpWidget(host(tiles(EntranceMode.lively, onTap: () => taps++)));
    await play(t, 50);
    await t.tap(find.byKey(const Key('t2')), warnIfMissed: false);
    expect(taps, 1);
  });

  testWidgets('a rebuild does not replay', (t) async {
    await rest(t, EntranceMode.lively);
    await play(t);
    await t.pumpAndSettle();
    await t.pumpWidget(host(tiles(EntranceMode.lively, label: 'b')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('b0'), findsOneWidget);
    expect(animating, findsNothing);
  });

  testWidgets('finish ends a half-way intro at once', (t) async {
    final rects = await rest(t, EntranceMode.lively);
    await play(t, 100);
    hostKey.currentState!.finish();
    await t.pump();
    expect(animating, findsNothing);
    expect(t.getRect(find.byKey(const Key('t1'))), rects[1]);
  });

  testWidgets('a tile keeps its state through the intro', (t) async {
    await rest(t, EntranceMode.lively);
    final before = t.state(
      find.descendant(
        of: find.byType(Enter).first,
        matching: find.byType(RawGestureDetector),
      ),
    );
    await play(t, 100);
    await t.pumpAndSettle();
    expect(
      t.state(
        find.descendant(
          of: find.byType(Enter).first,
          matching: find.byType(RawGestureDetector),
        ),
      ),
      same(before),
    );
  });

  testWidgets('a trigger plays from the very first frame', (t) async {
    Widget at(int trigger) => host(
      EntranceHost(
        mode: EntranceMode.lively,
        trigger: trigger,
        child: const Enter(order: 2, child: SizedBox(key: Key('t'), height: 9)),
      ),
    );
    double shown() => t
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(const Key('t')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    await t.pumpWidget(at(1));
    expect(shown(), 0);
    await t.pumpAndSettle();
    await t.pumpWidget(at(2));
    expect(shown(), 0);
    await t.pumpAndSettle();
  });

  testWidgets('a tile built mid-intro joins it in step', (t) async {
    Widget page({required bool late}) => host(
      EntranceHost(
        key: hostKey,
        mode: EntranceMode.lively,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Enter(order: 0, child: SizedBox(key: Key('t0'), height: 9)),
            if (late)
              const Enter(
                order: 0,
                child: SizedBox(key: Key('late'), height: 9),
              ),
          ],
        ),
      ),
    );
    double shown(String key) => t
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(Key(key)),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    await t.pumpWidget(page(late: false));
    await play(t, 60);
    await t.pumpWidget(page(late: true));
    await t.pump(const Duration(milliseconds: 40));
    expect(shown('late'), shown('t0'));
    expect(shown('late'), greaterThan(0));
    await t.pumpAndSettle();
    expect(animating, findsNothing);
  });

  testWidgets('a high order starts by the cap', (t) async {
    await t.pumpWidget(
      host(
        EntranceHost(
          key: hostKey,
          mode: EntranceMode.lively,
          child: const Enter(
            order: 50,
            child: SizedBox(key: Key('t'), height: 9),
          ),
        ),
      ),
    );
    await play(t, 1400 + 100);
    final o = t
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(const Key('t')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect(o, greaterThan(0));
    await t.pumpAndSettle();
  });

  testWidgets('a mode change mid-intro does not make tiles jump', (t) async {
    await rest(t, EntranceMode.lively);
    await play(t, 100);
    final before = t.getRect(find.byKey(const Key('t0')));
    await t.pumpWidget(host(tiles(EntranceMode.fade)));
    await t.pump(const Duration(milliseconds: 1));
    final after = t.getRect(find.byKey(const Key('t0')));
    expect((after.top - before.top).abs(), lessThan(1));
    await t.pumpAndSettle();
    await play(t, 100);
    expect(
      find.descendant(of: find.byType(Enter), matching: find.byType(Transform)),
      findsNothing,
    );
    await t.pumpAndSettle();
  });

  testWidgets('progress follows the clock and is 1 at rest', (t) async {
    late EnterTiming timing;
    Widget page(EntranceMode mode) => host(
      EntranceHost(
        key: hostKey,
        mode: mode,
        child: Enter(
          order: 1,
          child: Builder(
            builder: (context) {
              timing = Enter.timingOf(context)!;
              return const SizedBox(height: 9);
            },
          ),
        ),
      ),
    );
    double p() => timing.progress(
      after: const Duration(milliseconds: 160),
      length: const Duration(milliseconds: 700),
    );
    await t.pumpWidget(page(EntranceMode.lively));
    expect(p(), 1);
    await play(t, 200);
    expect(p(), 0);
    await t.pump(const Duration(milliseconds: 400));
    expect(p(), inExclusiveRange(0, 1));
    await t.pumpAndSettle();
    expect(p(), 1);
    await t.pumpWidget(page(EntranceMode.fade));
    await play(t, 200);
    expect(p(), 1);
    await t.pumpAndSettle();
  });
}
