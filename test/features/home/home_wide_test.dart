import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/home/home_parts.dart';
import 'package:melfi/features/home/month_tile.dart';
import 'package:melfi/features/ledger/move_row.dart';
import 'package:melfi/features/payments/due_widgets.dart';

import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/web.dart';

const _long = 'Çok uzun bir açıklama metni burada durmadan devam ediyor';

FakeMoves tenMoves({String? note}) => FakeMoves(
  moves: [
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

  testWidgets('two columns at 1280', (t) async {
    await pumpWebApp(t, moves: tenMoves(), wallet: paymentWallet());
    final hero = rect(t, MonthTile);
    final balance = rect(t, BalanceRow);
    expect(balance.left, moreOrLessEquals(hero.right + 16));
    expect(balance.top, hero.top);
    expect(hero.width / balance.width, moreOrLessEquals(1.5, epsilon: 0.01));
    // Warnings and the latest movements stay under the hero.
    expect(rect(t, DueStrip).left, hero.left);
    expect(t.getRect(find.byType(MoveRow).first).left, lessThan(balance.left));
  });

  testWidgets('one column at 800', (t) async {
    await pumpWebApp(
      t,
      size: const Size(800, 2000),
      moves: tenMoves(),
      wallet: paymentWallet(),
    );
    final hero = rect(t, MonthTile);
    final balance = rect(t, BalanceRow);
    expect(balance.top, greaterThan(hero.bottom));
    expect(balance.width, hero.width);
    expect(find.byType(MoveRow), findsNWidgets(7));
    expect(
      t.getRect(find.byType(MoveRow).first).top,
      greaterThan(balance.bottom),
    );
  });

  testWidgets('the footnote shows on the web', (t) async {
    await pumpWebApp(t, moves: tenMoves());
    expect(
      find.text('Geçen ayın aynı günüyle kıyaslanır, ayın tamamıyla değil.'),
      findsOneWidget,
    );
  });

  testWidgets('seven recent rows', (t) async {
    await pumpWebApp(t, size: const Size(1280, 1400), moves: tenMoves());
    expect(find.byType(MoveRow), findsNWidgets(7));
  });

  testWidgets('past month shows the banner and no warnings', (t) async {
    await pumpWebApp(t, moves: tenMoves(), wallet: paymentWallet());
    expect(find.byType(DueStrip), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Önceki ay'));
    await t.pumpAndSettle();
    expect(find.byType(DueStrip), findsNothing);
    final banner = rect(t, PastMonthBanner);
    final hero = rect(t, MonthTile);
    expect(banner.left, hero.left);
    expect(banner.width, hero.width);
    expect(rect(t, BalanceRow).top, banner.top);
  });

  testWidgets('short amounts end at the right edge of their card', (t) async {
    await pumpWebApp(t, moves: tenMoves());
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
