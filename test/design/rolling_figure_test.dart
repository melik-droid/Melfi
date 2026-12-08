import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

const style = TextStyle(fontSize: 20);

void main() {
  late StateSetter set;
  late String text;

  Future<void> pump(
    WidgetTester t,
    String first, {
    bool reduceMotion = false,
    double textScale = 1,
  }) async {
    text = first;
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return RollingFigure(text, style: style);
          },
        ),
        reduceMotion: reduceMotion,
        textScale: textScale,
      ),
    );
  }

  Future<void> change(WidgetTester t, String next, [int ms = 0]) async {
    set(() => text = next);
    await t.pump();
    if (ms > 0) await t.pump(Duration(milliseconds: ms));
  }

  final figure = find.byType(RollingFigure);
  Finder inFigure(String s) =>
      find.descendant(of: figure, matching: find.text(s));
  int texts(WidgetTester t) => t
      .widgetList(find.descendant(of: figure, matching: find.byType(Text)))
      .length;

  testWidgets('first build is one text', (t) async {
    await pump(t, '₺32.460');
    expect(texts(t), 1);
    expect(inFigure('₺32.460'), findsOneWidget);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('settled after a change is one text with the new value', (
    t,
  ) async {
    await pump(t, '₺32.460');
    await change(t, '₺32.370', 100);
    expect(texts(t), greaterThan(1));
    await t.pumpAndSettle();
    expect(texts(t), 1);
    expect(inFigure('₺32.370'), findsOneWidget);
  });

  testWidgets('an unchanged digit does not move', (t) async {
    await pump(t, '₺32.460');
    await change(t, '₺32.370', 50);
    final early = t.getRect(inFigure('3').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(t.getRect(inFigure('3').first), early);
    // The changing one is on its way.
    final moving = t.getTopLeft(inFigure('6').first).dy;
    await t.pump(const Duration(milliseconds: 100));
    expect(
      inFigure('6').evaluate().isEmpty ||
          t.getTopLeft(inFigure('6').first).dy != moving,
      isTrue,
    );
  });

  testWidgets('length and sign change settle', (t) async {
    await pump(t, '₺90');
    await change(t, '−₺1.250', 200);
    expect(t.takeException(), isNull);
    await t.pumpAndSettle();
    expect(inFigure('−₺1.250'), findsOneWidget);
    await change(t, '₺5', 200);
    await t.pumpAndSettle();
    expect(inFigure('₺5'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  List<String?> shown(WidgetTester t) => [
    for (final e
        in find.descendant(of: figure, matching: find.byType(Text)).evaluate())
      (e.widget as Text).data,
  ];

  testWidgets('hiding rolls the digits into stars', (t) async {
    await pump(t, '₺32.460');
    await change(t, '₺***', 60);
    // On the way, digits and stars are both there; ₺ stays put.
    expect(shown(t), contains('*'));
    expect(
      shown(t).where((s) => s != null && RegExp(r'\d').hasMatch(s)),
      isNotEmpty,
    );
    await t.pumpAndSettle();
    expect(inFigure('₺***'), findsOneWidget);
    expect(texts(t), 1);
  });

  testWidgets('showing rolls the stars back into digits', (t) async {
    await pump(t, '−₺***');
    await change(t, '−₺1.250', 60);
    expect(shown(t), contains('*'));
    expect(shown(t), contains('−₺'));
    await t.pumpAndSettle();
    expect(inFigure('−₺1.250'), findsOneWidget);
    expect(texts(t), 1);
  });

  testWidgets('the width moves from the old text to the new', (t) async {
    await pump(t, '₺***');
    final hidden = t.getSize(figure).width;
    await change(t, '₺1.234.567');
    await t.pumpAndSettle();
    final plain = t.getSize(figure).width;
    await change(t, '₺***');
    expect(t.getSize(figure).width, moreOrLessEquals(plain, epsilon: 0.5));
    await t.pump(const Duration(milliseconds: 250));
    final mid = t.getSize(figure).width;
    expect(mid, lessThan(plain));
    expect(mid, greaterThan(hidden));
    await t.pumpAndSettle();
    expect(t.getSize(figure).width, moreOrLessEquals(hidden, epsilon: 0.5));
  });

  testWidgets('reduced motion hides at once', (t) async {
    await pump(t, '₺32.460', reduceMotion: true);
    await change(t, '₺***');
    expect(texts(t), 1);
    expect(inFigure('₺***'), findsOneWidget);
  });

  testWidgets('semantics read the hidden value mid-roll', (t) async {
    final handle = t.ensureSemantics();
    await pump(t, '₺32.460');
    await change(t, '₺***', 60);
    expect(find.bySemanticsLabel('₺***'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('reduced motion changes at once', (t) async {
    await pump(t, '₺32.460', reduceMotion: true);
    await change(t, '₺32.370');
    expect(texts(t), 1);
    expect(inFigure('₺32.370'), findsOneWidget);
  });

  testWidgets('a second change mid-roll ends on the last value', (t) async {
    await pump(t, '₺100');
    await change(t, '₺900', 200);
    final mid = [
      for (final e
          in find
              .descendant(of: figure, matching: find.byType(Text))
              .evaluate())
        (e.widget as Text).data,
    ];
    await change(t, '₺500');
    // It goes on from the digits on screen, not from the old target.
    final after = [
      for (final e
          in find
              .descendant(of: figure, matching: find.byType(Text))
              .evaluate())
        (e.widget as Text).data,
    ];
    expect(after, mid);
    await t.pumpAndSettle();
    expect(inFigure('₺500'), findsOneWidget);
  });

  testWidgets('semantics read the new value mid-roll', (t) async {
    final handle = t.ensureSemantics();
    await pump(t, '₺100');
    await change(t, '₺900', 200);
    expect(find.bySemanticsLabel('₺900'), findsOneWidget);
    expect(find.bySemanticsLabel('9'), findsNothing);
    handle.dispose();
  });

  for (final scale in [1.0, 1.6]) {
    testWidgets('keeps the size of the plain text at scale $scale', (t) async {
      await pump(t, '₺11.111', textScale: scale);
      final plain = t.getSize(figure);
      await change(t, '₺88.888', 100);
      final rolling = t.getSize(figure);
      expect(rolling.width, moreOrLessEquals(plain.width, epsilon: 0.5));
      expect(rolling.height, moreOrLessEquals(plain.height, epsilon: 0.5));
      await t.pumpAndSettle();
      expect(
        t.getSize(figure).width,
        moreOrLessEquals(plain.width, epsilon: 0.5),
      );
    });
  }

  testWidgets('a baseline row stays put while the figure rolls', (t) async {
    late StateSetter update;
    var value = '₺1.000';
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    RollingFigure(value, style: const TextStyle(fontSize: 36)),
                    const Text('/ limit', style: TextStyle(fontSize: 14)),
                  ],
                ),
                const Text('altta'),
              ],
            );
          },
        ),
      ),
    );
    final limit = t.getTopLeft(find.text('/ limit')).dy;
    final below = t.getTopLeft(find.text('altta')).dy;
    update(() => value = '₺9.999');
    await t.pump();
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 70));
      expect(t.getTopLeft(find.text('/ limit')).dy, limit, reason: 'frame $i');
      expect(t.getTopLeft(find.text('altta')).dy, below, reason: 'frame $i');
    }
  });

  group('the intro', () {
    final hostKey = GlobalKey<EntranceHostState>();
    final wheels = find.descendant(of: figure, matching: find.byType(ClipRect));

    Future<void> playIn(WidgetTester t, EntranceMode mode, String value) async {
      await t.pumpWidget(
        host(
          EntranceHost(
            key: hostKey,
            mode: mode,
            child: Enter(order: 0, child: RollingFigure(value, style: style)),
          ),
        ),
      );
      hostKey.currentState!.play();
      await t.pump();
      await t.pump(const Duration(milliseconds: 260));
    }

    testWidgets('an amount rolls in from zero', (t) async {
      await playIn(t, EntranceMode.lively, '₺28.400');
      expect(wheels, findsWidgets);
      await t.pumpAndSettle();
      expect(wheels, findsNothing);
      expect(find.text('₺28.400'), findsOneWidget);
    });

    testWidgets('a change before the roll starts ends on the new value', (
      t,
    ) async {
      String value = '₺28.400';
      late StateSetter setValue;
      await t.pumpWidget(
        host(
          EntranceHost(
            key: hostKey,
            mode: EntranceMode.lively,
            child: Enter(
              order: 0,
              child: StatefulBuilder(
                builder: (context, setState) {
                  setValue = setState;
                  return RollingFigure(value, style: style);
                },
              ),
            ),
          ),
        ),
      );
      hostKey.currentState!.play();
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      setValue(() => value = '₺30.500');
      await t.pump();
      await t.pumpAndSettle();
      expect(wheels, findsNothing);
      expect(find.text('₺30.500'), findsOneWidget);
    });

    testWidgets('finishing the intro shows the value at once', (t) async {
      await playIn(t, EntranceMode.lively, '₺28.400');
      expect(wheels, findsWidgets);
      hostKey.currentState!.finish();
      await t.pump();
      expect(wheels, findsNothing);
      expect(find.text('₺28.400'), findsOneWidget);
    });

    testWidgets('hidden amounts do not roll in', (t) async {
      await playIn(t, EntranceMode.lively, '₺***');
      expect(wheels, findsNothing);
    });

    testWidgets('fade mode does not roll', (t) async {
      await playIn(t, EntranceMode.fade, '₺28.400');
      expect(wheels, findsNothing);
    });
  });
}
