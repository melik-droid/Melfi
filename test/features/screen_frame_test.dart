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
}
