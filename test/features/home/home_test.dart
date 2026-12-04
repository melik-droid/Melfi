import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/budget/budget_screen.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/home/home_parts.dart';
import 'package:melfi/features/home/home_tiles.dart';
import 'package:melfi/features/recurring/pending_tile.dart';
import 'package:melfi/features/payments/due_widgets.dart';
import 'package:melfi/features/home/month_chart.dart';
import 'package:melfi/features/home/month_tile.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/ledger/move_row.dart';
import 'package:melfi/features/wallet/wallet_model.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../../support/db.dart';
import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/recurring.dart';
import '../../support/wallet.dart';

/// November 2026: ₺42.000 in, ₺2.950 out, ₺39.050 left. October: ₺37.850 left.
List<Movement> novemberMoves() => [
  mv(
    'salary',
    kind: 'income',
    amount: 4200000,
    date: DateTime(2026, 11, 1),
    note: 'Maaş',
    category: 'maas',
    account: 'is',
  ),
  mv(
    'migros',
    amount: 100000,
    date: DateTime(2026, 11, 3),
    note: 'Migros',
    category: 'market',
    card: 'max',
  ),
  mv(
    'fatura',
    amount: 150000,
    date: DateTime(2026, 11, 12),
    note: 'Fatura',
    category: 'diger',
    account: 'is',
  ),
  mv(
    'kahve',
    amount: 45000,
    date: DateTime(2026, 11, 30),
    note: 'Kahve',
    category: 'yemek',
    card: 'max',
  ),
];

List<Movement> octoberMoves({int income = 4000000, int expense = 215000}) => [
  mv(
    'oct-in',
    kind: 'income',
    amount: income,
    date: DateTime(2026, 10, 5),
    note: 'Ekim maaşı',
    category: 'maas',
    account: 'is',
  ),
  if (expense > 0)
    mv(
      'oct-out',
      amount: expense,
      date: DateTime(2026, 10, 10),
      note: 'Ekim gideri',
      category: 'market',
      card: 'max',
    ),
];

Wallet walletWith({int cash = 45000, int bank = 1250000, int cards = 1}) =>
    testWallet(
      accounts: [
        cashAcc(balance: cash),
        acc('is', name: 'Maaş hesabı', bank: 'İş Bankası', balance: bank),
      ],
      cards: [
        for (var i = 0; i < cards; i++)
          cardRow(
            i == 0 ? 'max' : 'card$i',
            name: i == 0 ? 'Maximum' : 'Kart $i',
            theme: i,
            debt: 600000,
            limit: 2400000,
            order: i,
          ),
      ],
      statements: [
        for (var i = 0; i < cards; i++)
          statementRow(0, cardId: i == 0 ? 'max' : 'card$i'),
      ],
    );

