import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/budget/budget_screen.dart';

import '../../support/ledger.dart';
import '../../support/web.dart';

void main() {
  FakeCategories categories({String market = 'Market'}) => FakeCategories(
    categories: [
      catRow('market', name: market, limit: 800000, order: 0),
      catRow('yemek', name: 'Yemek', limit: 400000, order: 1),
      catRow('ulasim', name: 'Ulaşım', limit: 100000, order: 2),
      catRow('diger', name: 'Diğer', fallback: true, order: 3),
    ],
  );

  FakeMoves moves() => FakeMoves(
    moves: [
      mv('a', amount: 100000, date: DateTime(2026, 11, 3), category: 'market'),
      mv('b', amount: 45000, date: DateTime(2026, 11, 4), category: 'yemek'),
    ],
  );

  Finder card(String id) => find.ancestor(
    of: find.byKey(Key('budgetRing-$id')),
    matching: find.byType(BudgetCategoryTile),
  );

  Future<void> open(
    WidgetTester t, {
    Size size = const Size(1280, 900),
    double textScale = 1,
    String market = 'Market',
  }) => pumpWebApp(
    t,
    location: '/butce',
    size: size,
    textScale: textScale,
    categories: categories(market: market),
    moves: moves(),
  );

  testWidgets('three category columns beside Bütçesiz', (t) async {
    await open(t);
    final a = t.getRect(card('market'));
    final b = t.getRect(card('yemek'));
    final c = t.getRect(card('ulasim'));
    final total = t.getRect(find.byKey(const Key('budgetTotal')));
    final side = t.getRect(find.byKey(const Key('unbudgetedTray')));
    expect(b.top, a.top);
    expect(c.top, a.top);
    expect(b.left, moreOrLessEquals(a.right + 12));
    expect(a.top, moreOrLessEquals(total.bottom + 12));
    expect(side.left, greaterThan(c.right));
    expect(side.top, total.top);
  });

  testWidgets('no limits: Bütçesiz keeps a readable width', (t) async {
    await pumpWebApp(
      t,
      location: '/butce',
      size: const Size(1280, 900),
      categories: FakeCategories(
        categories: [
          catRow('market', name: 'Market', order: 0),
          catRow('diger', name: 'Diğer', fallback: true, order: 1),
        ],
      ),
      moves: moves(),
    );
    final side = t.getRect(find.byKey(const Key('unbudgetedTray')));
    expect(side.width, lessThanOrEqualTo(560));
    // The name and its link stay close.
    final name = t.getRect(find.text('Market'));
    final link = t.getRect(
      find.descendant(
        of: find.byKey(const Key('setLimit-market')),
        matching: find.text('Bütçe koy'),
      ),
    );
    expect(link.left - name.right, lessThan(500));
  });

  testWidgets('a narrow web page stacks like the phone', (t) async {
    await open(t, size: const Size(800, 1400));
    final a = t.getRect(card('market'));
    final b = t.getRect(card('yemek'));
    final c = t.getRect(card('ulasim'));
    expect(b.top, a.top);
    expect(c.top, greaterThan(a.bottom));
    expect(
      t.getRect(find.byKey(const Key('unbudgetedTray'))).top,
      greaterThan(c.bottom),
    );
  });

  testWidgets('tapping a line opens the limit dialog', (t) async {
    await open(t);
    await t.tap(find.text('Yemek'));
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(const Key('sheet'))).width, 460);
    expect(find.text('Sınırı kaldır'), findsOneWidget);
  });

  testWidgets('short amounts end at the right edge of their card', (t) async {
    await open(t);
    final amount = find.descendant(
      of: card('yemek'),
      matching: find.textContaining('/ ₺'),
    );
    expect(
      t.getTopRight(amount).dx,
      lessThanOrEqualTo(t.getTopRight(card('yemek')).dx - 14 + 0.5),
    );
  });

  for (final width in [720.0, 900.0]) {
    testWidgets('no overflow at $width with scale 1.6 and long names', (
      t,
    ) async {
      await open(
        t,
        size: Size(width, 1600),
        textScale: 1.6,
        market: 'Çok uzun bir kategori adı burada durmadan devam ediyor',
      );
      expect(t.takeException(), isNull);
    });
  }
}
