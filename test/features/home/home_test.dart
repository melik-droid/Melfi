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
import 'package:melfi/features/wallet/wallet_ui.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/home/home_parts.dart';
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
            moves: FakeMoves(moves: moves),
            categories: FakeCategories(categories: categories),
            recurring: FakeRecurring(rules: rules ?? const []),
          ),
        ],
        child: MelfiApp(router: router),
      ),
    );
    await t.pumpAndSettle();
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
      expect(heroText(t), '₺•••');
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

  testWidgets('the balance row opens Hesaplar', (t) async {
    await pumpHome(t);
    expect(find.text('Hesaplarda toplam'), findsOneWidget);
    expect(find.text('₺12.950'), findsOneWidget);
    expect(find.text('Maaş hesabı ₺12.500 · Nakit ₺450'), findsOneWidget);
    await t.tap(find.text('Hesaplarda toplam'));
    await t.pumpAndSettle();
    expect(find.text('Toplam bakiye'), findsOneWidget);
    expect(find.text('Toplam borç'), findsNothing);
  });

  testWidgets('a card opens in Cüzdan, selected', (t) async {
    await pumpHome(t, wallet: walletWith(cards: 2));
    expect(find.text('Kartlar'), findsOneWidget);
    expect(find.text('Cüzdan · borç ₺12.000'), findsOneWidget);
    expect(find.byType(MiniCard), findsNWidgets(2));
    await t.tap(find.byType(MiniCard).last);
    await t.pumpAndSettle();
    expect(find.text('Tüm kartlar'), findsOneWidget);
    expect(find.text('Hesaplar'), findsNothing);
  });

  testWidgets('a card tap clicks once', (t) async {
    await pumpHome(t, wallet: walletWith(cards: 2));
    final log = recordHaptics(t);
    await t.tap(find.byType(MiniCard).last);
    await t.pumpAndSettle();
    expect(log, ['selectionClick']);
  });

  testWidgets('Cüzdan · borç opens all cards', (t) async {
    final container = await pumpHome(t, wallet: walletWith(cards: 2));
    container.read(walletViewProvider.notifier).showCard('max');
    await t.tap(find.text('Cüzdan · borç ₺12.000'));
    await t.pumpAndSettle();
    expect(find.text('Toplam borç'), findsOneWidget);
    expect(find.text('Tüm kartlar'), findsNothing);
  });

  testWidgets('no cards, no card strip', (t) async {
    await pumpHome(t, wallet: testWallet());
    expect(find.text('Kartlar'), findsNothing);
    expect(find.byType(MiniCard), findsNothing);
    expect(find.textContaining('Cüzdan · borç'), findsNothing);
  });

  testWidgets('mini cards show name, digits, debt and use', (t) async {
    await pumpHome(t, wallet: walletWith());
    expect(t.getSize(find.byType(MiniCard)), const Size(168, 106));
    expect(find.text('Maximum'), findsOneWidget);
    expect(find.text('••4821'), findsOneWidget);
    expect(find.text('₺6.000'), findsOneWidget);
    final fill = t.getSize(
      find.descendant(
        of: find.byType(MiniCard),
        matching: find.byType(FractionallySizedBox),
      ),
    );
    expect(fill.width, closeTo((168 - 2 - 24) * 0.25, 0.5));
  });

  testWidgets('the card strip drags with a mouse', (t) async {
    await pumpHome(t, wallet: walletWith(cards: 3));
    final first = find.byType(MiniCard).first;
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

  testWidgets('recent shows the first four; Tümü opens Hareketler', (t) async {
    await pumpHome(
      t,
      // Tall enough for the list under the cards to be built.
      size: const Size(390, 1400),
      moves: [
        ...novemberMoves(),
        mv(
          'extra',
          amount: 5000,
          date: DateTime(2026, 11, 20),
          note: 'Taksi',
          category: 'ulasim',
          account: 'is',
        ),
      ],
    );
    expect(find.text('Son hareketler'), findsOneWidget);
    expect(find.byType(MoveRow), findsNWidgets(4));
    expect(find.text('Kahve'), findsOneWidget);
    expect(find.text('Taksi'), findsOneWidget);
    expect(find.text('Fatura'), findsOneWidget);
    expect(find.text('Migros'), findsOneWidget);
    expect(find.text('Maaş'), findsNothing);

    await t.ensureVisible(find.text('Migros'));
    await t.pumpAndSettle();
    await t.tap(find.text('Migros'));
    await t.pumpAndSettle();
    expect(find.text('Ayrıntı'), findsOneWidget);
    await t.tapAt(const Offset(195, 20));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Tümü'));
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
    expect(find.text('Bu ayda kayıt yok.'), findsOneWidget);
    expect(find.byType(MoveRow), findsNothing);
    expect(find.text('Kartlar'), findsNothing);
  });

  testWidgets('nothing from later stages', (t) async {
    await pumpHome(
      t,
      moves: [...novemberMoves(), ...octoberMoves()],
      wallet: walletWith(),
    );
    for (final text in [
      'Ödeme gir',
      'Bütçe',
      'Sıradaki tekrarlayan',
      'Tekrarlayan',
    ]) {
      expect(inHome(find.text(text)), findsNothing, reason: text);
    }
    expect(inHome(find.textContaining('Bütçe')), findsNothing);
  });

  testWidgets('the month tile and the balance chevron sit at the right edge '
      'with short text', (t) async {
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

    final balanceRight = t.getTopRight(find.byType(BalanceRow)).dx;
    expect(balanceRight, closeTo(screenRight - 20, 1));
    expect(
      t
          .getTopRight(
            find.descendant(
              of: find.byType(BalanceRow),
              matching: find.byIcon(Lu.chevronRight),
            ),
          )
          .dx,
      closeTo(balanceRight - 15, 1),
    );

    await t.ensureVisible(find.text('Tümü'));
    await t.pumpAndSettle();
    expect(t.getTopRight(find.text('Tümü')).dx, closeTo(screenRight - 20, 1));
    expect(
      t.getTopRight(find.text('Cüzdan · borç ₺6.000')).dx,
      closeTo(screenRight - 20, 1),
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
        lessThan(t.getTopLeft(find.text('Son hareketler')).dy),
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

  group('budget card', () {
    /// November spends ₺1.000 in Market, ₺450 in Yemek and ₺1.500 in Diğer.
    List<Category> limits({int? market, int? yemek, int? other}) => [
      catRow('market', name: 'Market', order: 0, limit: market),
      catRow('yemek', name: 'Yemek', order: 1, limit: yemek),
      catRow('diger', name: 'Diğer', fallback: true, order: 2, limit: other),
      catRow('maas', name: 'Maaş', kind: 'income'),
    ];

    final netflix = rec('netflix', name: 'Netflix', amount: 22999, day: 1);

    Finder card() => find.byKey(const Key('planCard'));

    Finder inCard(Finder f) => find.descendant(of: card(), matching: f);

    Future<void> reveal(WidgetTester t) async {
      await t.scrollUntilVisible(
        card(),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(card());
      await t.pumpAndSettle();
    }

    ShareBar budgetBar(WidgetTester t) =>
        t.widget<ShareBar>(find.byKey(const Key('homeBudgetBar')));

    Color? colorOf(WidgetTester t, String text) =>
        t.widget<Text>(find.text(text)).style?.color;

    testWidgets('sums the limited categories and says all is well', (t) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 800000, yemek: 300000),
      );
      await reveal(t);
      expect(inCard(find.text('Bütçe')), findsOneWidget);
      expect(inCard(find.text('₺1.450 / ₺11.000')), findsOneWidget);
      expect(
        inCard(find.text('Tüm kategoriler sınırın içinde')),
        findsOneWidget,
      );
      expect(
        colorOf(t, 'Tüm kategoriler sınırın içinde'),
        MelfiColors.light.muted,
      );
      expect(budgetBar(t).share, closeTo(145000 / 1100000, 1e-9));
      expect(budgetBar(t).color, MelfiColors.light.text);
      expect(find.textContaining('Sıradaki tekrarlayan'), findsNothing);
    });

    testWidgets('names the categories near their limit', (t) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 105000, yemek: 50000),
      );
      await reveal(t);
      const note = 'Market, Yemek sınıra yaklaşıyor';
      expect(inCard(find.text(note)), findsOneWidget);
      expect(colorOf(t, note), MelfiColors.light.warn);
    });

    testWidgets('names every category over its limit, before the near ones', (
      t,
    ) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 80000, yemek: 30000, other: 155000),
      );
      await reveal(t);
      const note = 'Market ₺200 aşıldı · Yemek ₺150 aşıldı';
      expect(inCard(find.text(note)), findsOneWidget);
      expect(colorOf(t, note), MelfiColors.light.danger);
      expect(inCard(find.textContaining('yaklaşıyor')), findsNothing);
      // ₺2.950 of ₺2.650.
      expect(budgetBar(t).color, MelfiColors.light.dangerBar);
      expect(budgetBar(t).share, 1);
    });

    testWidgets('a tap opens the Bütçe tab', (t) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 800000),
      );
      await reveal(t);
      await t.tap(inCard(find.text('Bütçe')));
      await t.pumpAndSettle();
      expect(find.byType(BudgetScreen), findsOneWidget);
      expect(find.text('Harcanan'), findsOneWidget);
    });

    testWidgets('shares its card with the next rule, which opens the list', (
      t,
    ) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 800000),
        rules: [netflix],
      );
      await reveal(t);
      expect(inCard(find.text('Bütçe')), findsOneWidget);
      expect(inCard(find.text('Netflix')), findsOneWidget);
      expect(inCard(find.text('Sıradaki tekrarlayan · Yarın')), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Netflix')).dy,
        greaterThan(t.getTopLeft(inCard(find.text('Bütçe'))).dy),
      );
      await t.tap(find.text('Netflix'));
      await t.pumpAndSettle();
      expect(find.text('Aylık sabit gider'), findsOneWidget);
    });

    testWidgets('without a limit the next rule stands alone', (t) async {
      await pumpHome(t, moves: novemberMoves(), rules: [netflix]);
      await reveal(t);
      expect(inCard(find.text('Netflix')), findsOneWidget);
      expect(inCard(find.text('Bütçe')), findsNothing);
      expect(find.byKey(const Key('homeBudgetBar')), findsNothing);
    });

    testWidgets('with neither there is no card', (t) async {
      await pumpHome(t, moves: novemberMoves());
      await t.drag(find.byType(ListView).first, const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(card(), findsNothing);
    });

    testWidgets('a past month leaves it out', (t) async {
      final container = await pumpHome(
        t,
        moves: [...novemberMoves(), ...octoberMoves()],
        categories: limits(market: 800000),
        rules: [netflix],
      );
      container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
      await t.pumpAndSettle();
      await t.drag(find.byType(ListView).first, const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(card(), findsNothing);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      await pumpHome(
        t,
        moves: novemberMoves(),
        categories: limits(market: 80000),
        prefs: const AppPrefs(hideAmounts: true),
      );
      await reveal(t);
      expect(inCard(find.text('₺••• / ₺•••')), findsOneWidget);
      expect(inCard(find.text('Market ₺••• aşıldı')), findsOneWidget);
      expect(inCard(find.textContaining(RegExp(r'\d'))), findsNothing);
    });

    testWidgets('the figure sits at the right edge with short text', (t) async {
      await pumpHome(
        t,
        size: const Size(600, 844),
        moves: novemberMoves(),
        categories: limits(market: 800000),
      );
      await reveal(t);
      expect(
        t.getTopRight(find.text('₺1.000 / ₺8.000')).dx,
        closeTo(t.getTopRight(card()).dx - 15, 1),
      );
    });

    testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
      await pumpHome(
        t,
        size: const Size(320, 640),
        textScale: 1.6,
        moves: novemberMoves(),
        categories: limits(market: 1, yemek: 1, other: 999999999),
        rules: [netflix],
      );
      await reveal(t);
      expect(t.takeException(), isNull);
    });
  });
}
