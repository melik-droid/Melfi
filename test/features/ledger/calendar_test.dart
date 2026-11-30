import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/calendar.dart';

void main() {
  Future<void> pumpCalendar(
    WidgetTester t, {
    required DateTime selected,
    required DateTime today,
    required ValueChanged<DateTime> onPick,
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: MonthCalendar(
              selected: selected,
              today: today,
              onPick: onPick,
            ),
          ),
        ),
      ),
    );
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

  testWidgets('November 2026 starts on Sunday', (t) async {
    await pumpCalendar(
      t,
      selected: DateTime(2026, 11, 30),
      today: DateTime(2026, 11, 30),
      onPick: (_) {},
    );

    expect(find.text('Kasım 2026'), findsOneWidget);
    for (final h in const ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz']) {
      expect(find.text(h), findsOneWidget);
    }

    final sundayX = t.getCenter(find.text('Pz')).dx;
    final mondayX = t.getCenter(find.text('Pt')).dx;
    expect(t.getCenter(find.text('1')).dx, closeTo(sundayX, 1));
    expect(t.getCenter(find.text('2')).dx, closeTo(mondayX, 1));

    for (final label in const [
      'Önceki yıl',
      'Önceki ay',
      'Sonraki ay',
      'Sonraki yıl',
    ]) {
      expect(
        t.getSize(find.bySemanticsLabel(label)),
        const Size.square(44),
        reason: label,
      );
    }

    final novHeight = t.getSize(find.byType(MonthCalendar)).height;
    await t.tap(find.bySemanticsLabel('Önceki ay'));
    await t.pump();
    expect(find.text('Ekim 2026'), findsOneWidget);
    expect(t.getSize(find.byType(MonthCalendar)).height, novHeight);
  });

  testWidgets('future days cannot be picked', (t) async {
    await withSemantics(t, () async {
      DateTime? picked;
      await pumpCalendar(
        t,
        selected: DateTime(2026, 11, 15),
        today: DateTime(2026, 11, 15),
        onPick: (d) => picked = d,
      );

      final futureNode = t.getSemantics(find.bySemanticsLabel('20 Kasım 2026'));
      expect(futureNode.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
      final day20 = t.widget<Text>(find.text('20'));
      expect(day20.style?.color, MelfiColors.light.disabled);

      await t.tap(find.text('20'));
      await t.pump();
      expect(picked, isNull);

      await t.tap(find.text('10'));
      await t.pump();
      expect(picked, DateTime(2026, 11, 10));
    });
  });

  testWidgets('next month and next year stop at this month', (t) async {
    await withSemantics(t, () async {
      await pumpCalendar(
        t,
        selected: DateTime(2026, 11, 30),
        today: DateTime(2026, 11, 30),
        onPick: (_) {},
      );

      final nextMonth = find.bySemanticsLabel('Sonraki ay');
      final nextYear = find.bySemanticsLabel('Sonraki yıl');
      expect(
        t.getSemantics(nextMonth).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
      expect(
        t.getSemantics(nextYear).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
      final nextOpacity = t.widget<Opacity>(
        find.ancestor(of: nextMonth, matching: find.byType(Opacity)).first,
      );
      expect(nextOpacity.opacity, 0.35);

      await t.tap(nextMonth);
      await t.pump();
      expect(find.text('Kasım 2026'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('Önceki yıl'));
      await t.pump();
      expect(find.text('Kasım 2025'), findsOneWidget);
      expect(
        t.getSemantics(nextMonth).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );

      await t.tap(nextYear);
      await t.pump();
      expect(find.text('Kasım 2026'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('Önceki ay'));
      await t.pump();
      expect(find.text('Ekim 2026'), findsOneWidget);

      await t.tap(nextYear);
      await t.pump();
      expect(find.text('Kasım 2026'), findsOneWidget);
    });
  });

  testWidgets('Bugün and Dün pick', (t) async {
    final picked = <DateTime>[];
    await pumpCalendar(
      t,
      selected: DateTime(2026, 11, 10),
      today: DateTime(2026, 11, 30),
      onPick: picked.add,
    );

    expect(
      t
          .getSize(
            find.ancestor(
              of: find.text('Bugün'),
              matching: find.byType(MButton),
            ),
          )
          .height,
      46,
    );

    await t.tap(find.text('Bugün'));
    await t.pump();
    await t.tap(find.text('Dün'));
    await t.pump();

    expect(picked, [DateTime(2026, 11, 30), DateTime(2026, 11, 29)]);
  });

  testWidgets('the selected day is marked', (t) async {
    await withSemantics(t, () async {
      await pumpCalendar(
        t,
        selected: DateTime(2026, 11, 18),
        today: DateTime(2026, 11, 30),
        onPick: (_) {},
      );

      final selectedNode = t.getSemantics(
        find.bySemanticsLabel('18 Kasım 2026'),
      );
      final todayNode = t.getSemantics(find.bySemanticsLabel('30 Kasım 2026'));
      expect(selectedNode.flagsCollection.isSelected.toBoolOrNull(), isTrue);
      expect(todayNode.flagsCollection.isSelected.toBoolOrNull(), isFalse);

      final selectedText = t.widget<Text>(find.text('18'));
      expect(selectedText.style?.color, MelfiColors.light.onAccent);
      expect(selectedText.style?.fontWeight, FontWeight.w700);

      final todayText = t.widget<Text>(find.text('30'));
      expect(todayText.style?.color, MelfiColors.light.accent);
      expect(todayText.style?.fontWeight, FontWeight.w700);
    });
  });
}
