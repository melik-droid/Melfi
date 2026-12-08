import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/screen_frame.dart';
import 'package:melfi/features/tab_reselect.dart';

import '../support/host.dart';

void main() {
  late StateSetter set;
  late bool shown;
  late String label;

  Widget page({bool reduceMotion = false, bool lively = true}) => host(
    SizedBox(
      width: 400,
      height: 800,
      child: StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return TickerMode(
            enabled: shown,
            child: ScreenFrame(
              children: [
                Tile(order: 0, child: Text('${label}0')),
                Builder(
                  builder: (context) => Tile(
                    order: 1,
                    child: TextButton(
                      onPressed: () => showMelfiSheet<void>(
                        context,
                        SheetPage(
                          title: 'Sayfa',
                          builder: (_) => const Text('içerik'),
                        ),
                      ),
                      child: Text('${label}1'),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
    reduceMotion: reduceMotion,
    overrides: [
      initialPrefsProvider.overrideWithValue(AppPrefs(livelyIntro: lively)),
    ],
  );

  Future<void> open(
    WidgetTester t, {
    bool reduceMotion = false,
    bool lively = true,
  }) async {
    shown = true;
    label = 'a';
    await t.pumpWidget(page(reduceMotion: reduceMotion, lively: lively));
  }

  final entering = find.descendant(
    of: find.byType(Enter),
    matching: find.byWidgetPredicate((w) => w is Opacity || w is Transform),
  );

  Future<void> show(WidgetTester t, bool value) async {
    set(() => shown = value);
    await t.pump();
  }

  testWidgets('the first build plays the intro', (t) async {
    await open(t);
    await t.pump(const Duration(milliseconds: 100));
    expect(entering, findsWidgets);
    await t.pumpAndSettle();
    expect(entering, findsNothing);
  });

  testWidgets('showing the page again plays it again', (t) async {
    await open(t);
    await t.pumpAndSettle();
    await show(t, false);
    await t.pumpAndSettle();
    await show(t, true);
    await t.pump(const Duration(milliseconds: 100));
    expect(entering, findsWidgets);
  });

  testWidgets('leaving mid-intro finishes it at once', (t) async {
    await open(t);
    await t.pump(const Duration(milliseconds: 100));
    await show(t, false);
    await t.pump();
    expect(entering, findsNothing);
  });

  testWidgets('a reselect plays it again', (t) async {
    await open(t);
    await t.pumpAndSettle();
    ProviderScope.containerOf(t.element(find.byType(ScreenFrame)))
        .read(tabReselectProvider.notifier)
        .tap(0);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(entering, findsWidgets);
  });

  testWidgets('a rebuild does not replay', (t) async {
    await open(t);
    await t.pumpAndSettle();
    set(() => label = 'b');
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('b0'), findsOneWidget);
    expect(entering, findsNothing);
  });

  testWidgets('closing a sheet does not replay', (t) async {
    await open(t);
    await t.pumpAndSettle();
    await t.tap(find.text('a1'));
    await t.pumpAndSettle();
    expect(find.text('içerik'), findsOneWidget);
    Navigator.of(t.element(find.text('içerik'))).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(entering, findsNothing);
    await t.pumpAndSettle();
  });

  testWidgets('reduced motion never plays', (t) async {
    await open(t, reduceMotion: true);
    await t.pump(const Duration(milliseconds: 100));
    expect(entering, findsNothing);
  });

  testWidgets('with the setting off the page only fades', (t) async {
    await open(t, lively: false);
    final rest = t.getRect(find.text('a0'));
    await t.pump(const Duration(milliseconds: 100));
    final fading = t.widget<Opacity>(
      find
          .descendant(of: find.byType(Enter), matching: find.byType(Opacity))
          .first,
    );
    expect(fading.opacity, greaterThan(0));
    expect(fading.opacity, lessThan(1));
    expect(t.getRect(find.text('a0')), rest);
    expect(
      find.descendant(of: find.byType(Enter), matching: find.byType(Transform)),
      findsNothing,
    );
  });

  testWidgets('switching the setting does not replay the open page', (t) async {
    await open(t);
    await t.pumpAndSettle();
    await t.pumpWidget(page(lively: false));
    await t.pump(const Duration(milliseconds: 100));
    expect(entering, findsNothing);
  });

  test('pane orders alternate rows of the main area with the side', () {
    expect(
      paneOrders(
        [
          ['month'],
          ['budget', 'today'],
          ['where'],
        ],
        ['accounts', 'cards', 'pending', 'next'],
      ),
      {
        'month': 0,
        'accounts': 1,
        'budget': 2,
        'today': 3,
        'cards': 4,
        'where': 5,
        'pending': 6,
        'next': 7,
      },
    );
    // What is missing leaves no gap.
    expect(
      paneOrders(
        [
          ['month'],
          ['today'],
        ],
        ['next'],
      ),
      {'month': 0, 'next': 1, 'today': 2},
    );
  });

  group('panes', () {
    Future<void> panes(
      WidgetTester t, {
      double width = 1248,
      double mainHeight = 200,
      double sideHeight = 200,
    }) async {
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        host(
          WideLayout(
            allowed: true,
            child: SizedBox(
              width: width,
              height: 800,
              child: ScreenFrame(
                side: [
                  Tile(
                    key: const Key('side0'),
                    order: 1,
                    child: SizedBox(height: sideHeight),
                  ),
                  const Tile(key: Key('side1'), child: SizedBox(height: 40)),
                ],
                children: [
                  Tile(
                    key: const Key('main0'),
                    order: 0,
                    child: SizedBox(height: mainHeight),
                  ),
                  const Tile(key: Key('main1'), child: SizedBox(height: 40)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final side = find.byKey(const Key('sidePane'));
    final main = find.byKey(const Key('mainPane'));
    double top(WidgetTester t, String key) =>
        t.getTopLeft(find.byKey(Key(key))).dy;

    testWidgets('the side column is 360 at 1200 of content and 300 at 840', (
      t,
    ) async {
      await panes(t);
      await t.pumpAndSettle();
      expect(t.getSize(side).width, 360 + 24);
      await panes(t, width: 888);
      await t.pumpAndSettle();
      expect(t.getSize(side).width, 300 + 24);
    });

    testWidgets('the main area scrolls and the side stays', (t) async {
      await panes(t, mainHeight: 3000);
      await t.pumpAndSettle();
      final sideTop = top(t, 'side0');
      final mainTop = top(t, 'main0');
      await t.drag(main, const Offset(0, -400));
      await t.pumpAndSettle();
      expect(top(t, 'main0'), lessThan(mainTop));
      expect(top(t, 'side0'), sideTop);
    });

    testWidgets('a tall side column scrolls on its own', (t) async {
      await panes(t, sideHeight: 2000);
      await t.pumpAndSettle();
      final sideTop = top(t, 'side0');
      final mainTop = top(t, 'main0');
      await t.drag(side, const Offset(0, -400));
      await t.pumpAndSettle();
      expect(top(t, 'side0'), lessThan(sideTop));
      expect(top(t, 'main0'), mainTop);
    });

    testWidgets('the wheel over a short side column scrolls the main area', (
      t,
    ) async {
      await panes(t, mainHeight: 3000);
      await t.pumpAndSettle();
      final mainTop = top(t, 'main0');
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      final over = t.getCenter(find.byKey(const Key('side0')));
      await t.sendEventToBinding(pointer.hover(over));
      await t.sendEventToBinding(pointer.scroll(const Offset(0, 300)));
      await t.pumpAndSettle();
      expect(top(t, 'main0'), lessThan(mainTop));
    });

    testWidgets('the wheel over a tall side column scrolls the side', (
      t,
    ) async {
      await panes(t, mainHeight: 3000, sideHeight: 2000);
      await t.pumpAndSettle();
      final mainTop = top(t, 'main0');
      final sideTop = top(t, 'side0');
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      final over = t.getCenter(find.byKey(const Key('sidePane')));
      await t.sendEventToBinding(pointer.hover(over));
      await t.sendEventToBinding(pointer.scroll(const Offset(0, 300)));
      await t.pumpAndSettle();
      expect(top(t, 'side0'), lessThan(sideTop));
      expect(top(t, 'main0'), mainTop);
    });

    testWidgets('a side column under 840 of content is a mistake', (t) async {
      await panes(t, width: 800);
      expect(t.takeException(), isAssertionError);
    });

    testWidgets('the main scrollbar sits at the window edge', (t) async {
      await panes(t, mainHeight: 3000);
      await t.pumpAndSettle();
      final bar = find.ancestor(
        of: find.byKey(const Key('mainPane')),
        matching: find.byType(Scrollbar),
      );
      expect(bar, findsOneWidget);
      expect(t.getRect(bar).right, 1248);
    });

    testWidgets('a tab reselect scrolls both panes to the top', (t) async {
      await panes(t, mainHeight: 3000, sideHeight: 2000);
      await t.pumpAndSettle();
      final sideTop = top(t, 'side0');
      final mainTop = top(t, 'main0');
      await t.drag(main, const Offset(0, -400));
      await t.drag(side, const Offset(0, -400));
      await t.pumpAndSettle();
      ProviderScope.containerOf(t.element(find.byType(ScreenFrame)))
          .read(tabReselectProvider.notifier)
          .tap(0);
      await t.pumpAndSettle();
      expect(top(t, 'main0'), mainTop);
      expect(top(t, 'side0'), sideTop);
    });

    testWidgets('the intro plays across both panes', (t) async {
      await panes(t);
      await t.pump(const Duration(milliseconds: 60));
      for (final key in ['main0', 'side0']) {
        expect(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byWidgetPredicate(
              (w) => w is Opacity && w.opacity < 1,
            ),
          ),
          findsWidgets,
          reason: key,
        );
      }
      await t.pumpAndSettle();
      expect(entering, findsNothing);
    });
  });
}
