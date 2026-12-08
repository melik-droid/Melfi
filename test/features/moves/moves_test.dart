import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/moves/moves_screen.dart';
import 'package:melfi/features/tab_reselect.dart';

import '../../support/ledger.dart';

void main() {
  Future<ProviderContainer> pumpMoves(
    WidgetTester t, {
    List<Movement> moves = const [],
    List<InstallmentPurchase> purchases = const [],
    Map<String, String>? names,
    Map<YearMonth, MonthTotals>? totals,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
    YearMonth? initialMonth,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final fake = FakeMoves(
      moves: moves,
      purchases: purchases,
      names: names,
      totals: totals,
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(prefs: prefs, moves: fake),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: ToastHost(child: app!),
          ),
          home: const Scaffold(body: MovesScreen()),
        ),
      ),
    );
    await t.pumpAndSettle();

    final container = ProviderScope.containerOf(
      t.element(find.byType(MovesScreen)),
    );
    if (initialMonth != null) {
      container.read(selectedMonthProvider.notifier).show(initialMonth);
      await t.pumpAndSettle();
    }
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

  Finder searchField() => find.byType(TextField);

  testWidgets('month header with totals', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'e1',
          amount: 295000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        mv(
          'i1',
          kind: 'income',
          amount: 4200000,
          date: DateTime(2026, 11, 1),
          category: 'maas',
          account: 'is',
        ),
      ],
    );

    expect(find.text('Hareketler'), findsOneWidget);
    expect(find.text('Kasım 2026'), findsOneWidget);

    final expenseTexts = t.widgetList<Text>(find.text('−₺2.950')).toList();
    // Appears in month header (12/600 muted), group header (12 muted), and row.
    expect(
      expenseTexts.any(
        (w) =>
            w.style?.fontSize == 12 &&
            w.style?.fontWeight == FontWeight.w600 &&
            w.style?.color == MelfiColors.light.muted,
      ),
      isTrue,
    );

    final incomeTexts = t.widgetList<Text>(find.text('+₺42.000')).toList();
    expect(
      incomeTexts.any(
        (w) =>
            w.style?.fontSize == 12 &&
            w.style?.color == MelfiColors.light.income,
      ),
      isTrue,
    );
  });

  group('trays', () {
    final two = [
      mv(
        'e1',
        amount: 45000,
        date: DateTime(2026, 11, 28),
        note: 'Migros',
        category: 'market',
        card: 'max',
      ),
      mv(
        'e2',
        amount: 9000,
        date: DateTime(2026, 11, 27),
        note: 'Kahve',
        category: 'yemek',
        card: 'max',
      ),
    ];
    TileKind kindAt(WidgetTester t, String key) =>
        t.widget<Tile>(find.byKey(Key(key))).kind;
    Finder inDays(Finder f) =>
        find.descendant(of: find.byKey(const Key('movesDays')), matching: f);

    testWidgets('controls and days sit in trays', (t) async {
      await pumpMoves(t, moves: two);
      expect(kindAt(t, 'movesControls'), TileKind.tray);
      expect(kindAt(t, 'movesDays'), TileKind.tray);
      expect(
        find.descendant(
          of: find.byKey(const Key('movesControls')),
          matching: find.byType(TextField),
        ),
        findsOneWidget,
      );
    });

    testWidgets("each day's rows sit on an inner card", (t) async {
      await pumpMoves(t, moves: two);
      expect(inDays(find.byType(InnerCard)), findsNWidgets(2));
      expect(find.byType(MCard), findsNothing);
    });

    testWidgets('the empty state sits in the days tray', (t) async {
      await pumpMoves(t, moves: [two.first.copyWith(kind: 'income')]);
      await t.tap(find.text('Gider'));
      await t.pumpAndSettle();
      expect(inDays(find.text('Bu ayda gider yok.')), findsOneWidget);
    });

    /// The opacity the intro gives the tile under [key]; 1 at rest.
    double opacityOf(WidgetTester t, String key) {
      final intro = find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byWidgetPredicate(
          (w) => w is Opacity && w.child is Transform,
        ),
      );
      return intro.evaluate().isEmpty
          ? 1
          : t.widget<Opacity>(intro.first).opacity;
    }

    testWidgets('tiles enter in reading order', (t) async {
      final container = await pumpMoves(t, moves: two);
      container.read(tabReselectProvider.notifier).tap(tabMoves);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(
        opacityOf(t, 'movesControls'),
        greaterThan(opacityOf(t, 'movesDays')),
      );
      await t.pumpAndSettle();
    });

    testWidgets('a filter change does not replay the intro', (t) async {
      await pumpMoves(t, moves: two);
      await t.tap(find.text('Gider'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      expect(opacityOf(t, 'movesDays'), 1);
      await t.pumpAndSettle();
    });
  });

  testWidgets('the month bar and day headers line up with the cards', (
    t,
  ) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'e1',
          amount: 45000,
          date: DateTime(2026, 11, 28),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    final tray = t.getRect(find.byKey(const Key('movesDays')));
    final card = t.getRect(find.byType(InnerCard));
    // The left arrow's drawn square, inside its larger touch target.
    final arrow = find.ancestor(
      of: find.byIcon(Lu.chevronLeft),
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.decoration != null,
      ),
    );
    expect(t.getRect(arrow.first).left, tray.left);
    expect(
      t.getSize(
        find.ancestor(of: arrow.first, matching: find.byType(Pressable)).first,
      ),
      const Size(44, 44),
    );

    final header = find.text('28 Kasım');
    expect(t.getRect(header).left, card.left);
    // The day total ends where the card ends.
    final dayTotal = find.descendant(
      of: find.ancestor(of: header, matching: find.byType(Row)).first,
      matching: find.byType(RollingFigure),
    );
    expect(t.getRect(dayTotal).right, card.right);
  });

  testWidgets('arrows step months and stop at the ends', (t) async {
    await withSemantics(t, () async {
      await pumpMoves(
        t,
        moves: [
          mv(
            'oct',
            amount: 120000,
            date: DateTime(2026, 10, 15),
            note: 'Ekim market',
            category: 'market',
            card: 'max',
          ),
          mv(
            'nov',
            amount: 45000,
            date: DateTime(2026, 11, 30),
            note: 'Kasım market',
            category: 'market',
            card: 'max',
          ),
        ],
      );

      final prev = find.bySemanticsLabel('Önceki ay');
      final next = find.bySemanticsLabel('Sonraki ay');

      expect(
        t.getSemantics(prev).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );
      expect(
        t.getSemantics(next).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );

      // Type a query and choose a filter; changing months must preserve them.
      await t.enterText(searchField(), 'market');
      await t.tap(find.text('Gider'));
      await t.pumpAndSettle();

      await t.tap(prev);
      await t.pumpAndSettle();

      expect(find.text('Ekim 2026'), findsOneWidget);
      expect(find.text('Ekim market'), findsOneWidget);
      expect(t.widget<TextField>(searchField()).controller?.text, 'market');
      expect(
        t.getSemantics(prev).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
      expect(
        t.getSemantics(next).flagsCollection.isEnabled.toBoolOrNull(),
        isTrue,
      );

      // Tapping disabled previous arrow does nothing.
      await t.tap(prev);
      await t.pumpAndSettle();
      expect(find.text('Ekim 2026'), findsOneWidget);

      // Stepping forward returns to November.
      await t.tap(next);
      await t.pumpAndSettle();
      expect(find.text('Kasım 2026'), findsOneWidget);
      expect(find.text('Kasım market'), findsOneWidget);
      expect(
        t.getSemantics(next).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
    });
  });

  testWidgets('the month title opens the picker', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'oct',
          amount: 120000,
          date: DateTime(2026, 10, 15),
          note: 'Ekim kahve',
          category: 'yemek',
          card: 'max',
        ),
        mv(
          'nov',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    await t.tap(find.text('Kasım 2026'));
    await t.pumpAndSettle();
    expect(find.text('Ay seç'), findsOneWidget);

    await t.tap(find.text('Eki'));
    await t.pumpAndSettle();
    expect(find.text('Ay seç'), findsNothing);
    expect(find.text('Ekim 2026'), findsOneWidget);
    expect(find.text('Ekim kahve'), findsOneWidget);
  });

  testWidgets('day groups with totals, an installment under its cut day', (
    t,
  ) async {
    await pumpMoves(
      t,
      purchases: [
        purchaseRow(
          'p1',
          card: 'max',
          category: 'diger',
          note: 'Televizyon',
          total: 600000,
          count: 6,
          date: DateTime(2026, 11, 10),
        ),
      ],
      moves: [
        mv(
          'm1',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        mv(
          'm2',
          kind: 'income',
          amount: 500000,
          date: DateTime(2026, 11, 29),
          category: 'ekis',
          account: 'is',
        ),
        mv(
          'inst1',
          amount: 100000,
          date: DateTime(2026, 11, 25),
          note: 'Televizyon',
          category: 'diger',
          card: 'max',
          purchase: 'p1',
          installmentNo: 1,
        ),
      ],
    );

    expect(find.text('Bugün · 30 Kasım'), findsOneWidget);
    expect(find.text('Dün · 29 Kasım'), findsOneWidget);
    expect(find.text('25 Kasım'), findsOneWidget);
    expect(find.text('Televizyon'), findsOneWidget);
    expect(find.text('Taksit 1/6 · 25 Kas ekstresi · Maximum'), findsOneWidget);

    // Day totals: Bugün (−₺450) and 25 Kasım (−₺1.000) appear in both group
    // header (12 muted) and row (15/600); Dün has only income so no day total.
    expect(find.text('−₺450'), findsNWidgets(2));
    expect(find.text('−₺1.000'), findsNWidgets(2));
    expect(find.text('−₺5.000'), findsNothing);

    // Order: Bugün above Dün above 25 Kasım.
    expect(
      t.getTopLeft(find.text('Bugün · 30 Kasım')).dy,
      lessThan(t.getTopLeft(find.text('Dün · 29 Kasım')).dy),
    );
    expect(
      t.getTopLeft(find.text('Dün · 29 Kasım')).dy,
      lessThan(t.getTopLeft(find.text('25 Kasım')).dy),
    );
  });

  testWidgets('Gider hides incomes and transfers', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'e1',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        mv(
          'i1',
          kind: 'income',
          amount: 4200000,
          date: DateTime(2026, 11, 29),
          category: 'maas',
          account: 'is',
        ),
        mv(
          't1',
          kind: 'transfer',
          amount: 50000,
          date: DateTime(2026, 11, 28),
          account: 'is',
          toAccount: cashAccountId,
        ),
      ],
    );

    expect(find.text('Migros'), findsOneWidget);
    expect(find.text('Maaş'), findsOneWidget);
    expect(find.text('Aktarım'), findsOneWidget);

    await t.tap(find.text('Gider'));
    await t.pumpAndSettle();

    expect(find.text('Migros'), findsOneWidget);
    expect(find.text('Maaş'), findsNothing);
    expect(find.text('Aktarım'), findsNothing);

    await t.tap(find.text('Gelir'));
    await t.pumpAndSettle();

    expect(find.text('Migros'), findsNothing);
    expect(find.text('Maaş'), findsOneWidget);
    expect(find.text('Aktarım'), findsNothing);
  });

  testWidgets('Tüm zamanlar finds past months', (t) async {
    await withSemantics(t, () async {
      await pumpMoves(
        t,
        moves: [
          mv(
            'oct',
            amount: 85000,
            date: DateTime(2026, 10, 12),
            note: 'Migros Ekim',
            category: 'market',
            card: 'max',
          ),
          mv(
            'nov',
            amount: 45000,
            date: DateTime(2026, 11, 30),
            note: 'Migros Kasım',
            category: 'market',
            card: 'max',
          ),
        ],
      );

      // Scope control hidden when query is empty; search field is 42 px high.
      expect(
        t.getSemantics(searchField()).label,
        'Hareket ara\nmigros, yemek, maximum…',
      );
      expect(find.bySemanticsLabel('Filtre'), findsOneWidget);
      expect(t.getSize(searchField()).height, 42);
      expect(find.bySemanticsLabel('Arama kapsamı'), findsNothing);
      expect(find.bySemanticsLabel('Aramayı temizle'), findsNothing);

      await t.enterText(searchField(), 'migros');
      await t.pumpAndSettle();

      expect(find.bySemanticsLabel('Arama kapsamı'), findsOneWidget);
      expect(find.bySemanticsLabel('Aramayı temizle'), findsOneWidget);
      expect(find.text('Migros Kasım'), findsOneWidget);
      expect(find.text('Migros Ekim'), findsNothing);

      await t.tap(find.text('Tüm zamanlar'));
      await t.pumpAndSettle();

      expect(find.text('Ekim 2026'), findsOneWidget);
      expect(find.text('Migros Ekim'), findsOneWidget);
      expect(find.text('Migros Kasım'), findsOneWidget);

      // Clear button inside search field clears query and hides scope.
      await t.tap(find.bySemanticsLabel('Aramayı temizle'));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Arama kapsamı'), findsNothing);
      expect(find.text('Migros Ekim'), findsNothing);
    });
  });

  testWidgets(
    'empty month in this month offers Gider ekle, a past one has no button',
    (t) async {
      await pumpMoves(
        t,
        totals: {
          YearMonth(2026, 9): const MonthTotals(expense: 10000),
          YearMonth(2026, 11): const MonthTotals(),
        },
      );

      // Current month (Nov 2026): offers Gider ekle.
      expect(find.text('Bu ayda kayıt yok.'), findsOneWidget);
      expect(find.text('Gider ekle'), findsOneWidget);

      // Tapping Gider ekle opens the entry sheet.
      await t.tap(find.text('Gider ekle'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sheet')), findsOneWidget);
      await t.tap(find.byIcon(Lu.x));
      await t.pumpAndSettle();

      // Step to empty past month (Oct 2026): no button.
      await t.tap(find.bySemanticsLabel('Önceki ay'));
      await t.pumpAndSettle();
      expect(find.text('Ekim 2026'), findsOneWidget);
      expect(find.text('Bu ayda kayıt yok.'), findsOneWidget);
      expect(find.text('Gider ekle'), findsNothing);
      expect(find.byType(MButton), findsNothing);
    },
  );

  testWidgets('no match in all time says so in a tray', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'e1',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );
    await t.enterText(searchField(), 'migros');
    await t.pumpAndSettle();
    await t.tap(find.text('Tüm zamanlar'));
    await t.pumpAndSettle();
    await t.enterText(searchField(), 'olmayan');
    await t.pumpAndSettle();

    final empty = find.text('Eşleşen hareket yok.');
    expect(empty, findsOneWidget);
    expect(
      t
          .widget<Tile>(find.ancestor(of: empty, matching: find.byType(Tile)))
          .kind,
      TileKind.tray,
    );
    expect(find.text('Aramayı temizle'), findsOneWidget);
  });

  testWidgets('no match offers Aramayı temizle', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'e1',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        mv(
          'i1',
          kind: 'income',
          amount: 4200000,
          date: DateTime(2026, 11, 29),
          category: 'maas',
          account: 'is',
        ),
      ],
    );

    await t.tap(find.text('Gider'));
    await t.enterText(searchField(), 'olmayan');
    await t.pumpAndSettle();

    expect(find.text('Eşleşen hareket yok.'), findsOneWidget);
    expect(find.text('Aramayı temizle'), findsOneWidget);

    await t.tap(find.text('Aramayı temizle'));
    await t.pumpAndSettle();

    // Clears both query and filter.
    expect(t.widget<TextField>(searchField()).controller?.text, isEmpty);
    expect(find.text('Migros'), findsOneWidget);
    expect(find.text('Maaş'), findsOneWidget);
  });

  testWidgets('an empty filter offers Tümünü göster', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'e1',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    await t.tap(find.text('Gelir'));
    await t.pumpAndSettle();

    expect(find.text('Bu ayda gelir yok.'), findsOneWidget);
    expect(find.text('Tümünü göster'), findsOneWidget);

    await t.tap(find.text('Tümünü göster'));
    await t.pumpAndSettle();
    expect(find.text('Migros'), findsOneWidget);

    // Also check empty expense filter wording.
    await pumpMoves(
      t,
      moves: [
        mv(
          'i1',
          kind: 'income',
          amount: 4200000,
          date: DateTime(2026, 11, 30),
          category: 'maas',
          account: 'is',
        ),
      ],
    );
    await t.tap(find.text('Gider'));
    await t.pumpAndSettle();
    expect(find.text('Bu ayda gider yok.'), findsOneWidget);
    expect(find.text('Tümünü göster'), findsOneWidget);
  });

  testWidgets('a row opens the detail', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv(
          'm1',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    await t.tap(find.text('Migros'));
    await t.pumpAndSettle();

    expect(find.text('Ayrıntı'), findsOneWidget);
    expect(find.text('Düzenle'), findsOneWidget);
    expect(find.text('Sil'), findsOneWidget);
  });

  testWidgets('the filter offers Tekrarlayan', (t) async {
    await pumpMoves(t);
    expect(find.text('Tekrarlayan'), findsOneWidget);
  });

  testWidgets('totals and group totals sit at the right edge with short text', (
    t,
  ) async {
    await pumpMoves(
      t,
      size: const Size(600, 844),
      moves: [
        mv(
          'e1',
          amount: 500,
          date: DateTime(2026, 11, 30),
          note: 'A',
          category: 'market',
          card: 'max',
        ),
        mv(
          'i1',
          kind: 'income',
          amount: 700,
          date: DateTime(2026, 11, 29),
          note: 'B',
          category: 'maas',
          account: 'is',
        ),
      ],
    );

    final screenRight = t.getTopRight(find.byType(MovesScreen)).dx;
    final cardRight = t.getTopRight(find.byType(InnerCard).first).dx;

    // Month income total (+₺7 in 12 px) sits at screenRight - 20.
    final monthIncome = find.byWidgetPredicate(
      (w) => w is Text && w.data == '+₺7' && w.style?.fontSize == 12,
    );
    expect(t.getTopRight(monthIncome).dx, closeTo(screenRight - 20, 1));

    // Month expense total (−₺5 in 12/600) sits at screenRight - 20.
    final monthExpense = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.data == '−₺5' &&
          w.style?.fontSize == 12 &&
          w.style?.fontWeight == FontWeight.w600,
    );
    expect(t.getTopRight(monthExpense).dx, closeTo(screenRight - 20, 1));

    // Group header total (−₺5 in 12/normal) ends where the card ends.
    final groupTotal = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.data == '−₺5' &&
          w.style?.fontSize == 12 &&
          w.style?.fontWeight != FontWeight.w600,
    );
    expect(t.getTopRight(groupTotal).dx, closeTo(cardRight, 1));
  });

  testWidgets('hidden amounts', (t) async {
    await pumpMoves(
      t,
      prefs: const AppPrefs(hideAmounts: true),
      moves: [
        mv(
          'e1',
          amount: 295000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        mv(
          'i1',
          kind: 'income',
          amount: 4200000,
          date: DateTime(2026, 11, 29),
          category: 'maas',
          account: 'is',
        ),
      ],
    );

    expect(find.text('−₺***'), findsNWidgets(3));
    expect(find.text('+₺***'), findsNWidgets(2));
    final amountDigits = RegExp(r'₺\d|\d.*₺');
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      expect(amountDigits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
    }
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    await pumpMoves(
      t,
      size: const Size(320, 640),
      textScale: 1.6,
      moves: [
        mv(
          'e1',
          amount: 99999999,
          date: DateTime(2026, 11, 30),
          note: 'Çok uzun bir harcama açıklaması denemesi burada',
          category: 'market',
          card: 'max',
        ),
        mv(
          'i1',
          kind: 'income',
          amount: 88888888,
          date: DateTime(2026, 11, 29),
          note: 'Maaş ve ikramiye ödemesi',
          category: 'maas',
          account: 'is',
        ),
      ],
    );

    expect(t.takeException(), isNull);

    await t.enterText(searchField(), 'uzun');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('deleting the only row of a day closes the day', (t) async {
    final a = mv('a', note: 'Kira', date: DateTime(2026, 11, 20));
    final b = mv('b', note: 'Kahve', date: DateTime(2026, 11, 18));
    final container = await pumpMoves(t, moves: [a, b]);
    final fake = container.read(movesRepoProvider) as FakeMoves;
    fake.setMoves([b]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Kira'), findsOneWidget);
    expect(find.textContaining('20 Kasım'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Kira'), findsNothing);
    expect(find.textContaining('20 Kasım'), findsNothing);
    expect(find.text('Kahve'), findsOneWidget);
  });

  testWidgets('deleting the last row of the month closes it too', (t) async {
    final a = mv('a', note: 'Kira', date: DateTime(2026, 11, 20));
    final container = await pumpMoves(t, moves: [a]);
    (container.read(movesRepoProvider) as FakeMoves).setMoves([]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Kira'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Kira'), findsNothing);
    expect(find.text('Bu ayda kayıt yok.'), findsOneWidget);
  });

  testWidgets('changing the filter animates nothing', (t) async {
    await pumpMoves(
      t,
      moves: [
        mv('a', note: 'Kira', date: DateTime(2026, 11, 20)),
        mv('i', kind: 'income', note: 'Maaş', date: DateTime(2026, 11, 18)),
      ],
    );
    await t.tap(find.text('Gelir'));
    await t.pump();
    expect(find.text('Kira'), findsNothing);
    expect(find.text('Maaş'), findsOneWidget);
  });
}
