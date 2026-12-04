import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/home/home_parts.dart';
import 'package:melfi/features/home/home_tiles.dart';
import 'package:melfi/features/recurring/pending_tile.dart';
import 'package:melfi/features/home/month_tile.dart';
import 'package:melfi/features/ledger/move_row.dart';

import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/recurring.dart';
import '../../support/web.dart';

const _long = 'Çok uzun bir açıklama metni burada durmadan devam ediyor';

FakeMoves tenMoves({String? note, List<Movement> more = const []}) => FakeMoves(
  moves: [
    ...more,
    for (var i = 1; i <= 10; i++)
      mv(
        'm$i',
        amount: i * 100,
        date: DateTime(2026, 11, i),
        note: note ?? 'Kayıt $i',
        category: 'market',
        card: 'max',
      ),
    mv('o', amount: 500, date: DateTime(2026, 10, 5), category: 'market'),
  ],
);

void main() {
  Rect rect(WidgetTester t, Type type) => t.getRect(find.byType(type));

  FakeRecurring waitingAndNext() => FakeRecurring(
    rules: [rec('netflix', name: 'Netflix', amount: 22999, day: 1)],
    pending: [
      mv('p1', amount: 64000, note: 'Elektrik', status: 'pending', card: 'max'),
    ],
  );

  Finder inPane(String pane, Type type) =>
      find.descendant(of: find.byKey(Key(pane)), matching: find.byType(type));

  int orderOf(WidgetTester t, Type type) => t
      .widget<Enter>(
        find.descendant(of: find.byType(type), matching: find.byType(Enter)),
      )
      .order;

  testWidgets('panes: the month, the pair and Nereye gitti left; the wallet '
      'and next right', (t) async {
    await pumpWebApp(
      t,
      size: const Size(1280, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
      recurring: waitingAndNext(),
    );
    for (final type in [MonthTile, BudgetTile, TodayTile, WhereTile]) {
      expect(inPane('mainPane', type), findsOneWidget, reason: '$type');
    }
    for (final type in [AccountsTile, CardsTile, PendingTile, NextTile]) {
      expect(inPane('sidePane', type), findsOneWidget, reason: '$type');
    }
    final budget = rect(t, BudgetTile);
    final today = rect(t, TodayTile);
    expect(today.top, budget.top);
    expect(today.height, budget.height);
    // No hole: each tile starts a gap under the one above it.
    final month = rect(t, MonthTile);
    expect(budget.top, moreOrLessEquals(month.bottom + 12));
    expect(rect(t, WhereTile).top, moreOrLessEquals(budget.bottom + 12));
    final pending = t.getRect(
      find.descendant(
        of: find.byType(PendingTile),
        matching: find.byType(Tile),
      ),
    );
    expect(
      rect(t, CardsTile).top,
      moreOrLessEquals(rect(t, AccountsTile).bottom + 12),
    );
    expect(pending.top, moreOrLessEquals(rect(t, CardsTile).bottom + 12));
    expect(rect(t, NextTile).top, moreOrLessEquals(pending.bottom + 12));
    // Both panes start at the same top.
    expect(rect(t, AccountsTile).top, month.top);
    expect(find.byType(CardsStrip), findsNothing);
    expect(find.byType(AddButtons), findsNothing);
    expect(find.byType(RecapTile), findsNothing);
  });

  testWidgets('panes: intro order alternates', (t) async {
    await pumpWebApp(
      t,
      size: const Size(1280, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
      recurring: waitingAndNext(),
    );
    expect(
      [
        for (final type in [
          MonthTile,
          AccountsTile,
          BudgetTile,
          TodayTile,
          CardsTile,
          WhereTile,
          PendingTile,
          NextTile,
        ])
          orderOf(t, type),
      ],
      [0, 1, 2, 3, 4, 5, 6, 7],
    );
  });

  testWidgets('a past month: the banner spans both panes', (t) async {
    await pumpWebApp(
      t,
      size: const Size(1280, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
    );
    await t.tap(find.bySemanticsLabel('Önceki ay'));
    await t.pumpAndSettle();
    final banner = rect(t, PastMonthBanner);
    expect(banner.right, moreOrLessEquals(rect(t, AccountsTile).right));
    // The side column lines up with the month tile, under the banner.
    expect(rect(t, AccountsTile).top, rect(t, MonthTile).top);
    expect(rect(t, MonthTile).top, greaterThan(banner.bottom));
  });

  testWidgets('a past month: Son hareketler spans the main area', (t) async {
    await pumpWebApp(
      t,
      size: const Size(1280, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
      recurring: waitingAndNext(),
    );
    await t.tap(find.bySemanticsLabel('Önceki ay'));
    await t.pumpAndSettle();
    expect(find.byType(BudgetTile), findsNothing);
    expect(find.byType(PendingTile), findsNothing);
    expect(find.byType(NextTile), findsNothing);
    expect(find.byKey(const Key('cardWarn-max')), findsNothing);
    expect(find.text('Son hareketler'), findsOneWidget);
    final month = rect(t, MonthTile);
    final today = rect(t, TodayTile);
    expect(today.width, month.width);
    expect(today.top, moreOrLessEquals(month.bottom + 12));
    expect(rect(t, PastMonthBanner).bottom, lessThan(month.top));
    expect(
      [
        for (final type in [
          MonthTile,
          AccountsTile,
          TodayTile,
          CardsTile,
          WhereTile,
        ])
          orderOf(t, type),
      ],
      [0, 1, 2, 3, 4],
    );
  });

  testWidgets("Sıradaki amounts end at the row's right edge", (t) async {
    await pumpWebApp(
      t,
      size: const Size(1280, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
      recurring: waitingAndNext(),
    );
    final amount = find.descendant(
      of: find.byType(NextTile),
      matching: find.textContaining('₺'),
    );
    final row = find.ancestor(of: amount, matching: find.byType(Pressable));
    expect(
      t.getTopRight(amount).dx,
      moreOrLessEquals(t.getTopRight(row.first).dx, epsilon: 1),
    );
  });

  testWidgets('Nereye gitti with one category spans the card', (t) async {
    await pumpWebApp(t, size: const Size(1280, 2400), moves: tenMoves());
    final card = find.descendant(
      of: find.byType(WhereTile),
      matching: find.byType(InnerCard),
    );
    expect(
      t
          .getSize(find.descendant(of: card, matching: find.byType(MeterBar)))
          .width,
      greaterThan(t.getSize(card).width * 0.8),
    );
  });

  testWidgets('a narrow web page falls back to the phone order', (t) async {
    await pumpWebApp(
      t,
      size: const Size(800, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
    );
    final month = rect(t, MonthTile);
    final accounts = rect(t, AccountsTile);
    final budget = rect(t, BudgetTile);
    final cards = rect(t, CardsTile);
    expect(accounts.top, greaterThan(month.bottom));
    expect(accounts.left, month.left);
    expect(budget.top, accounts.top);
    expect(budget.right, moreOrLessEquals(month.right));
    expect(cards.top, greaterThan(accounts.bottom));
    expect(cards.width, moreOrLessEquals(month.width));
    expect(rect(t, TodayTile).top, greaterThan(cards.bottom));
    expect(rect(t, WhereTile).top, greaterThan(rect(t, TodayTile).bottom));
    expect(find.byType(AddButtons), findsNothing);
    expect(find.byType(CardsStrip), findsNothing);
  });

  testWidgets('a narrow web page enters in reading order', (t) async {
    await pumpWebApp(
      t,
      size: const Size(800, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
      recurring: waitingAndNext(),
    );
    int order(Type type) => t
        .widget<Enter>(
          find.descendant(of: find.byType(type), matching: find.byType(Enter)),
        )
        .order;
    final reading = [
      MonthTile,
      PendingTile,
      AccountsTile,
      BudgetTile,
      CardsTile,
      TodayTile,
      NextTile,
      WhereTile,
    ];
    final orders = [for (final type in reading) order(type)];
    expect(orders, [...orders]..sort(), reason: '$orders');
    expect(orders.toSet().length, orders.length, reason: '$orders');
  });

  testWidgets('the footnote explains the comparison', (t) async {
    await pumpWebApp(t, moves: tenMoves());
    expect(
      find.text('Geçen ayın aynı günüyle kıyaslanır, ayın tamamıyla değil.'),
      findsOneWidget,
    );
  });

  testWidgets('no footnote when the whole month is compared', (t) async {
    await pumpWebApp(
      t,
      moves: tenMoves(
        more: [
          mv('s', amount: 700, date: DateTime(2026, 9, 5), category: 'market'),
        ],
      ),
    );
    await t.tap(find.bySemanticsLabel('Önceki ay'));
    await t.pumpAndSettle();
    expect(find.textContaining("Eylül'e göre"), findsOneWidget);
    expect(find.textContaining('aynı günüyle'), findsNothing);
  });

  testWidgets('short amounts end at the right edge of their row', (t) async {
    await pumpWebApp(
      t,
      moves: FakeMoves(
        moves: [
          mv(
            'a',
            amount: 100,
            date: DateTime(2026, 11, 30),
            category: 'market',
          ),
        ],
      ),
    );
    final row = find.byType(MoveRow).first;
    final amount = find.descendant(of: row, matching: find.textContaining('₺'));
    expect(
      t.getTopRight(amount).dx,
      moreOrLessEquals(t.getTopRight(row).dx - 14, epsilon: 2),
    );
  });

  for (final width in [720.0, 900.0, 1100.0, 1110.0, 1130.0]) {
    testWidgets('no overflow at $width with scale 1.6 and long names', (
      t,
    ) async {
      await pumpWebApp(
        t,
        size: Size(width, 2400),
        textScale: 1.6,
        moves: tenMoves(note: _long),
        wallet: paymentWallet(debt: 123456789, statement: 123456789),
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('the month figure rolls when a record is added', (t) async {
    final moves = tenMoves();
    await pumpWebApp(t, moves: moves);
    final hero = find.byType(RollingFigure).first;
    final before = t.widget<RollingFigure>(hero).text;
    moves.setMoves([
      mv('n', amount: 7700, date: DateTime(2026, 11, 25), category: 'market'),
    ]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(t.widget<RollingFigure>(hero).text, isNot(before));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpAndSettle();
    expect(find.text(t.widget<RollingFigure>(hero).text), findsWidgets);
  });
}
