import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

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
    of: find.byKey(Key('budgetBar-$id')),
    matching: find.byType(MCard),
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

  testWidgets('budget lines sit side by side at 1280', (t) async {
    await open(t);
    final a = t.getRect(card('market'));
    final b = t.getRect(card('yemek'));
    final c = t.getRect(card('ulasim'));
    expect(b.top, a.top);
    expect(b.left, moreOrLessEquals(a.right + 12));
    expect(c.top, greaterThan(a.bottom));
    expect(a.width, greaterThanOrEqualTo(340));
    // The total spans both columns, and adding stays offered.
    final total = t.getRect(find.byKey(const Key('budgetTotalBar')));
    expect(total.width, greaterThan(a.width * 1.5));
    expect(find.text('Sınır ekle'), findsOneWidget);
  });

  testWidgets('one column when 340 does not fit twice', (t) async {
    await open(t, size: const Size(800, 900));
    expect(
      t.getRect(card('yemek')).top,
      greaterThan(t.getRect(card('market')).bottom),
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
      moreOrLessEquals(t.getTopRight(card('yemek')).dx - 14, epsilon: 2),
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
