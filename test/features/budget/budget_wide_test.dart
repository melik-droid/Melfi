import 'package:melfi/design/design.dart';
import 'package:melfi/app/prefs.dart';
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

  Finder inPane(String pane, Finder f) =>
      find.descendant(of: find.byKey(Key(pane)), matching: f);

  int orderOf(WidgetTester t, Finder f) => t
      .widget<Enter>(find.descendant(of: f, matching: find.byType(Enter)).first)
      .order;

  Future<void> openEmpty(WidgetTester t, {AppPrefs prefs = const AppPrefs()}) =>
      pumpWebApp(
        t,
        location: '/butce',
        size: const Size(1280, 900),
        prefs: prefs,
        categories: FakeCategories(
          categories: [
            catRow('market', name: 'Market', order: 0),
            catRow('diger', name: 'Diğer', fallback: true, order: 1),
          ],
        ),
        moves: moves(),
      );

  testWidgets('panes: total and categories left, Bütçesiz right', (t) async {
    // The main area is widest at 1200 of content: three columns.
    await open(t, size: const Size(1600, 900));
    final a = t.getRect(card('market'));
    final b = t.getRect(card('yemek'));
    final c = t.getRect(card('ulasim'));
    final total = t.getRect(find.byKey(const Key('budgetTotal')));
    expect(
      inPane('mainPane', find.byKey(const Key('budgetTotal'))),
      findsOneWidget,
    );
    expect(inPane('mainPane', card('ulasim')), findsOneWidget);
    expect(
      inPane('sidePane', find.byKey(const Key('unbudgetedTray'))),
      findsOneWidget,
    );
    expect(b.top, a.top);
    expect(c.top, a.top);
    expect(b.left, moreOrLessEquals(a.right + 12));
    expect(a.top, moreOrLessEquals(total.bottom + 12));
    expect(t.getRect(find.byKey(const Key('unbudgetedTray'))).top, total.top);
  });

  testWidgets('two columns at 1200', (t) async {
    await open(t, size: const Size(1200, 900));
    final a = t.getRect(card('market'));
    final b = t.getRect(card('yemek'));
    final c = t.getRect(card('ulasim'));
    expect(b.top, a.top);
    expect(c.top, moreOrLessEquals(a.bottom + 12));
    expect(c.left, a.left);
  });

  testWidgets('panes: intro order', (t) async {
    await open(t, size: const Size(1600, 900));
    expect(
      [
        orderOf(t, find.byKey(const Key('budgetTotal'))),
        orderOf(t, find.byKey(const Key('unbudgetedTray'))),
        orderOf(t, card('market')),
        orderOf(t, card('yemek')),
        orderOf(t, card('ulasim')),
      ],
      [0, 1, 2, 3, 4],
    );
  });

  testWidgets('no limits: the intro left, Bütçesiz right at the side width', (
    t,
  ) async {
    await openEmpty(t);
    final intro = find.byKey(const Key('budgetIntro'));
    expect(inPane('mainPane', intro), findsOneWidget);
    expect(
      find.descendant(
        of: intro,
        matching: find.text(
          'Sınır koyduğun kategoriler burada görünür. Yandaki listeden bir '
          'kategoriye bütçe koy.',
        ),
      ),
      findsOneWidget,
    );
    final side = find.byKey(const Key('unbudgetedTray'));
    expect(inPane('sidePane', side), findsOneWidget);
    expect(t.getRect(side).top, t.getRect(intro).top);
    expect(orderOf(t, intro), 0);
    expect(orderOf(t, side), 1);
  });

  testWidgets('hidden amounts show no digit on panes', (t) async {
    await pumpWebApp(
      t,
      location: '/butce',
      size: const Size(1600, 900),
      prefs: const AppPrefs(hideAmounts: true),
      categories: categories(),
      moves: moves(),
    );
    for (final w in t.widgetList<Text>(
      find.descendant(
        of: find.byKey(const Key('mainPane')),
        matching: find.byType(Text),
      ),
    )) {
      final text = w.data ?? w.textSpan?.toPlainText() ?? '';
      if (!text.contains('₺')) continue;
      expect(RegExp(r'\d').hasMatch(text), isFalse, reason: text);
    }
    for (final w in t.widgetList<RollingFigure>(find.byType(RollingFigure))) {
      expect(RegExp(r'\d').hasMatch(w.text), isFalse, reason: w.text);
    }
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

  for (final width in [720.0, 900.0, 1110.0, 1130.0, 1280.0]) {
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
