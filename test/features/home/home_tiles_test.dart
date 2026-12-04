import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/budget.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/home/home_parts.dart';
import 'package:melfi/features/home/home_tiles.dart';
import 'package:melfi/features/wallet/card_face.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/recurring/recurring_model.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/recurring.dart';
import '../../support/sheet.dart';
import '../../support/wallet.dart';

/// Nakit ₺450, Maaş hesabı ₺12.500; Maximum owes ₺6.000 of ₺24.000 and
/// Bonus ₺1.000 of ₺60.000.
Wallet twoCards() => testWallet(
  accounts: [
    cashAcc(balance: 45000),
    acc('is', name: 'Maaş hesabı', balance: 1250000),
  ],
  cards: [
    cardRow('max', name: 'Maximum', debt: 600000, limit: 2400000),
    cardRow('bonus', name: 'Bonus', theme: 1, debt: 100000, order: 1),
  ],
  statements: [
    statementRow(0, cardId: 'max'),
    statementRow(0, cardId: 'bonus'),
  ],
);

BudgetLine line(
  String id,
  String name, {
  required int spent,
  int limit = 100000,
  BudgetState state = BudgetState.within,
}) => BudgetLine(
  category: catRow(id, name: name, limit: limit),
  spentKurus: spent,
  limitKurus: limit,
  state: state,
);

/// Ulaşım is full to the limit and comes first, yet Yemek, over it, leads.
Budget fourLines() => Budget([
  line('market', 'Market', spent: 40000),
  line('ulasim', 'Ulaşım', spent: 100000, state: BudgetState.near),
  line('yemek', 'Yemek', spent: 130000, state: BudgetState.over),
  line('eglence', 'Eğlence', spent: 10000),
]);

MoveView pendingView(String id, {String note = 'Kira', int amount = 2500000}) =>
    MoveView(
      move: mv(
        id,
        amount: amount,
        note: note,
        status: 'pending',
        date: DateTime(2026, 11, 28),
        account: 'is',
      ),
      title: note,
      meta: 'Maaş hesabı',
      tone: MoveTone.expense,
    );

RuleView ruleView(String id, String name, DateTime next, int amount) =>
    RuleView(
      rule: rec(id, name: name, amount: amount),
      next: next,
      payment: 'Maaş hesabı',
      payable: true,
    );

final _digits = RegExp(r'₺\d|\d₺');