void main() {
  late AppDatabase db;

  Future<ProviderContainer> pumpHome(
    WidgetTester t, {
    List<Movement> moves = const [],
    Wallet? wallet,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
    Clock? clock,
    String location = '/',
    List<Category>? categories,
    List<RecurringRule>? rules,
    List<Movement> pending = const [],
    FakeMoves? fakeMoves,
    FakeRecurring? recurring,
    bool settle = true,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    db = testDb();
    await t.runAsync(db.readSettings);
    final router = buildRouter(initialLocation: location);
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(
            prefs: prefs,
            clock: clock,
            wallet: wallet ?? walletWith(),
            moves: fakeMoves ?? FakeMoves(moves: moves),
            categories: FakeCategories(categories: categories),
            recurring:
                recurring ??
                FakeRecurring(rules: rules ?? const [], pending: pending),
          ),
        ],
        child: MelfiApp(router: router),
      ),
    );
    if (settle) await t.pumpAndSettle();
    return ProviderScope.containerOf(t.element(find.byType(HomeScreen)));
  }

  Future<void> withSemantics(
    WidgetTester t,
    Future<void> Function() body,
  ) async {
    final handle = t.ensureSemantics();
    try {
      await body();
    } finally {
      handle.dispose();
    }
  }

  Finder inHome(Finder f) =>
      find.descendant(of: find.byType(HomeScreen), matching: f);

  Finder heroAmount() =>
      find.byWidgetPredicate((w) => w is Text && w.style?.fontSize == 44);

  String heroText(WidgetTester t) => t.widget<Text>(heroAmount()).data!;

  Finder bar(int day) => find.byKey(ValueKey('bar$day'));

  int pickedDay(WidgetTester t) =>
      t.widget<DailyBars>(find.byType(DailyBars)).selected;

  testWidgets('barHeight scales by square root and caps at ₺4.000', (t) async {
    expect(barHeight(0), 3);
    expect(barHeight(400000), 54);
    expect(barHeight(800000), 54);
    expect(barHeight(100000), 27);
    expect(barHeight(100), 5);
  });

  testWidgets('the hero shows what is left, in and out', (t) async {
    await pumpHome(t, moves: novemberMoves());
    expect(find.text('Bu ay kalan'), findsOneWidget);
    expect(heroText(t), '₺39.050');
    expect(find.text('Gelen'), findsOneWidget);
    expect(find.text('Giden'), findsOneWidget);
    expect(find.text('₺42.000'), findsOneWidget);
    expect(find.text('₺2.950'), findsOneWidget);
  });

  testWidgets('a negative month has a minus', (t) async {
    await pumpHome(
      t,
      moves: [
        mv(
          'out',
          amount: 100000,
          date: DateTime(2026, 11, 3),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );
    expect(heroText(t), '−₺1.000');
    expect(find.text('₺0'), findsOneWidget); // Gelen
  });

  Finder chip(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(Container));

  testWidgets('the chip compares with the same day of last month', (t) async {
    await pumpHome(t, moves: [...novemberMoves(), ...octoberMoves()]);
    const label = "Ekim'in 30'una göre +₺1.200";
    expect(find.text(label), findsOneWidget);
    expect(
      t.widget<Text>(find.text(label)).style?.color,
      MelfiColors.light.income,
    );
    expect(
      (t.widget<Container>(chip(label).first).decoration as BoxDecoration)
          .color,
      MelfiColors.light.incomeSoft,
    );
  });

  testWidgets('only the days so far of last month count', (t) async {
    await pumpHome(
      t,
      clock: () => DateTime(2026, 11, 5, 12),
      moves: [
        ...novemberMoves().where((m) => m.date.day <= 5),
        ...octoberMoves(),
      ],
    );
    // Ekim 1–5: ₺40.000 in. Kasım 1–5: ₺42.000 in, ₺1.000 out.
    expect(find.text("Ekim'in 5'ine göre +₺1.000"), findsOneWidget);
  });

  testWidgets('a worse month is danger', (t) async {
    await pumpHome(
      t,
      moves: [...novemberMoves(), ...octoberMoves(income: 5000000, expense: 0)],
    );
    const label = "Ekim'in 30'una göre −₺10.950";
    expect(find.text(label), findsOneWidget);
    expect(
      t.widget<Text>(find.text(label)).style?.color,
      MelfiColors.light.danger,
    );
    expect(
      (t.widget<Container>(chip(label).first).decoration as BoxDecoration)
          .color,
      MelfiColors.light.dangerSoft,
    );
  });

  testWidgets('no chip without a previous month', (t) async {
    await pumpHome(t, moves: novemberMoves());
    expect(find.textContaining('göre'), findsNothing);
    expect(find.text('İlk kayıt ayı'), findsNothing);
  });

  testWidgets('a past month compares with all of the month before', (t) async {
    final container = await pumpHome(
      t,
      moves: [
        ...novemberMoves(),
        ...octoberMoves(),
        mv(
          'sep',
          kind: 'income',
          amount: 100000,
          date: DateTime(2026, 9, 30),
          note: 'Eylül',
          category: 'maas',
          account: 'is',
        ),
      ],
    );
    container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
    await t.pumpAndSettle();
    // Ekim ₺37.850 left against all of Eylül, ₺1.000.
    expect(find.text("Eylül'e göre +₺36.850"), findsOneWidget);
  });

  testWidgets('Giden going down is green', (t) async {
    await pumpHome(
      t,
      moves: [...novemberMoves(), ...octoberMoves(expense: 500000)],
    );
    // ₺2.950 out against ₺5.000: ₺2.050 less.
    final diff = find.text('−₺2.050');
    expect(diff, findsOneWidget);
    expect(t.widget<Text>(diff).style?.color, MelfiColors.light.income);
    // ₺42.000 in against ₺40.000: up, green too.
    expect(
      t.widget<Text>(find.text('+₺2.000')).style?.color,
      MelfiColors.light.income,
    );
  });

  testWidgets('the chart switch shows the cumulative line and keeps it '
      'across months', (t) async {
    final container = await pumpHome(
      t,
      moves: [...novemberMoves(), ...octoberMoves()],
    );
    expect(find.byKey(const Key('dailyBars')), findsOneWidget);
    expect(find.text('Günlük harcama'), findsOneWidget);
    await t.tap(find.text('Birikimli'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('cumulativeChart')), findsOneWidget);
    expect(find.byKey(const Key('dailyBars')), findsNothing);
    expect(find.text('Birikimli net'), findsOneWidget);
    container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('cumulativeChart')), findsOneWidget);
  });

  testWidgets('no footnote on the phone', (t) async {
    await pumpHome(t, moves: [...novemberMoves(), ...octoberMoves()]);
    expect(find.textContaining('aynı günüyle'), findsNothing);
  });

  testWidgets('the eye hides and shows amounts', (t) async {
    await withSemantics(t, () async {
      await pumpHome(t, moves: novemberMoves());
      expect(find.bySemanticsLabel('Tutarları göster'), findsNothing);
      await t.tap(find.bySemanticsLabel('Tutarları gizle'));
      await t.pumpAndSettle();
      expect(heroText(t), '₺***');
      expect(find.bySemanticsLabel('Tutarları göster'), findsOneWidget);
      final digits = RegExp(r'₺\d|\d₺');
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        expect(digits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
      }
      final stored = await t.runAsync(db.readSettings);
      expect(stored?['hide_amounts'], '1');

      await t.tap(find.bySemanticsLabel('Tutarları göster'));
      await t.pumpAndSettle();
      expect(heroText(t), '₺39.050');
      final back = await t.runAsync(db.readSettings);
      expect(back?['hide_amounts'], '0');
    });
  });

  testWidgets("today's bar is selected; tap and drag pick a day", (t) async {
    await withSemantics(t, () async {
      await pumpHome(t, moves: novemberMoves());
      final colors = MelfiColors.light;
      Color colorOf(int day) {
        final inner = find.descendant(
          of: bar(day),
          matching: find.byType(AnimatedContainer),
        );
        return ((t.widget<AnimatedContainer>(inner).decoration)
                as BoxDecoration)
            .color!;
      }

      expect(colorOf(30), colors.accent);
      expect(colorOf(3), colors.faint);
      expect(colorOf(4), colors.surface);
      expect(t.getSize(bar(4)).height, 3);
      expect(t.getSize(bar(3)).height, barHeight(100000).toDouble());

      await t.tapAt(t.getCenter(bar(3)));
      await t.pumpAndSettle();
      expect(find.text('3 Kasım · ₺1.000'), findsOneWidget);
      expect(colorOf(3), colors.accent);
      expect(colorOf(30), colors.faint);

      final from = t.getCenter(bar(5));
      final to = t.getCenter(bar(12));
      await t.dragFrom(from, Offset(to.dx - from.dx, 0));
      await t.pumpAndSettle();
      expect(find.text('12 Kasım · ₺1.500'), findsOneWidget);
    });
  });

  testWidgets('the bars are one adjustable node', (t) async {
    await withSemantics(t, () async {
      await pumpHome(t, moves: novemberMoves());
      final bars = find.byKey(const Key('dailyBars'));
      expect(
        t.getSemantics(bars),
        isSemantics(
          label: 'Gün seç',
          value: '30 Kasım · ₺450',
          hasDecreaseAction: true,
          hasIncreaseAction: false,
        ),
      );
      t.semantics.performAction(
        find.semantics.byLabel('Gün seç'),
        SemanticsAction.decrease,
      );
      await t.pumpAndSettle();
      expect(t.getSemantics(bars).value, '29 Kasım · ₺0');
    });
  });

  testWidgets('the picked day resets when the month changes', (t) async {
    final container = await pumpHome(
      t,
      moves: [...novemberMoves(), ...octoberMoves()],
    );
    await t.tapAt(t.getCenter(bar(3)));
    await t.pumpAndSettle();
    expect(find.text('3 Kasım · ₺1.000'), findsOneWidget);

    container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
    await t.pumpAndSettle();
    expect(pickedDay(t), 1);
    expect(find.text('3 Kasım · ₺1.000'), findsNothing);

    container.read(selectedMonthProvider.notifier).thisMonth();
    await t.pumpAndSettle();
    expect(pickedDay(t), 30);
  });

  testWidgets('Gider ekle and Gelir open the form with the right type', (
    t,
  ) async {
    await withSemantics(t, () async {
      await pumpHome(t);
      bool selected(String label) {
        final sheet = find.byKey(const Key('sheet'));
        final node = t.getSemantics(
          find.descendant(of: sheet, matching: find.bySemanticsLabel(label)),
        );
        return node.flagsCollection.isSelected.toBoolOrNull() ?? false;
      }

      await t.tap(find.text('Gider ekle'));
      await t.pumpAndSettle();
      expect(selected('Gider'), isTrue);
      expect(selected('Gelir'), isFalse);
      await t.tapAt(const Offset(195, 20));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sheet')), findsNothing);

      await t.tap(find.text('Gelir'));
      await t.pumpAndSettle();
      expect(selected('Gelir'), isTrue);
      expect(selected('Gider'), isFalse);
    });
  });

  testWidgets('the accounts tile opens Hesaplar', (t) async {
    await pumpHome(t);
    expect(find.text('Hesaplarda'), findsOneWidget);
    expect(find.text('₺12.950'), findsOneWidget);
    expect(find.text('Maaş hesabı'), findsOneWidget);
    await t.tap(find.text('Hesaplarda'));
    await t.pumpAndSettle();
    expect(find.text('Toplam bakiye'), findsOneWidget);
    expect(find.text('Toplam borç'), findsNothing);
  });

  testWidgets('a card opens in Cüzdan, selected', (t) async {
    await pumpHome(t, wallet: walletWith(cards: 2));
    await t.ensureVisible(find.byType(MiniCard).last);
    await t.pumpAndSettle();
    expect(find.text('Kartlar'), findsOneWidget);
    expect(find.text('Borç ₺12.000'), findsOneWidget);
    expect(find.byType(MiniCard), findsNWidgets(2));
    await t.tap(find.byType(MiniCard).last);
    await t.pumpAndSettle();
    expect(find.text('Tüm kartlar'), findsOneWidget);
    expect(find.text('Hesaplar'), findsNothing);
  });

  testWidgets('a card tap clicks once', (t) async {
    await pumpHome(t, wallet: walletWith(cards: 2));
    await t.ensureVisible(find.byType(MiniCard).last);
    await t.pumpAndSettle();
    final log = recordHaptics(t);
    await t.tap(find.byType(MiniCard).last);
    await t.pumpAndSettle();
    expect(log, ['selectionClick']);
  });

  testWidgets('the debt by Kartlar opens all cards', (t) async {
    final container = await pumpHome(t, wallet: walletWith(cards: 2));
    container.read(walletViewProvider.notifier).showCard('max');
    await t.ensureVisible(find.text('Borç ₺12.000'));
    await t.pumpAndSettle();
    await t.tap(find.text('Borç ₺12.000'));
    await t.pumpAndSettle();
    expect(find.text('Toplam borç'), findsOneWidget);
    expect(find.text('Tüm kartlar'), findsNothing);
  });

  testWidgets('no cards offers Kart ekle', (t) async {
    await pumpHome(t, wallet: testWallet());
    expect(find.text('Kartlar'), findsOneWidget);
    expect(find.text('Kart ekle'), findsOneWidget);
    expect(find.byType(MiniCard), findsNothing);
    expect(find.textContaining('Borç'), findsNothing);
  });

  testWidgets('one or two cards share the row, nothing cut off', (t) async {
    for (final count in [1, 2]) {
      await pumpHome(t, wallet: walletWith(cards: count));
      final tile = t.getRect(find.byType(CardsTile));
      final cards = [
        for (final e in find.byType(MiniCard).evaluate())
          t.getRect(find.byWidget(e.widget)),
      ];
      expect(cards.first.left, moreOrLessEquals(tile.left + 18));
      expect(cards.last.right, moreOrLessEquals(tile.right - 18));
      expect(cards.map((r) => r.width).toSet(), hasLength(1));
      expect(cards.first.height, 106);
      expect(find.byType(CardsStrip), findsNothing, reason: '$count');
    }
  });

  testWidgets('three cards: the strip runs to the tile edge', (t) async {
    await pumpHome(t, wallet: walletWith(cards: 3));
    final tile = t.getRect(find.byType(CardsTile));
    final strip = t.getRect(find.byType(CardsStrip));
    expect(strip.left, moreOrLessEquals(tile.left));
    expect(strip.right, moreOrLessEquals(tile.right));
    // The first card lines up with the rest of the tile.
    expect(
      t.getRect(find.byType(MiniCard).first).left,
      moreOrLessEquals(tile.left + 18),
    );
  });

  testWidgets('mini cards draw their pattern', (t) async {
    await pumpHome(t, wallet: walletWith());
    final pattern = find.descendant(
      of: find.byType(MiniCard),
      matching: find.byKey(const Key('miniPattern')),
    );
    expect(pattern, findsOneWidget);
    expect(pattern, isNot(paintsNothing));
  });

  testWidgets('mini cards show name, digits, debt and use', (t) async {
    await pumpHome(t, wallet: walletWith());
    final width = t.getSize(find.byType(MiniCard)).width;
    expect(find.text('Maximum'), findsOneWidget);
    expect(find.text('••4821'), findsOneWidget);
    expect(find.text('₺6.000'), findsOneWidget);
    final fill = t.getSize(
      find.descendant(
        of: find.byType(MiniCard),
        matching: find.byType(FractionallySizedBox),
      ),
    );
    expect(fill.width, closeTo((width - 2 - 24) * 0.25, 0.5));
  });

  testWidgets('the card strip drags with a mouse', (t) async {
    await pumpHome(t, wallet: walletWith(cards: 3));
    final first = find.byType(MiniCard).first;
    await t.ensureVisible(first);
    await t.pumpAndSettle();
    final before = t.getTopLeft(first).dx;
    final gesture = await t.startGesture(
      t.getCenter(first),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.up();
    await t.pumpAndSettle();
    expect(t.getTopLeft(first).dx, lessThan(before - 50));
  });

  testWidgets("Bugün shows today's rows; Tümü opens Hareketler", (t) async {
    await pumpHome(t, size: const Size(390, 2000), moves: novemberMoves());
    expect(find.text('Bugün'), findsOneWidget);
    expect(find.byType(MoveRow), findsOneWidget);
    expect(find.text('Kahve'), findsOneWidget);
    expect(find.text('Migros'), findsNothing);

    await t.tap(find.text('Kahve'));
    await t.pumpAndSettle();
    expect(find.text('Ayrıntı'), findsOneWidget);
    await t.tapAt(const Offset(195, 20));
    await t.pumpAndSettle();

    await t.tap(find.text('Tümü'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Bu ayda kayıt yok.'), findsNothing);
  });

  testWidgets(
    'a past month: banner, its figures, current balance and cards; Bu aya dön',
    (t) async {
      final container = await pumpHome(
        t,
        size: const Size(390, 1600),
        moves: [...novemberMoves(), ...octoberMoves()],
      );
      expect(find.text('Geçmiş bir aya bakıyorsun'), findsNothing);

      container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
      await t.pumpAndSettle();
      expect(find.text('Geçmiş bir aya bakıyorsun'), findsOneWidget);
      expect(find.text('Ekim 2026 kalanı'), findsOneWidget);
      expect(find.text('Bu ay kalan'), findsNothing);
      expect(heroText(t), '₺37.850');
      expect(find.text('Ekim gideri'), findsOneWidget);
      expect(find.text('Kahve'), findsNothing);
      // The balance row and cards stay current.
      expect(find.text('₺12.950'), findsOneWidget);
      expect(find.byType(MiniCard), findsOneWidget);
      // Nothing before Ekim: no chip.
      expect(find.textContaining('göre'), findsNothing);

      await t.tap(find.text('Bu aya dön'));
      await t.pumpAndSettle();
      expect(find.text('Geçmiş bir aya bakıyorsun'), findsNothing);
      expect(find.text('Bu ay kalan'), findsOneWidget);
      expect(heroText(t), '₺39.050');
    },
  );

  testWidgets('the month label opens the picker', (t) async {
    await withSemantics(t, () async {
      await pumpHome(t, moves: novemberMoves());
      expect(find.bySemanticsLabel('Ay seç, Kasım 2026'), findsOneWidget);
      await t.tap(find.text('Kasım 2026'));
      await t.pumpAndSettle();
      expect(find.text('Ay seç'), findsOneWidget);
    });
  });

  testWidgets('the month follows midnight', (t) async {
    var now = DateTime(2026, 11, 30, 23);
    await pumpHome(t, clock: () => now);
    expect(find.text('Kasım 2026'), findsOneWidget);
    expect(pickedDay(t), 30);

    now = DateTime(2026, 12, 1, 0, 0, 5);
    await t.pump(const Duration(hours: 1, seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Aralık 2026'), findsOneWidget);
    expect(pickedDay(t), 1);
    expect(find.text('Bu ay kalan'), findsOneWidget);
  });

  testWidgets('a first launch', (t) async {
    await pumpHome(t, wallet: testWallet());
    expect(heroText(t), '₺0');
    expect(find.textContaining('göre'), findsNothing);
    await t.scrollUntilVisible(
      find.text('Bugün kayıt yok.'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(MoveRow), findsNothing);
    expect(find.text('Kart ekle'), findsOneWidget);
    expect(
      find.text('Harcamalara sınır koy, burada görünsün.'),
      findsOneWidget,
    );
  });

  testWidgets('the phone has none of the web-only parts', (t) async {
    await pumpHome(
      t,
      size: const Size(390, 2400),
      moves: [...novemberMoves(), ...octoberMoves()],
      wallet: walletWith(),
    );
    expect(inHome(find.text('Nereye gitti')), findsNothing);
    expect(inHome(find.byType(DueStrip)), findsNothing);
    expect(inHome(find.byKey(const Key('planCard'))), findsNothing);
  });

  testWidgets('the tiles and their links sit at the right edge', (t) async {
    await pumpHome(
      t,
      size: const Size(600, 1100),
      moves: [
        mv(
          'a',
          kind: 'income',
          amount: 700,
          date: DateTime(2026, 11, 2),
          note: 'A',
          category: 'maas',
          account: 'is',
        ),
      ],
      wallet: walletWith(cash: 500, bank: 0),
    );
    final screenRight = t.getTopRight(find.byType(HomeScreen)).dx;
    final tileRight = t.getTopRight(find.byType(MonthTile)).dx;
    expect(tileRight, closeTo(screenRight - 20, 1));
    expect(
      t.getTopRight(find.byType(MSegmented<ChartMode>)).dx,
      closeTo(tileRight - 18, 1),
    );

    final cardsRight = t.getTopRight(find.byType(CardsTile)).dx;
    expect(cardsRight, closeTo(screenRight - 20, 1));
    expect(
      t.getTopRight(find.text('Borç ₺6.000')).dx,
      closeTo(cardsRight - 18 - 4, 1),
    );
    // The budget tile ends at the right edge beside the accounts.
    expect(
      t.getTopRight(find.byType(BudgetTile)).dx,
      closeTo(screenRight - 20, 1),
    );

    await t.ensureVisible(find.text('Tümü'));
    await t.pumpAndSettle();
    expect(
      t.getTopRight(find.text('Tümü')).dx,
      closeTo(t.getTopRight(find.byType(TodayTile)).dx - 18 - 4, 1),
    );
  });

  testWidgets('the chip keeps the right edge', (t) async {
    await pumpHome(
      t,
      size: const Size(600, 844),
      moves: [
        mv(
          'a',
          kind: 'income',
          amount: 700,
          date: DateTime(2026, 11, 2),
          note: 'A',
          category: 'maas',
          account: 'is',
        ),
        mv(
          'b',
          kind: 'income',
          amount: 300,
          date: DateTime(2026, 10, 2),
          note: 'B',
          category: 'maas',
          account: 'is',
        ),
      ],
    );
    final tileRight = t.getTopRight(find.byType(MonthTile)).dx;
    final pill = find.ancestor(
      of: find.text("Ekim'in 30'una göre +₺4"),
      matching: find.byType(Container),
    );
    expect(t.getTopRight(pill.first).dx, closeTo(tileRight - 18, 1));
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    final container = await pumpHome(
      t,
      size: const Size(320, 640),
      textScale: 1.6,
      moves: [
        mv(
          'big',
          kind: 'income',
          amount: 99999999999,
          date: DateTime(2026, 11, 2),
          note: 'Çok uzun bir gelir açıklaması denemesi burada',
          category: 'maas',
          account: 'is',
        ),
        mv(
          'out',
          amount: 88888888,
          date: DateTime(2026, 11, 29),
          note: 'Çok uzun bir harcama açıklaması denemesi burada',
          category: 'market',
          card: 'max',
        ),
        ...octoberMoves(),
      ],
      wallet: walletWith(cards: 3, bank: 99999999999),
    );
    expect(t.takeException(), isNull);
    for (var i = 0; i < 4; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -300));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'scrolled $i');
    }

    container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: 'past month');
    await t.drag(find.byType(ListView).first, const Offset(0, 2000));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: 'past month top');
  });

  group('summary card', () {
    Future<void> reveal(WidgetTester t, String title) async {
      await t.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.text(title));
      await t.pumpAndSettle();
    }

    testWidgets('names the month and opens its summary', (t) async {
      await pumpHome(t, moves: novemberMoves());
      await reveal(t, 'Kasım özeti');
      expect(
        find.text('Belge oluştur, bir yapay zekâ ile tartış'),
        findsOneWidget,
      );
      expect(
        t.getTopLeft(find.text('Kasım özeti')).dy,
        greaterThan(t.getTopLeft(find.text('Bugün')).dy),
      );
      await t.tap(find.text('Kasım özeti'));
      await t.pumpAndSettle();
      expect(find.text('Ay sonu özeti'), findsOneWidget);
      expect(find.text('Önizleme · melfi-2026-11.md'), findsOneWidget);
    });

    testWidgets('follows the month looked at', (t) async {
      final container = await pumpHome(
        t,
        moves: [...novemberMoves(), ...octoberMoves()],
      );
      container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
      await t.pumpAndSettle();
      await reveal(t, 'Ekim özeti');
      await t.tap(find.text('Ekim özeti'));
      await t.pumpAndSettle();
      expect(find.text('Önizleme · melfi-2026-10.md'), findsOneWidget);
    });

    testWidgets('a month without records has none', (t) async {
      await pumpHome(t);
      await t.drag(find.byType(ListView).first, const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(find.textContaining('özeti'), findsNothing);
    });
  });

  group('budget and next tiles', () {
    /// November spends ₺1.000 in Market, ₺450 in Yemek and ₺1.500 in Diğer.
    List<Category> limits({int? market, int? yemek, int? other}) => [
      catRow('market', name: 'Market', order: 0, limit: market),
      catRow('yemek', name: 'Yemek', order: 1, limit: yemek),
      catRow('diger', name: 'Diğer', fallback: true, order: 2, limit: other),
      catRow('maas', name: 'Maaş', kind: 'income'),
    ];

    final netflix = rec('netflix', name: 'Netflix', amount: 22999, day: 1);
    final spotify = rec('spotify', name: 'Spotify', amount: 5999, day: 3);
    final gym = rec('gym', name: 'Spor', amount: 90000, day: 9);

    Finder inTile(Type type, Finder f) =>
        find.descendant(of: find.byType(type), matching: f);

    Future<void> reveal(WidgetTester t, Type type) async {
      await t.scrollUntilVisible(
        find.byType(type),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.byType(type));
      await t.pumpAndSettle();
    }

    testWidgets('rings for the limited categories, overs first', (t) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 80000, yemek: 300000, other: 800000),
      );
      await reveal(t, BudgetTile);
      expect(inTile(BudgetTile, find.byType(MeterRing)), findsNWidgets(3));
      expect(
        t.getCenter(inTile(BudgetTile, find.text('Market'))).dx,
        lessThan(t.getCenter(inTile(BudgetTile, find.text('Diğer'))).dx),
      );
      expect(inTile(BudgetTile, find.text('1 bütçe aşıldı')), findsOneWidget);
      // The accounts share the row.
      expect(
        t.getTopLeft(find.byType(BudgetTile)).dy,
        t.getTopLeft(find.byType(AccountsTile)).dy,
      );
    });

    testWidgets('a tap opens the Bütçe tab', (t) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 800000),
      );
      await reveal(t, BudgetTile);
      await t.tap(inTile(BudgetTile, find.text('Market')));
      await t.pumpAndSettle();
      expect(find.byType(BudgetScreen), findsOneWidget);
      expect(find.text('Harcanan'), findsOneWidget);
    });

    testWidgets('without a limit it offers Bütçe koy', (t) async {
      await pumpHome(t, moves: novemberMoves());
      await reveal(t, BudgetTile);
      await t.tap(find.text('Bütçe koy'));
      await t.pumpAndSettle();
      expect(find.byType(BudgetScreen), findsOneWidget);
    });

    testWidgets('the next two rules sit beside the summary', (t) async {
      await pumpHome(t, moves: novemberMoves(), rules: [gym, spotify, netflix]);
      await reveal(t, NextTile);
      expect(inTile(NextTile, find.text('Netflix')), findsOneWidget);
      expect(inTile(NextTile, find.text('Yarın')), findsOneWidget);
      expect(inTile(NextTile, find.text('Spotify')), findsOneWidget);
      expect(inTile(NextTile, find.text('Spor')), findsNothing);
      expect(
        t.getTopLeft(find.byType(NextTile)).dy,
        t.getTopLeft(find.byType(RecapTile)).dy,
      );
      await t.tap(find.text('Netflix'));
      await t.pumpAndSettle();
      expect(find.text('Aylık sabit gider'), findsOneWidget);
    });

    testWidgets('without rules the summary takes the row', (t) async {
      await pumpHome(t, moves: novemberMoves());
      await reveal(t, RecapTile);
      expect(find.byType(NextTile), findsNothing);
      expect(
        t.getSize(find.byType(RecapTile)).width,
        t.getSize(find.byType(TodayTile)).width,
      );
    });

    testWidgets('hidden amounts show no digit', (t) async {
      await pumpHome(
        t,
        size: const Size(390, 2400),
        moves: novemberMoves(),
        categories: limits(market: 80000),
        rules: [netflix],
        prefs: const AppPrefs(hideAmounts: true),
      );
      for (final type in [BudgetTile, NextTile, AccountsTile, CardsTile]) {
        expect(
          inTile(type, find.textContaining(RegExp(r'₺\d'))),
          findsNothing,
          reason: '$type',
        );
      }
    });
  });

  group('the phone layout', () {
    List<(double, double, int)> orders(WidgetTester t) => [
      for (final e in find.byType(Enter).evaluate())
        (
          t.getTopLeft(find.byWidget(e.widget)).dy,
          t.getTopLeft(find.byWidget(e.widget)).dx,
          (e.widget as Enter).order,
        ),
    ];

    /// What each [Enter] wraps its tile in right now.
    List<Widget> wrappers(WidgetTester t) {
      final found = <Widget>[];
      for (final e in find.byType(Enter).evaluate()) {
        e.visitChildren((builder) {
          if (builder.widget is! AnimatedBuilder) return;
          builder.visitChildren((w) => found.add(w.widget));
        });
      }
      return found;
    }

    testWidgets('phone tiles come in reading order', (t) async {
      await pumpHome(
        t,
        size: const Size(390, 2400),
        moves: [...novemberMoves(), ...octoberMoves()],
        rules: [rec('netflix', name: 'Netflix', amount: 22999, day: 1)],
        pending: [
          mv(
            'p1',
            amount: 2500000,
            note: 'Kira',
            status: 'pending',
            account: 'is',
          ),
        ],
      );
      final found = orders(t)
        ..sort(
          (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
        );
      expect([for (final f in found) f.$3], [0, 1, 2, 3, 4, 5, 6, 7]);
      // The add buttons sit between the month tile and the rest.
      final add = t.getTopLeft(find.byType(AddButtons)).dy;
      expect(add, greaterThan(t.getBottomLeft(find.byType(MonthTile)).dy));
      expect(add, lessThan(t.getTopLeft(find.byType(PendingTile)).dy));
    });

    testWidgets('a past month has no budget, warnings or next rules, and says '
        'Son hareketler', (t) async {
      final container = await pumpHome(
        t,
        size: const Size(390, 2400),
        moves: [...novemberMoves(), ...octoberMoves()],
        rules: [rec('netflix', name: 'Netflix', amount: 22999, day: 1)],
        wallet: paymentWallet(),
      );
      expect(find.byKey(const Key('cardWarn-max')), findsOneWidget);
      container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
      await t.pumpAndSettle();
      expect(find.byType(BudgetTile), findsNothing);
      expect(find.byType(NextTile), findsNothing);
      expect(find.byKey(const Key('cardWarn-max')), findsNothing);
      expect(find.text('Son hareketler'), findsOneWidget);
      expect(find.text('Ekim gideri'), findsOneWidget);
      // The accounts take the whole row.
      expect(
        t.getSize(find.byType(AccountsTile)).width,
        t.getSize(find.byType(CardsTile)).width,
      );
    });

    testWidgets('a past month leaves the pending tile out, as on the web', (
      t,
    ) async {
      final container = await pumpHome(
        t,
        moves: [...novemberMoves(), ...octoberMoves()],
        recurring: LivePending([
          mv(
            'p1',
            amount: 2500000,
            note: 'Kira',
            status: 'pending',
            account: 'is',
          ),
        ]),
      );
      expect(find.byType(PendingTile), findsOneWidget);
      container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
      await t.pumpAndSettle();
      expect(find.byType(PendingTile), findsNothing);
      container.read(selectedMonthProvider.notifier).thisMonth();
      await t.pumpAndSettle();
      expect(find.text('Onay bekleyenler'), findsOneWidget);
    });

    testWidgets('confirming the last pending row folds its tile away', (
      t,
    ) async {
      final live = LivePending([
        mv(
          'p1',
          amount: 2500000,
          note: 'Kira',
          status: 'pending',
          account: 'is',
        ),
      ]);
      await pumpHome(t, recurring: live);
      final add = find.byType(AddButtons);
      double below() =>
          t.getTopLeft(find.byType(AccountsTile)).dy - t.getBottomLeft(add).dy;
      final open = below();
      await t.tap(find.byKey(const Key('confirm-p1')));
      await t.pump();
      await t.pump(Motion.fold ~/ 3);
      expect(find.text('Onay bekleyenler'), findsOneWidget);
      expect(below(), lessThan(open));
      expect(below(), greaterThan(12));
      await t.pumpAndSettle();
      expect(find.text('Onay bekleyenler'), findsNothing);
      expect(below(), 12);
    });

    testWidgets('rows swap at once between two past months', (t) async {
      final container = await pumpHome(
        t,
        size: const Size(390, 2400),
        moves: [
          ...novemberMoves(),
          ...octoberMoves(),
          mv(
            'sep',
            amount: 1000,
            date: DateTime(2026, 9, 3),
            note: 'Eylül gideri',
            category: 'market',
            account: 'is',
          ),
        ],
      );
      final month = container.read(selectedMonthProvider.notifier);
      month.show(YearMonth(2026, 10));
      await t.pumpAndSettle();
      month.show(YearMonth(2026, 9));
      await t.pumpAndSettle();
      month.show(YearMonth(2026, 10));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      // Every row rests: none opens or closes.
      final rows = t.widgetList<SizeTransition>(
        find.descendant(
          of: find.byType(TodayTile),
          matching: find.byType(SizeTransition),
        ),
      );
      expect(rows.map((r) => r.sizeFactor.value), everyElement(1.0));
      expect(find.text('Ekim gideri'), findsOneWidget);
      expect(find.text('Eylül gideri'), findsNothing);
    });

    testWidgets('the intro plays when Özet opens', (t) async {
      await pumpHome(t, moves: novemberMoves(), settle: false);
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(wrappers(t).whereType<Opacity>(), isNotEmpty);
      await t.pumpAndSettle();
      expect(wrappers(t).whereType<Opacity>(), isEmpty);
    });

    testWidgets('tiles that load after the intro show at rest', (t) async {
      final moves = _LateMoves(moves: novemberMoves());
      await pumpHome(t, fakeMoves: moves, settle: false);
      await t.pump();
      await t.pump(Motion.introWindow);
      expect(find.byType(MonthTile), findsNothing);
      moves.gate.complete();
      await t.pump();
      await t.pump();
      expect(find.byType(MonthTile), findsOneWidget);
      expect(wrappers(t).whereType<Opacity>(), isEmpty);
      expect(wrappers(t).whereType<Transform>(), isEmpty);
      await t.pumpAndSettle();
    });
  });
}

/// Holds every month's movements back until [gate] completes.
class _LateMoves extends FakeMoves {
  _LateMoves({super.moves});

  final gate = Completer<void>();

  @override
  Stream<List<Movement>> watchMonth(YearMonth m) async* {
    await gate.future;
    yield* super.watchMonth(m);
  }
}
