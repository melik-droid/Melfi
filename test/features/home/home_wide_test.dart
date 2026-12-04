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

  testWidgets('the web grid puts the month tile left, accounts and cards '
      'right', (t) async {
    await pumpWebApp(
      t,
      size: const Size(1280, 2000),
      moves: tenMoves(),
      wallet: paymentWallet(),
    );
    final month = rect(t, MonthTile);
    final accounts = rect(t, AccountsTile);
    final cards = rect(t, CardsTile);
    expect(accounts.top, month.top);
    expect(accounts.left, moreOrLessEquals(month.right + 12));
    expect(month.width / accounts.width, moreOrLessEquals(2, epsilon: 0.05));
    expect(cards.left, accounts.left);
    expect(cards.top, moreOrLessEquals(accounts.bottom + 12));
    // Under the month: the budget and today, side by side.
    final budget = rect(t, BudgetTile);
    final today = rect(t, TodayTile);
    expect(budget.top, moreOrLessEquals(month.bottom + 12));
    expect(budget.left, month.left);
    expect(today.top, budget.top);
    expect(today.right, moreOrLessEquals(month.right));
    expect(budget.width, moreOrLessEquals(today.width));
    // The cards stack, the budget rings are large and there are no add
    // buttons: the top bar has them.
    expect(find.byType(CardsStrip), findsNothing);
    expect(find.byType(AddButtons), findsNothing);
    expect(find.byKey(const Key('cardWarn-max')), findsOneWidget);
  });

  testWidgets('Nereye gitti sits under them', (t) async {
    await pumpWebApp(
      t,
      size: const Size(1280, 2400),
      moves: tenMoves(),
      wallet: paymentWallet(),
      recurring: waitingAndNext(),
    );
    final month = rect(t, MonthTile);
    final where = rect(t, WhereTile);
    // The tile itself; the space under it belongs to the pending slot.
    final pending = t.getRect(
      find.descendant(
        of: find.byType(PendingTile),
        matching: find.byType(Tile),
      ),
    );
    final next = rect(t, NextTile);
    final bottom = [
      rect(t, CardsTile).bottom,
      rect(t, TodayTile).bottom,
    ].reduce((a, b) => a > b ? a : b);
    expect(where.top, moreOrLessEquals(bottom + 12));
    expect(where.right, moreOrLessEquals(rect(t, AccountsTile).right));
    expect(pending.left, month.left);
    expect(pending.top, where.top);
    expect(next.top, moreOrLessEquals(pending.bottom + 12));
    expect(where.width / pending.width, moreOrLessEquals(2, epsilon: 0.05));
    // Pending and next come in together.
    int order(Type type) => t
        .widget<Enter>(
          find.descendant(of: find.byType(type), matching: find.byType(Enter)),
        )
        .order;
    expect(order(PendingTile), order(NextTile));
    expect(find.byType(RecapTile), findsNothing);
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

  testWidgets('a past month fills row two with Nereye gitti', (t) async {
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
    final banner = rect(t, PastMonthBanner);
    final month = rect(t, MonthTile);
    final where = rect(t, WhereTile);
    expect(month.top, greaterThan(banner.bottom));
    expect(where.left, month.left);
    expect(where.right, moreOrLessEquals(rect(t, CardsTile).right));
    expect(find.text('Son hareketler'), findsOneWidget);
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

  for (final width in [720.0, 900.0, 1100.0]) {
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
