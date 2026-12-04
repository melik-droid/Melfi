import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/home/month_chart.dart';
import 'package:melfi/features/ledger/ledger_model.dart';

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

  testWidgets('a tap shows the tip until a tap elsewhere', (t) async {
    await pump(t);
    final tip = find.byKey(const Key('chartTip'));
    expect(tip, findsNothing);
    await t.tapAt(day(t, 12));
    await t.pumpAndSettle();
    expect(find.descendant(of: tip, matching: find.text('12')), findsOneWidget);
    await t.tapAt(Offset.zero);
    await t.pumpAndSettle();
    expect(tip, findsNothing);
  });

  testWidgets('keyboard focus shows the line and the tip', (t) async {
    await pump(t);
    final tip = find.byKey(const Key('chartTip'));
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('barsRing')), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(picked, 2);
    expect(find.byKey(line), findsOneWidget);
    expect(find.descendant(of: tip, matching: find.text('2')), findsOneWidget);
  });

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

  group('the month chart', () {
    final hostKey = GlobalKey<EntranceHostState>();
    final nov = YearMonth(2026, 11);

    MonthLedger ledger({
      List<int>? daily,
      List<int> cumulative = const [100000, 70000, 120000],
      List<int>? previous,
    }) => MonthLedger(
      month: nov,
      moves: const [],
      totals: const MonthTotals(),
      daily: daily ?? [for (var i = 0; i < 30; i++) i < 3 ? 10000 : 0],
      compare: MonthCompare(
        month: YearMonth(2026, 10),
        day: 3,
        previous: const MonthTotals(),
      ),
      cumulative: cumulative,
      previousCumulative: previous ?? [for (var i = 0; i < 31; i++) i * 1000],
    );

    late StateSetter set;
    late MonthLedger shown;
    late int pickedDay;

    Future<void> chart(
      WidgetTester t, {
      required ChartMode mode,
      MonthLedger? of,
      AppPrefs prefs = const AppPrefs(),
      EntranceMode intro = EntranceMode.off,
    }) async {
      shown = of ?? ledger();
      pickedDay = 2;
      await t.pumpWidget(
        host(
          EntranceHost(
            key: hostKey,
            mode: intro,
            child: Enter(
              order: 0,
              child: StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return SizedBox(
                    width: 297,
                    child: MonthChart(
                      ledger: shown,
                      mode: mode,
                      selectedDay: pickedDay,
                      onPickDay: (d) => setState(() => pickedDay = d),
                      prefs: prefs,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    CumulativePainter painter(WidgetTester t) =>
        t
                .widget<CustomPaint>(
                  find
                      .descendant(
                        of: find.byKey(const Key('cumulativeChart')),
                        matching: find.byType(CustomPaint),
                      )
                      .first,
                )
                .painter!
            as CumulativePainter;

    double barTall(WidgetTester t, int n) =>
        t.getRect(find.byKey(ValueKey('bar$n'))).height;

    testWidgets('bars grow in one after another', (t) async {
      await chart(t, mode: ChartMode.daily, intro: EntranceMode.lively);
      hostKey.currentState!.play();
      await t.pump();
      await t.pump(const Duration(milliseconds: 160 + 60));
      expect(barTall(t, 1), greaterThan(0));
      expect(barTall(t, 1), lessThan(barHeight(10000)));
      expect(barTall(t, 3), lessThan(barTall(t, 1)));
      await t.pumpAndSettle();
      expect(barTall(t, 3), barHeight(10000));
    });

    testWidgets('future days are stubs', (t) async {
      await chart(t, mode: ChartMode.daily);
      expect(t.getSize(find.byKey(const ValueKey('bar4'))).height, 1);
      expect(
        t.getSize(find.byKey(const ValueKey('bar3'))).height,
        barHeight(10000),
      );
    });

    testWidgets('a capped bar has a notch', (t) async {
      await chart(
        t,
        mode: ChartMode.daily,
        of: ledger(daily: [500000, 10000, for (var i = 2; i < 30; i++) 0]),
      );
      expect(find.byKey(const Key('capMark1')), findsOneWidget);
      expect(find.byKey(const Key('capMark2')), findsNothing);
    });

    testWidgets('a rebuild with the same line starts no animation', (t) async {
      await chart(t, mode: ChartMode.cumulative);
      await t.pumpAndSettle();
      // Same values, new lists: a parent rebuild, not new data.
      set(
        () => shown = ledger(
          cumulative: [...shown.cumulative],
          previous: [...shown.previousCumulative],
        ),
      );
      await t.pump();
      expect(t.hasRunningAnimations, isFalse);
    });

    testWidgets('new values still move the line', (t) async {
      await chart(t, mode: ChartMode.cumulative);
      await t.pumpAndSettle();
      set(() => shown = ledger(cumulative: const [100000, 70000, 150000]));
      await t.pump();
      expect(t.hasRunningAnimations, isTrue);
      await t.pumpAndSettle();
      expect(painter(t).series.last, 150000);
    });

    testWidgets('the cumulative line ends in a dot at today', (t) async {
      await chart(t, mode: ChartMode.cumulative);
      final p = painter(t);
      expect(p.series, [100000, 70000, 120000]);
      expect(p.days, 30);
      expect(p.dotAlpha, 1);
    });

    testWidgets("the previous month is dashed and cut at this month's length", (
      t,
    ) async {
      await chart(t, mode: ChartMode.cumulative);
      expect(painter(t).previous.length, 30);
    });

    testWidgets('an empty month draws a flat line', (t) async {
      await chart(
        t,
        mode: ChartMode.cumulative,
        of: ledger(cumulative: const [0, 0, 0], previous: const []),
      );
      expect(painter(t).range, (-1.0, 1.0));
    });

    Future<TestGesture> scrubTo(WidgetTester t, double dx) async {
      final area = t.getRect(find.byKey(const Key('cumulativeChart')));
      final finger = await t.startGesture(
        area.centerLeft + const Offset(150, 0),
      );
      await finger.moveBy(const Offset(20, 0));
      await t.pump();
      await finger.moveTo(Offset(area.left + dx, area.center.dy));
      await t.pumpAndSettle();
      return finger;
    }

    testWidgets(
      'scrubbing shows the tip with this month, last month and the difference',
      (t) async {
        await chart(t, mode: ChartMode.cumulative);
        expect(find.byKey(const Key('chartTip')), findsNothing);
        final finger = await scrubTo(t, 25);
        expect(pickedDay, 3);
        final tip = find.byKey(const Key('chartTip'));
        expect(
          find.descendant(of: tip, matching: find.text('3 Kasım')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tip, matching: find.text('Bu ay ₺1.200')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: tip,
            matching: find.text('Ekim ₺20 · fark +₺1.180'),
          ),
          findsOneWidget,
        );
        await finger.up();
        await t.pumpAndSettle();
        // The last picked day stays readable until a tap elsewhere.
        expect(tip, findsOneWidget);
        await t.tapAt(Offset.zero);
        await t.pumpAndSettle();
        expect(tip, findsNothing);
      },
    );

    testWidgets('the tip stays inside the chart at both ends', (t) async {
      await chart(t, mode: ChartMode.cumulative);
      final area = t.getRect(find.byKey(const Key('cumulativeChart')));
      for (final dx in [1.0, 296.0]) {
        final finger = await scrubTo(t, dx);
        final tip = t.getRect(find.byKey(const Key('chartTip')));
        expect(tip.left, greaterThanOrEqualTo(area.left));
        expect(tip.right, lessThanOrEqualTo(area.right));
        await finger.up();
        await t.pumpAndSettle();
      }
    });

    testWidgets('the daily tip names the day and its spending', (t) async {
      await chart(t, mode: ChartMode.daily);
      final area = t.getRect(find.byKey(const Key('dailyBars')));
      final finger = await t.startGesture(area.centerLeft + const Offset(2, 0));
      await finger.moveBy(const Offset(20, 0));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('chartTip')),
          matching: find.text('3 Kasım · ₺100'),
        ),
        findsOneWidget,
      );
      await finger.up();
    });

    testWidgets('hidden amounts show no digit in the tip', (t) async {
      await chart(
        t,
        mode: ChartMode.cumulative,
        prefs: const AppPrefs(hideAmounts: true),
      );
      final finger = await scrubTo(t, 25);
      final texts = t.widgetList<Text>(
        find.descendant(
          of: find.byKey(const Key('chartTip')),
          matching: find.byType(Text),
        ),
      );
      for (final text in texts.skip(1)) {
        expect(text.data, isNot(matches(RegExp(r'\d'))));
      }
      await finger.up();
    });

    testWidgets('hovering shows the tip', (t) async {
      await chart(t, mode: ChartMode.cumulative);
      final area = t.getRect(find.byKey(const Key('cumulativeChart')));
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(area.centerLeft + const Offset(25, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('chartTip')), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('chartTip')), findsNothing);
    });

    testWidgets('a new movement moves the line without replaying', (t) async {
      await chart(t, mode: ChartMode.cumulative, intro: EntranceMode.lively);
      hostKey.currentState!.play();
      await t.pump();
      await t.pumpAndSettle();
      expect(painter(t).reveal, 1);
      set(() => shown = ledger(cumulative: const [100000, 70000, 20000]));
      await t.pump();
      await t.pump(Motion.fold ~/ 2);
      expect(painter(t).reveal, 1);
      expect(painter(t).series.last, inExclusiveRange(20000, 120000));
      await t.pumpAndSettle();
      expect(painter(t).series.last, 20000);
    });

    testWidgets('the line draws in from the left', (t) async {
      await chart(t, mode: ChartMode.cumulative, intro: EntranceMode.lively);
      hostKey.currentState!.play();
      await t.pump();
      await t.pump(const Duration(milliseconds: 160 + 500));
      expect(painter(t).reveal, inExclusiveRange(0, 1));
      expect(painter(t).dotAlpha, 0);
      await t.pumpAndSettle();
    });
  });
}
