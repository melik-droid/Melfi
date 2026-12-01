import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/ledger/month_picker.dart';

import '../../support/ledger.dart';

void main() {
  Future<ProviderContainer> openPicker(
    WidgetTester t, {
    Map<YearMonth, MonthTotals>? totals,
    YearMonth? initialSelected,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final moves = FakeMoves(totals: totals);
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(prefs: prefs, moves: moves),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: ToastHost(child: app!),
          ),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => MButton(
                  label: 'Aç',
                  onPressed: () => openMonthPicker(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();

    final container = ProviderScope.containerOf(
      t.element(find.byType(Scaffold)),
    );
    if (initialSelected != null) {
      // Subscribe to totals and pump so monthRangeProvider has the full range
      // before setting the initial selected month.
      final sub = container.listen(monthTotalsProvider, (_, _) {});
      addTearDown(sub.close);
      await t.pump();
      container.read(selectedMonthProvider.notifier).show(initialSelected);
      await t.pump();
    }

    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
    return container;
  }

  Future<void> withSemantics(
    WidgetTester t,
    Future<void> Function() body,
  ) async {
    final sem = t.ensureSemantics();
    try {
      await body();
    } finally {
      sem.dispose();
    }
  }

  testWidgets("cells show the month's expense in short form", (t) async {
    await withSemantics(t, () async {
      final container = await openPicker(
        t,
        totals: {
          YearMonth(2026, 9): const MonthTotals(expense: 295000),
          YearMonth(2026, 11): const MonthTotals(expense: 1240000),
        },
      );

      expect(find.text('Ay seç'), findsOneWidget);
      expect(find.text('Kas'), findsOneWidget);
      expect(find.text('12,4 B'), findsOneWidget);
      expect(find.text('Eyl'), findsOneWidget);
      expect(find.text('3 B'), findsOneWidget);

      // Cell semantics include the full month title and formatted expense.
      final sepNode = t.getSemantics(
        find.bySemanticsLabel('Eylül 2026, gider ₺2.950'),
      );
      expect(sepNode.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      expect(sepNode.flagsCollection.isSelected.toBoolOrNull(), isFalse);

      final novNode = t.getSemantics(
        find.bySemanticsLabel('Kasım 2026, gider ₺12.400'),
      );
      expect(novNode.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      expect(novNode.flagsCollection.isSelected.toBoolOrNull(), isTrue);

      // Cells are 56 px high and the viewed month is text filled with bg text.
      expect(
        t.getSize(find.bySemanticsLabel('Kasım 2026, gider ₺12.400')).height,
        56,
      );
      final novText = t.widget<Text>(find.text('Kas'));
      expect(novText.style?.color, MelfiColors.light.bg);

      // October is empty inside the range: shows — and can be picked.
      final octCell = find.bySemanticsLabel('Ekim 2026');
      expect(octCell, findsOneWidget);
      expect(
        find.descendant(of: octCell, matching: find.text('—')),
        findsOneWidget,
      );
      expect(
        t.getSemantics(octCell).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );

      await t.tap(octCell);
      await t.pumpAndSettle();
      expect(container.read(viewedMonthProvider), YearMonth(2026, 10));
      expect(find.text('Ay seç'), findsNothing);
    });
  });

  testWidgets(
    'months before the first record and after this month are disabled',
    (t) async {
      await withSemantics(t, () async {
        final container = await openPicker(
          t,
          totals: {
            YearMonth(2026, 9): const MonthTotals(expense: 295000),
            YearMonth(2026, 11): const MonthTotals(expense: 1240000),
          },
        );

        final augCell = find.bySemanticsLabel('Ağustos 2026');
        final decCell = find.bySemanticsLabel('Aralık 2026');

        expect(
          t.getSemantics(augCell).flagsCollection.isEnabled.toBoolOrNull(),
          isFalse,
        );
        expect(
          t.getSemantics(decCell).flagsCollection.isEnabled.toBoolOrNull(),
          isFalse,
        );

        expect(
          t.widget<Text>(find.text('Ağu')).style?.color,
          MelfiColors.light.disabled,
        );
        expect(
          t.widget<Text>(find.text('Ara')).style?.color,
          MelfiColors.light.disabled,
        );

        await t.tap(augCell);
        await t.pumpAndSettle();
        expect(container.read(viewedMonthProvider), YearMonth(2026, 11));
        expect(find.text('Ay seç'), findsOneWidget);

        await t.tap(decCell);
        await t.pumpAndSettle();
        expect(container.read(viewedMonthProvider), YearMonth(2026, 11));
        expect(find.text('Ay seç'), findsOneWidget);
      });
    },
  );

  testWidgets('picking a month selects it and closes', (t) async {
    final container = await openPicker(
      t,
      totals: {
        YearMonth(2026, 8): const MonthTotals(expense: 500000),
        YearMonth(2026, 11): const MonthTotals(expense: 1240000),
      },
    );

    await t.tap(find.text('Ağu'));
    await t.pumpAndSettle();

    expect(container.read(selectedMonthProvider), YearMonth(2026, 8));
    expect(container.read(viewedMonthProvider), YearMonth(2026, 8));
    expect(find.text('Ay seç'), findsNothing);
  });

  testWidgets('Bu aya dön returns to this month', (t) async {
    final container = await openPicker(
      t,
      totals: {
        YearMonth(2025, 6): const MonthTotals(expense: 400000),
        YearMonth(2026, 11): const MonthTotals(expense: 1240000),
      },
      initialSelected: YearMonth(2025, 6),
    );

    // Starts on the viewed month's year (2025).
    expect(container.read(viewedMonthProvider), YearMonth(2025, 6));
    expect(find.text('2025'), findsWidgets);

    final btn = find.widgetWithText(MButton, 'Bu aya dön');
    expect(t.getSize(btn).height, 46);

    await t.tap(btn);
    await t.pumpAndSettle();

    expect(container.read(selectedMonthProvider), isNull);
    expect(container.read(viewedMonthProvider), YearMonth(2026, 11));
    expect(find.text('Ay seç'), findsNothing);
  });

  testWidgets('year arrows stop at the first and the current year', (t) async {
    await withSemantics(t, () async {
      await openPicker(
        t,
        totals: {
          YearMonth(2024, 5): const MonthTotals(expense: 100000),
          YearMonth(2026, 11): const MonthTotals(expense: 200000),
        },
      );

      final prev = find.bySemanticsLabel('Önceki yıl');
      final next = find.bySemanticsLabel('Sonraki yıl');

      // Hit targets are at least 44×44.
      expect(t.getSize(prev).width, greaterThanOrEqualTo(44));
      expect(t.getSize(prev).height, greaterThanOrEqualTo(44));
      expect(t.getSize(next).width, greaterThanOrEqualTo(44));
      expect(t.getSize(next).height, greaterThanOrEqualTo(44));

      // Starts on 2026: next is disabled, prev is enabled.
      expect(
        t.getSemantics(next).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
      expect(
        t.getSemantics(prev).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );

      await t.tap(prev);
      await t.pump();
      // Now on 2025: both enabled.
      expect(
        t.getSemantics(prev).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );
      expect(
        t.getSemantics(next).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );

      await t.tap(prev);
      await t.pump();
      // Now on 2024: prev is disabled, next is enabled.
      expect(
        t.getSemantics(prev).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
      expect(
        t.getSemantics(next).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );

      // Tapping disabled prev does not go to 2023.
      await t.tap(prev);
      await t.pump();
      expect(find.text('2023'), findsNothing);
    });
  });

  testWidgets('the year segment lists recent years with records', (t) async {
    // Only one year with totals: no year segment.
    await openPicker(
      t,
      totals: {YearMonth(2026, 11): const MonthTotals(expense: 200000)},
    );
    expect(find.byType(MSegmented<int>), findsNothing);

    // Close sheet before opening with multiple years.
    await t.tap(find.byIcon(Lu.x));
    await t.pumpAndSettle();

    // Five years with totals: segment lists the 4 most recent (2023..2026).
    await openPicker(
      t,
      totals: {
        YearMonth(2022, 1): const MonthTotals(expense: 100000),
        YearMonth(2023, 2): const MonthTotals(expense: 200000),
        YearMonth(2024, 3): const MonthTotals(expense: 300000),
        YearMonth(2025, 4): const MonthTotals(expense: 400000),
        YearMonth(2026, 11): const MonthTotals(expense: 500000),
      },
    );

    final seg = find.byType(MSegmented<int>);
    expect(seg, findsOneWidget);
    expect(t.widget<MSegmented<int>>(seg).semanticLabel, 'Yıl');
    expect(find.descendant(of: seg, matching: find.text('2022')), findsNothing);
    for (final y in const ['2023', '2024', '2025', '2026']) {
      expect(find.descendant(of: seg, matching: find.text(y)), findsOneWidget);
    }

    await t.tap(find.descendant(of: seg, matching: find.text('2024')));
    await t.pumpAndSettle();
    // 2024 has March expense 3.000 TL -> 3 B.
    expect(find.text('3 B'), findsOneWidget);

    // Stepping back to 2022 (not in segment) clears the segment thumb.
    await t.tap(find.bySemanticsLabel('Önceki yıl'));
    await t.pump();
    await t.tap(find.bySemanticsLabel('Önceki yıl'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('segmentedThumb')), findsNothing);
    expect(find.text('1 B'), findsOneWidget);
  });

  testWidgets('year totals', (t) async {
    await openPicker(
      t,
      totals: {
        YearMonth(2026, 1): const MonthTotals(
          income: 4200000,
          expense: 1050000,
        ),
        YearMonth(2026, 11): const MonthTotals(
          income: 4200000,
          expense: 2000000,
        ),
        YearMonth(2025, 10): const MonthTotals(
          income: 1000000,
          expense: 1500000,
        ),
      },
    );

    expect(find.text('Yıl geliri'), findsOneWidget);
    expect(find.text('₺84.000'), findsOneWidget);
    expect(
      t.widget<Text>(find.text('₺84.000')).style?.color,
      MelfiColors.light.income,
    );
    expect(find.text('Yıl gideri'), findsOneWidget);
    expect(find.text('₺30.500'), findsOneWidget);
    expect(find.text('Kalan'), findsOneWidget);
    expect(find.text('₺53.500'), findsOneWidget);

    // Switch to 2025 where expense > income: Kalan is negative (signed).
    await t.tap(find.bySemanticsLabel('Önceki yıl'));
    await t.pumpAndSettle();
    expect(find.text('₺10.000'), findsOneWidget);
    expect(find.text('₺15.000'), findsOneWidget);
    expect(find.text('−₺5.000'), findsOneWidget);
  });

  testWidgets('a year without records says so', (t) async {
    await openPicker(
      t,
      totals: {
        YearMonth(2024, 5): const MonthTotals(expense: 100000),
        YearMonth(2026, 11): const MonthTotals(expense: 200000),
      },
    );

    await t.tap(find.bySemanticsLabel('Önceki yıl'));
    await t.pumpAndSettle();

    expect(find.text('Bu yılda kayıt yok.'), findsOneWidget);
    expect(find.text('Yıl geliri'), findsNothing);
    expect(find.text('Yıl gideri'), findsNothing);
  });

  testWidgets('hidden amounts show •••', (t) async {
    await withSemantics(t, () async {
      await openPicker(
        t,
        prefs: const AppPrefs(hideAmounts: true),
        totals: {
          YearMonth(2026, 9): const MonthTotals(
            income: 8400000,
            expense: 295000,
          ),
          YearMonth(2026, 11): const MonthTotals(expense: 1240000),
        },
      );

      // Cells with totals show •••, empty months show —.
      expect(find.text('•••'), findsNWidgets(2));
      expect(find.text('12,4 B'), findsNothing);
      expect(find.text('3 B'), findsNothing);

      // Year panel values hide all digits.
      expect(find.text('₺•••'), findsNWidgets(3));
      expect(find.text('₺84.000'), findsNothing);

      // Cell semantics also hides digits.
      expect(find.bySemanticsLabel('Eylül 2026, gider ₺•••'), findsOneWidget);
      expect(find.bySemanticsLabel('Kasım 2026, gider ₺•••'), findsOneWidget);
    });
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    await openPicker(
      t,
      size: const Size(320, 640),
      textScale: 1.6,
      totals: {
        YearMonth(2023, 1): const MonthTotals(expense: 100000),
        YearMonth(2024, 6): const MonthTotals(expense: 250000),
        YearMonth(2025, 9): const MonthTotals(expense: 350000),
        YearMonth(2026, 11): const MonthTotals(
          income: 8400000,
          expense: 3050000,
        ),
      },
    );

    expect(t.takeException(), isNull);
    expect(find.text('Ay seç'), findsOneWidget);
    expect(find.text('Bu aya dön'), findsOneWidget);
  });
}