void main() {
  Future<ProviderContainer> pump(
    WidgetTester t,
    Widget tile, {
    AppPrefs prefs = const AppPrefs(),
    Wallet? wallet,
    FakeRecurring? recurring,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: tile),
        textScale: textScale,
        overrides: ledgerOverrides(
          prefs: prefs,
          wallet: wallet ?? twoCards(),
          recurring: recurring,
        ),
      ),
    );
    await t.pumpAndSettle();
    return ProviderScope.containerOf(t.element(find.byType(Scaffold)));
  }

  void noDigits(WidgetTester t) {
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      final text = w.data ?? w.textSpan?.toPlainText() ?? '';
      expect(_digits.hasMatch(text), isFalse, reason: text);
    }
    for (final w in t.widgetList<RollingFigure>(find.byType(RollingFigure))) {
      expect(_digits.hasMatch(w.text), isFalse, reason: w.text);
    }
  }

  TileKind kindOf(WidgetTester t, Type type) => t
      .widget<Tile>(
        find.descendant(of: find.byType(type), matching: find.byType(Tile)),
      )
      .kind;

  group('AccountsTile', () {
    Widget tile(Wallet w, AppPrefs prefs, VoidCallback onOpen) =>
        AccountsTile(wallet: w, prefs: prefs, onOpen: onOpen);

    testWidgets('a tray titled Hesaplarda with the total and each account', (
      t,
    ) async {
      var opened = 0;
      final w = twoCards();
      await pump(t, tile(w, const AppPrefs(), () => opened++));
      expect(kindOf(t, AccountsTile), TileKind.tray);
      expect(find.text('Hesaplarda'), findsOneWidget);
      expect(
        t.widget<RollingFigure>(find.byType(RollingFigure)).text,
        '₺12.950',
      );
      expect(find.text('Maaş hesabı'), findsOneWidget);
      expect(find.text('₺12.500'), findsOneWidget);
      expect(find.byType(SplitBar), findsOneWidget);
      expect(find.byType(InnerCard), findsOneWidget);
      await t.tap(find.text('Maaş hesabı'));
      expect(opened, 1);
    });

    testWidgets('the split bar takes positive balances only', (t) async {
      final w = testWallet(
        accounts: [
          cashAcc(balance: 45000),
          acc('is', name: 'Maaş hesabı', balance: -20000),
        ],
      );
      await pump(t, tile(w, const AppPrefs(), () {}));
      expect(t.widget<SplitBar>(find.byType(SplitBar)).parts, [45000]);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      const prefs = AppPrefs(hideAmounts: true);
      await pump(t, tile(twoCards(), prefs, () {}), prefs: prefs);
      noDigits(t);
    });
  });

  group('BudgetTile', () {
    testWidgets('budget rings put overs first and say how many', (t) async {
      await pump(
        t,
        BudgetTile(
          budget: fourLines(),
          prefs: const AppPrefs(),
          onOpen: () {},
          large: false,
        ),
      );
      expect(kindOf(t, BudgetTile), TileKind.tray);
      expect(find.text('Bütçe'), findsOneWidget);
      final rings = t.widgetList<MeterRing>(find.byType(MeterRing)).toList();
      expect(rings, hasLength(3));
      expect(rings.map((r) => r.size), everyElement(40));
      // Yemek is over, then Ulaşım at its limit, then Market at 40 %.
      final names = ['Yemek', 'Ulaşım', 'Market'];
      final xs = [for (final n in names) t.getCenter(find.text(n)).dx];
      expect(xs, orderedEquals([...xs]..sort()));
      expect(find.text('Eğlence'), findsNothing);
      expect(rings.first.color, MelfiColors.light.dangerBar);
      expect(find.text('1 bütçe aşıldı'), findsOneWidget);
      expect(
        t.widget<Text>(find.text('1 bütçe aşıldı')).style?.color,
        MelfiColors.light.danger,
      );
    });

    testWidgets('all within says Hepsi yolunda', (t) async {
      await pump(
        t,
        BudgetTile(
          budget: Budget([line('market', 'Market', spent: 100)]),
          prefs: const AppPrefs(),
          onOpen: () {},
          large: false,
        ),
      );
      expect(find.text('Hepsi yolunda'), findsOneWidget);
    });

    testWidgets('large rings say what is left', (t) async {
      await pump(
        t,
        BudgetTile(
          budget: fourLines(),
          prefs: const AppPrefs(),
          onOpen: () {},
          large: true,
        ),
        size: const Size(1280, 900),
      );
      final rings = t.widgetList<MeterRing>(find.byType(MeterRing));
      expect(rings.map((r) => r.size), everyElement(72));
      expect(find.text('₺300 aşıldı'), findsOneWidget);
      expect(find.text('₺0 kaldı'), findsOneWidget);
    });

    testWidgets('a tap opens Bütçe', (t) async {
      var opened = 0;
      await pump(
        t,
        BudgetTile(
          budget: fourLines(),
          prefs: const AppPrefs(),
          onOpen: () => opened++,
          large: false,
        ),
      );
      await t.tap(find.text('Yemek'));
      expect(opened, 1);
    });

    testWidgets('without limits it offers Bütçe koy', (t) async {
      var opened = 0;
      await pump(
        t,
        BudgetTile(
          budget: null,
          prefs: const AppPrefs(),
          onOpen: () => opened++,
          large: false,
        ),
      );
      expect(
        find.text('Harcamalara sınır koy, burada görünsün.'),
        findsOneWidget,
      );
      expect(find.byType(MeterRing), findsNothing);
      await t.tap(find.text('Bütçe koy'));
      expect(opened, 1);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      const prefs = AppPrefs(hideAmounts: true);
      await pump(
        t,
        BudgetTile(
          budget: fourLines(),
          prefs: prefs,
          onOpen: () {},
          large: true,
        ),
        prefs: prefs,
        size: const Size(1280, 900),
      );
      noDigits(t);
    });
  });

  group('CardsTile', () {
    Widget tile(
      Wallet w, {
      bool stack = false,
      AppPrefs prefs = const AppPrefs(),
      void Function(String id)? onOpen,
    }) => CardsTile(
      wallet: w,
      prefs: prefs,
      today: walletToday,
      onOpen: onOpen ?? (_) {},
      stack: stack,
    );

    testWidgets('a white tile titled Kartlar with the debt', (t) async {
      String? opened;
      await pump(t, tile(twoCards(), onOpen: (id) => opened = id));
      expect(kindOf(t, CardsTile), TileKind.plain);
      expect(find.text('Kartlar'), findsOneWidget);
      expect(find.text('Borç ₺7.000'), findsOneWidget);
      expect(find.byType(CardsStrip), findsOneWidget);
      await t.tap(find.byType(MiniCard).first);
      expect(opened, 'max');
    });

    testWidgets('a short title leaves the debt its room', (t) async {
      final w = testWallet(
        cards: [cardRow('max', name: 'Maximum', debt: 1234567, limit: 2400000)],
        statements: [statementRow(0, cardId: 'max')],
      );
      await pump(
        t,
        CardsTile(
          wallet: w,
          prefs: const AppPrefs(),
          today: walletToday,
          onOpen: (_) {},
          onAll: () {},
          stack: false,
        ),
        wallet: w,
        size: const Size(520, 844),
        textScale: 1.6,
      );
      // ₺12.345,67 comes from the statement.
      final debt = t.renderObject<RenderParagraph>(
        find.text('Borç ₺12.345,67'),
      );
      expect(debt.didExceedMaxLines, isFalse);
    });

    testWidgets('a back card comes to the front', (t) async {
      await pump(t, tile(twoCards(), stack: true), size: const Size(1280, 900));
      expect(find.byType(CardsStrip), findsNothing);
      expect(find.byType(MeterBar), findsOneWidget);
      expect(find.text('Limitin %25\'i'), findsOneWidget);
      expect(find.text('Hesap kesim'), findsOneWidget);
      expect(find.text('Ekstre'), findsOneWidget);
      expect(find.text('Son ödeme'), findsOneWidget);

      final front = find.byKey(const ValueKey('stackCard-max'));
      final back = find.byKey(const ValueKey('stackCard-bonus'));
      // The back card peeks 10 px above the front one.
      expect(t.getTopLeft(front).dy - t.getTopLeft(back).dy, 10);

      await t.tapAt(t.getTopLeft(back) + const Offset(40, 4));
      await t.pumpAndSettle();
      expect(t.getTopLeft(back).dy - t.getTopLeft(front).dy, 10);
      expect(find.text('Limitin %2\'si'), findsOneWidget);
    });

    testWidgets('hovering a back card lifts it', (t) async {
      await pump(t, tile(twoCards(), stack: true), size: const Size(1280, 900));
      final back = find.byKey(const ValueKey('stackCard-bonus'));
      final face = find.descendant(of: back, matching: find.byType(CardFace));
      final before = t.getTopLeft(face).dy;
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(t.getTopLeft(back) + const Offset(40, 4));
      await t.pumpAndSettle();
      expect(t.getTopLeft(face).dy, before - 4);
    });

    testWidgets('a warning card gets a label that opens it', (t) async {
      String? opened;
      await pump(
        t,
        tile(paymentWallet(), onOpen: (id) => opened = id),
        wallet: paymentWallet(),
      );
      final label = find.byKey(const Key('cardWarn-max'));
      expect(
        find.descendant(
          of: label,
          matching: find.text('Maximum son ödemesi 5 gün sonra'),
        ),
        findsOneWidget,
      );
      expect(
        (t.widget<Container>(label).decoration! as BoxDecoration).color,
        MelfiColors.light.warnSoft,
      );
      await t.tap(label);
      expect(opened, 'max');
    });

    testWidgets('Ödeme gir pays the warning card', (t) async {
      await pump(t, tile(paymentWallet()), wallet: paymentWallet());
      await tapOn(t, find.text('Ödeme gir'));
      expect(find.text('Nereden ödedin?'), findsOneWidget);
    });

    testWidgets('Ödeme gir asks for the amount when the statement is unknown', (
      t,
    ) async {
      final w = paymentWallet(
        statement: null,
        settings: {'due_warn_days': '3'},
      );
      await pump(t, tile(w), wallet: w);
      await tapOn(t, find.text('Ödeme gir'));
      expect(find.text('Ekstreyi kaydet'), findsOneWidget);
    });

    testWidgets('no cards offers Kart ekle', (t) async {
      final w = testWallet();
      await pump(t, tile(w), wallet: w);
      expect(find.text('Kart ekle'), findsOneWidget);
      expect(find.text('Ödeme gir'), findsNothing);
      await tapOn(t, find.text('Kart ekle'));
      expect(find.text('Yeni kart'), findsWidgets);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      const prefs = AppPrefs(hideAmounts: true);
      await pump(
        t,
        tile(twoCards(), stack: true, prefs: prefs),
        prefs: prefs,
        size: const Size(1280, 900),
      );
      expect(find.text('Borç ₺•••'), findsOneWidget);
      // The limit share is not an amount.
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        expect(RegExp(r'₺\d').hasMatch(w.data ?? ''), isFalse, reason: w.data);
      }
    });
  });

  group('TodayTile', () {
    MoveView view(String id, String note) => MoveView(
      move: mv(id, note: note, account: 'is'),
      title: note,
      meta: 'Market',
      tone: MoveTone.expense,
    );

    testWidgets("today's rows with Tümü", (t) async {
      var all = 0;
      await pump(
        t,
        TodayTile(
          month: YearMonth(2026, 11),
          moves: [view('a', 'Migros'), view('b', 'Kahve')],
          current: true,
          onAll: () => all++,
        ),
      );
      expect(kindOf(t, TodayTile), TileKind.tray);
      expect(find.text('Bugün'), findsOneWidget);
      expect(find.text('Migros'), findsOneWidget);
      expect(find.text('Kahve'), findsOneWidget);
      await t.tap(find.text('Tümü'));
      expect(all, 1);
    });

    testWidgets('past month titles Son hareketler', (t) async {
      await pump(
        t,
        TodayTile(
          month: YearMonth(2026, 11),
          moves: [for (var i = 0; i < 7; i++) view('m$i', 'Kayıt $i')],
          current: false,
          onAll: () {},
        ),
      );
      expect(find.text('Son hareketler'), findsOneWidget);
      expect(find.textContaining('Kayıt '), findsNWidgets(5));
    });

    testWidgets('empty states', (t) async {
      await pump(
        t,
        TodayTile(
          month: YearMonth(2026, 11),
          moves: const [],
          current: true,
          onAll: () {},
        ),
      );
      expect(find.text('Bugün kayıt yok.'), findsOneWidget);
      await pump(
        t,
        TodayTile(
          month: YearMonth(2026, 11),
          moves: const [],
          current: false,
          onAll: () {},
        ),
      );
      expect(find.text('Bu ayda kayıt yok.'), findsOneWidget);
    });
  });

  group('NextTile', () {
    testWidgets('the next rules with date and amount', (t) async {
      await pump(
        t,
        NextTile(
          rules: [
            ruleView('a', 'Kira', DateTime(2026, 12, 1), 2500000),
            ruleView('b', 'İnternet', DateTime(2026, 12, 3), 40000),
            ruleView('c', 'Spor', DateTime(2026, 12, 9), 90000),
          ],
          prefs: const AppPrefs(),
          count: 2,
        ),
      );
      expect(kindOf(t, NextTile), TileKind.plain);
      expect(find.text('Sıradaki'), findsOneWidget);
      expect(find.text('Kira'), findsOneWidget);
      expect(find.text('İnternet'), findsOneWidget);
      expect(find.text('Spor'), findsNothing);
      expect(find.text('−₺25.000'), findsOneWidget);
    });

    testWidgets('nothing without rules', (t) async {
      await pump(t, const NextTile(rules: [], prefs: AppPrefs(), count: 3));
      expect(find.byType(Tile), findsNothing);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      const prefs = AppPrefs(hideAmounts: true);
      await pump(
        t,
        NextTile(
          rules: [ruleView('a', 'Kira', DateTime(2026, 12, 1), 2500000)],
          prefs: prefs,
          count: 3,
        ),
        prefs: prefs,
      );
      noDigits(t);
    });
  });

  group('RecapTile', () {
    testWidgets('a white tile that opens the summary', (t) async {
      var opened = 0;
      await pump(t, RecapTile(title: 'Kasım özeti', onTap: () => opened++));
      expect(kindOf(t, RecapTile), TileKind.plain);
      await t.tap(find.text('Kasım özeti'));
      expect(opened, 1);
    });
  });

  group('PendingTile', () {
    Finder confirm(String id) => find.byKey(Key('confirm-$id'));

    testWidgets('an accent tile with each row and Onayla', (t) async {
      await pump(t, PendingTile(views: [pendingView('p1')]));
      expect(kindOf(t, PendingTile), TileKind.accent);
      expect(find.text('Onay bekleyenler'), findsOneWidget);
      expect(find.text('Kira'), findsOneWidget);
      expect(find.text('28 Kas · Maaş hesabı'), findsOneWidget);
      expect(find.text('₺25.000'), findsOneWidget);
      expect(t.getSize(confirm('p1')).height, greaterThanOrEqualTo(44));
    });

    testWidgets('a tap on the row opens it', (t) async {
      await pump(t, PendingTile(views: [pendingView('p1')]));
      await tapOn(t, find.text('Kira'));
      expect(find.text('Onay bekliyor'), findsOneWidget);
    });

    testWidgets('a pending row confirms once', (t) async {
      final fake = FakeRecurring();
      final gate = Completer<void>();
      fake.delay = () => gate.future;
      final container = await pump(
        t,
        PendingTile(
          views: [
            pendingView('p1'),
            pendingView('p2', note: 'Su'),
          ],
        ),
        recurring: fake,
      );
      await t.tap(confirm('p1'));
      await t.pump();
      await t.tap(confirm('p1'));
      await t.pump();
      expect(fake.calls, ['approve p1 2500000']);
      gate.complete();
      await t.pumpAndSettle();
      expect(find.text('Kira'), findsNothing);
      expect(find.text('Su'), findsOneWidget);
      expect(container.read(toastProvider)?.message, 'Kira yazıldı');
    });

    testWidgets('undo brings it back', (t) async {
      final fake = FakeRecurring();
      final container = await pump(
        t,
        PendingTile(
          views: [
            pendingView('p1'),
            pendingView('p2', note: 'Su'),
          ],
        ),
        recurring: fake,
      );
      await t.tap(confirm('p1'));
      await t.pumpAndSettle();
      expect(find.text('Kira'), findsNothing);
      container.read(toastProvider.notifier).undo();
      await t.pumpAndSettle();
      expect(fake.calls.last, 'reopen p1 2500000');
      expect(find.text('Kira'), findsOneWidget);
    });

    testWidgets('a failed confirm says so', (t) async {
      final fake = FakeRecurring()..delay = () async => throw StateError('x');
      final container = await pump(
        t,
        PendingTile(views: [pendingView('p1')]),
        recurring: fake,
      );
      await t.tap(confirm('p1'));
      await t.pumpAndSettle();
      expect(find.text('Kira'), findsOneWidget);
      expect(container.read(toastProvider)?.message, 'Kaydedilemedi.');
      // The button is back and works again.
      fake.delay = null;
      await t.tap(confirm('p1'));
      await t.pumpAndSettle();
      expect(fake.calls, ['approve p1 2500000', 'approve p1 2500000']);
    });

    testWidgets('the last row leaving folds the tile closed', (t) async {
      var views = [pendingView('p1')];
      late StateSetter set;
      await pump(
        t,
        StatefulBuilder(
          builder: (context, setter) {
            set = setter;
            return Column(
              children: [
                const SizedBox(key: Key('above'), height: 1),
                PendingTile(views: views, gap: 10),
                const SizedBox(key: Key('below'), height: 20),
              ],
            );
          },
        ),
      );
      double space() =>
          t.getTopLeft(find.byKey(const Key('below'))).dy -
          t.getBottomLeft(find.byKey(const Key('above'))).dy;
      final open = space();
      expect(open, greaterThan(60));
      // Confirmed elsewhere: the list no longer has it.
      set(() => views = []);
      await t.pump();
      await t.pump(Motion.fold ~/ 3);
      expect(find.text('Onay bekleyenler'), findsOneWidget);
      expect(space(), lessThan(open));
      expect(space(), greaterThan(10));
      await t.pumpAndSettle();
      expect(find.text('Onay bekleyenler'), findsNothing);
      expect(space(), 0);
    });

    testWidgets('nothing when nothing waits', (t) async {
      await pump(t, const PendingTile(views: []));
      expect(find.byType(Tile), findsNothing);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      const prefs = AppPrefs(hideAmounts: true);
      await pump(t, PendingTile(views: [pendingView('p1')]), prefs: prefs);
      noDigits(t);
    });
  });

  group('WhereTile', () {
    final categories = {
      'market': catRow('market', name: 'Market'),
      'yemek': catRow('yemek', name: 'Yemek'),
      'ulasim': catRow('ulasim', name: 'Ulaşım'),
    };

    testWidgets('categories by spent, high to low', (t) async {
      var recap = 0;
      await pump(
        t,
        WhereTile(
          spent: const {'market': 40000, 'yemek': 130000, 'ulasim': 9000},
          categories: categories,
          prefs: const AppPrefs(),
          onRecap: () => recap++,
        ),
        size: const Size(1280, 900),
      );
      expect(kindOf(t, WhereTile), TileKind.tray);
      expect(find.text('Nereye gitti'), findsOneWidget);
      final bars = t.widgetList<MeterBar>(find.byType(MeterBar)).toList();
      expect(bars.map((b) => b.share), [1, 40000 / 130000, 9000 / 130000]);
      expect(find.text('₺1.300'), findsOneWidget);
      await t.tap(find.text('Ay özeti'));
      expect(recap, 1);
    });

    testWidgets('empty: Bu ay gider yok.', (t) async {
      await pump(
        t,
        WhereTile(
          spent: const {},
          categories: categories,
          prefs: const AppPrefs(),
          onRecap: () {},
        ),
        size: const Size(1280, 900),
      );
      expect(find.text('Bu ay gider yok.'), findsOneWidget);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      const prefs = AppPrefs(hideAmounts: true);
      await pump(
        t,
        WhereTile(
          spent: const {'market': 40000},
          categories: categories,
          prefs: prefs,
          onRecap: () {},
        ),
        prefs: prefs,
        size: const Size(1280, 900),
      );
      noDigits(t);
    });
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    final w = paymentWallet();
    await pump(
      t,
      Column(
        children: [
          AccountsTile(wallet: w, prefs: const AppPrefs(), onOpen: () {}),
          BudgetTile(
            budget: fourLines(),
            prefs: const AppPrefs(),
            onOpen: () {},
            large: false,
          ),
          CardsTile(
            wallet: w,
            prefs: const AppPrefs(),
            today: walletToday,
            onOpen: (_) {},
            stack: false,
          ),
          TodayTile(
            month: YearMonth(2026, 11),
            moves: const [],
            current: true,
            onAll: () {},
          ),
          NextTile(
            rules: [ruleView('a', 'Kira', DateTime(2026, 12, 1), 2500000)],
            prefs: const AppPrefs(),
            count: 1,
          ),
          RecapTile(title: 'Kasım özeti', onTap: () {}),
          PendingTile(views: [pendingView('p1')]),
          TilePair(
            start: AccountsTile(
              wallet: w,
              prefs: const AppPrefs(),
              onOpen: () {},
              half: true,
            ),
            end: BudgetTile(
              budget: fourLines(),
              prefs: const AppPrefs(),
              onOpen: () {},
              large: false,
              half: true,
            ),
          ),
        ],
      ),
      wallet: w,
      size: const Size(320, 640),
      textScale: 1.6,
    );
    expect(t.takeException(), isNull);
  });
}
