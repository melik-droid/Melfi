import 'package:melfi/features/recurring/upcoming.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/move_row.dart';
import 'package:melfi/features/ledger/move_table.dart';

import '../../support/ledger.dart';
import '../../support/recurring.dart';
import '../../support/wallet.dart';
import '../../support/web.dart';

const _long = 'Çok uzun bir açıklama metni burada durmadan devam ediyor';

void main() {
  final waiting = mv(
    'p',
    amount: 64000,
    date: DateTime(2026, 11, 29),
    note: 'Elektrik',
    category: 'market',
    card: 'max',
    status: 'pending',
  );

  FakeMoves moves({String note = 'Migros'}) => FakeMoves(
    moves: [
      mv(
        'a',
        amount: 45000,
        date: DateTime(2026, 11, 20),
        note: note,
        category: 'market',
        card: 'max',
      ),
      mv(
        'b',
        amount: 5,
        date: DateTime(2026, 11, 18),
        note: 'Kahve',
        category: 'yemek',
        account: cashAccountId,
      ),
      mv(
        't',
        kind: 'transfer',
        amount: 100000,
        date: DateTime(2026, 11, 17),
        account: cashAccountId,
        toAccount: 'is',
      ),
    ],
  );

  Future<void> open(
    WidgetTester t, {
    Size size = const Size(1280, 900),
    double textScale = 1,
    String note = 'Migros',
  }) => pumpWebApp(
    t,
    location: '/hareketler',
    size: size,
    textScale: textScale,
    moves: moves(note: note),
    recurring: FakeRecurring(pending: [waiting]),
    wallet: testWallet(
      accounts: [
        cashAcc(),
        acc('is', name: 'Maaş hesabı'),
      ],
      cards: [cardRow('max', name: 'Maximum')],
    ),
  );

  group('Bu ay', () {
    Future<void> openTotals(
      WidgetTester t, {
      AppPrefs prefs = const AppPrefs(),
    }) => pumpWebApp(
      t,
      location: '/hareketler',
      size: const Size(1280, 900),
      prefs: prefs,
      moves: FakeMoves(
        moves: [
          mv(
            'i',
            kind: 'income',
            amount: 4200000,
            date: DateTime(2026, 11, 3),
            note: 'Maaş',
            category: 'maas',
            account: 'is',
          ),
          mv(
            'e',
            amount: 1100000,
            date: DateTime(2026, 11, 5),
            note: 'Kira',
            category: 'market',
            account: 'is',
          ),
          mv(
            'o',
            amount: 100,
            date: DateTime(2026, 10, 5),
            category: 'market',
            account: 'is',
          ),
        ],
      ),
    );

    testWidgets('Bu ay shows Net, Gelen and Giden', (t) async {
      await openTotals(t);
      final tile = find.byKey(const Key('movesMonth'));
      for (final text in [
        'Bu ay',
        'Net',
        'Gelen',
        'Giden',
        '+₺31.000',
        '+₺42.000',
        '−₺11.000',
      ]) {
        expect(
          find.descendant(of: tile, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
    });

    testWidgets('Bu ay names a past month', (t) async {
      await openTotals(t);
      await t.tap(find.bySemanticsLabel('Önceki ay'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('movesMonth')),
          matching: find.text('Ekim 2026'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('hidden amounts: Bu ay shows no digit', (t) async {
      await openTotals(t, prefs: const AppPrefs(hideAmounts: true));
      final tile = find.byKey(const Key('movesMonth'));
      final figures = t.widgetList<RollingFigure>(
        find.descendant(of: tile, matching: find.byType(RollingFigure)),
      );
      expect(figures, hasLength(3));
      for (final w in figures) {
        expect(RegExp(r'\d').hasMatch(w.text), isFalse, reason: w.text);
      }
    });
  });

  testWidgets('all-time search tables keep their headers', (t) async {
    await pumpWebApp(
      t,
      location: '/hareketler',
      size: const Size(1280, 900),
      moves: FakeMoves(
        moves: [
          mv(
            'n',
            amount: 100,
            date: DateTime(2026, 11, 3),
            note: 'Kayıt 1',
            category: 'market',
            account: 'is',
          ),
          mv(
            'o',
            amount: 200,
            date: DateTime(2026, 10, 3),
            note: 'Kayıt 2',
            category: 'market',
            account: 'is',
          ),
        ],
      ),
    );
    await t.enterText(find.byType(TextField), 'kayıt');
    await t.pumpAndSettle();
    await t.tap(find.text('Tüm zamanlar'));
    await t.pumpAndSettle();
    for (final label in ['Kasım 2026', 'Ekim 2026']) {
      expect(
        find.descendant(
          of: find.byKey(Key('monthTray-$label')),
          matching: find.byType(MoveTableHeader),
        ),
        findsOneWidget,
        reason: label,
      );
    }
  });

  testWidgets('without Yaklaşan the days tray comes right after Bu ay', (
    t,
  ) async {
    await pumpWebApp(
      t,
      location: '/hareketler',
      size: const Size(1280, 900),
      moves: FakeMoves(
        moves: [
          mv(
            'n',
            amount: 100,
            date: DateTime(2026, 11, 3),
            category: 'market',
            account: 'is',
          ),
        ],
      ),
    );
    int orderOf(String key) => t
        .widget<Enter>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Enter),
          ),
        )
        .order;
    expect(find.byType(UpcomingGroup), findsNothing);
    // Main first, then the side's Bu ay, then the days.
    expect(orderOf('movesControls'), 0);
    expect(orderOf('movesMonth'), 1);
    expect(orderOf('movesDays'), 2);
  });

  testWidgets('all-time search keeps months as separate tiles', (t) async {
    await pumpWebApp(
      t,
      location: '/hareketler',
      size: const Size(1280, 900),
      moves: FakeMoves(
        moves: [
          mv(
            'n',
            amount: 100,
            date: DateTime(2026, 11, 3),
            note: 'Kayıt 1',
            category: 'market',
            account: 'is',
          ),
          mv(
            'o',
            amount: 200,
            date: DateTime(2026, 10, 3),
            note: 'Kayıt 2',
            category: 'market',
            account: 'is',
          ),
        ],
      ),
    );
    await t.enterText(find.byType(TextField), 'kayıt');
    await t.pumpAndSettle();
    await t.tap(find.text('Tüm zamanlar'));
    await t.pumpAndSettle();
    final trays = find.byWidgetPredicate(
      (w) => w is Tile && '${w.key}'.contains('monthTray-'),
    );
    expect(trays, findsNWidgets(2));
    expect(
      find.ancestor(of: trays.first, matching: find.byType(Enter)),
      findsNothing,
    );
    expect(find.text('Kayıt 1'), findsOneWidget);
    expect(find.text('Kayıt 2'), findsOneWidget);
  });

  testWidgets('table headers at 1280', (t) async {
    await open(t);
    for (final h in ['Açıklama', 'Kategori', 'Ödeme', 'Tutar']) {
      expect(find.text(h), findsOneWidget, reason: h);
    }
    expect(find.byType(MoveTable), findsWidgets);
    expect(find.byType(MoveRow), findsNothing);
    final row = find.byKey(const Key('moveRow-a'));
    for (final cell in ['Migros', 'Market', 'Maximum', '−₺450']) {
      expect(
        find.descendant(of: row, matching: find.text(cell)),
        findsOneWidget,
        reason: cell,
      );
    }
    // The header sits over its column.
    expect(
      t.getTopLeft(find.text('Kategori')).dx,
      t.getTopLeft(find.descendant(of: row, matching: find.text('Market'))).dx,
    );
  });

  testWidgets('day headers keep the daily total', (t) async {
    await open(t);
    expect(find.textContaining('20 Kasım'), findsOneWidget);
    expect(find.text('−₺450'), findsNWidgets(2));
  });

  testWidgets('row opens the side panel', (t) async {
    await open(t);
    await t.tap(find.text('Migros'));
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(const Key('sheet'))).right, 1268);
  });

  testWidgets('pending row opens pending', (t) async {
    await open(t);
    expect(find.textContaining('Onay bekliyor'), findsOneWidget);
    await t.tap(find.text('Elektrik'));
    await t.pumpAndSettle();
    expect(find.textContaining('Onayla ·'), findsOneWidget);
  });

  testWidgets('search and filter narrow the table', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'kahve');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('moveRow-b')), findsOneWidget);
    expect(find.byKey(const Key('moveRow-a')), findsNothing);
    // Typing goes on after the scope control appears beside the field.
    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
    await t.tap(find.text('Gelir'));
    await t.pumpAndSettle();
    expect(find.byType(MoveTable), findsNothing);
    expect(find.text('Bu ayda gelir yok.'), findsOneWidget);
  });

  testWidgets('search, scope and filter share one row', (t) async {
    // The main area beside the side column is widest at 1200 of content.
    await open(t, size: const Size(1600, 900));
    await t.enterText(find.byType(TextField), 'kahve');
    await t.pumpAndSettle();
    final field = t.getCenter(find.byType(TextField)).dy;
    for (final label in ['Tüm zamanlar', 'Tekrarlayan']) {
      expect(
        t.getCenter(find.text(label)).dy,
        moreOrLessEquals(field, epsilon: 6),
        reason: label,
      );
    }
    expect(
      t.testTextInput.isVisible,
      isTrue,
      reason: 'the field keeps its focus',
    );
  });

  testWidgets('transfer shows both accounts', (t) async {
    await open(t);
    expect(
      find.descendant(
        of: find.byKey(const Key('moveRow-t')),
        matching: find.text('Nakit → Maaş hesabı'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('amounts end at the same x', (t) async {
    await open(t);
    final header = t.getTopRight(find.text('Tutar')).dx;
    for (final id in ['a', 'b', 't']) {
      final amount = find.descendant(
        of: find.byKey(Key('moveRow-$id')),
        matching: find.textContaining('₺'),
      );
      expect(
        t.getTopRight(amount).dx,
        moreOrLessEquals(header, epsilon: 0.5),
        reason: id,
      );
    }
  });

  Finder inPane(String pane, String key) => find.descendant(
    of: find.byKey(Key(pane)),
    matching: find.byKey(Key(key)),
  );

  int orderOf(WidgetTester t, String key) => t
      .widget<Enter>(
        find.descendant(of: find.byKey(Key(key)), matching: find.byType(Enter)),
      )
      .order;

  Future<void> openWithUpcoming(WidgetTester t) => pumpWebApp(
    t,
    location: '/hareketler',
    size: const Size(1280, 900),
    moves: moves(),
    recurring: FakeRecurring(
      rules: [rec('r1', name: 'Netflix', amount: 22999, day: 1)],
    ),
    wallet: testWallet(
      accounts: [
        cashAcc(),
        acc('is', name: 'Maaş hesabı'),
      ],
      cards: [cardRow('max', name: 'Maximum')],
    ),
  );

  testWidgets('panes: controls and days left, Bu ay and Yaklaşan right', (
    t,
  ) async {
    await openWithUpcoming(t);
    expect(inPane('mainPane', 'movesControls'), findsOneWidget);
    expect(inPane('mainPane', 'movesDays'), findsOneWidget);
    expect(inPane('sidePane', 'movesMonth'), findsOneWidget);
    expect(inPane('sidePane', 'upcomingTray'), findsOneWidget);
    // Both panes start at the same top.
    expect(
      t.getRect(find.byKey(const Key('movesMonth'))).top,
      t.getRect(find.byKey(const Key('movesControls'))).top,
    );
  });

  testWidgets('panes: intro order', (t) async {
    await openWithUpcoming(t);
    expect(
      [
        for (final key in [
          'movesControls',
          'movesMonth',
          'movesDays',
          'upcomingTray',
        ])
          orderOf(t, key),
      ],
      [0, 1, 2, 3],
    );
  });

  testWidgets('resizing across 840 keeps the search focused', (t) async {
    await open(t);
    await t.tap(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'migros');
    await t.pumpAndSettle();
    for (final width in [1000.0, 1280.0]) {
      t.view.physicalSize = Size(width, 900);
      await t.pumpAndSettle();
      expect(
        t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
        isTrue,
        reason: '$width',
      );
    }
  });

  testWidgets('all-time search: the months enter after Bu ay', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'a');
    await t.pumpAndSettle();
    await t.tap(find.text('Tüm zamanlar'));
    await t.pumpAndSettle();
    final trays = find.byWidgetPredicate(
      (w) => w is Tile && '${w.key}'.contains('monthTray-'),
    );
    expect(trays, findsWidgets);
    expect(orderOf(t, '${t.widget<Tile>(trays.first).key}'.split("'")[1]), 2);
  });

  testWidgets('resizing across 840 keeps the search', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'migros');
    await t.pumpAndSettle();
    for (final width in [1000.0, 900.0, 860.0, 1280.0]) {
      t.view.physicalSize = Size(width, 900);
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'migros',
        reason: '$width',
      );
    }
    expect(find.byKey(const Key('sidePane')), findsOneWidget);
  });

  testWidgets('a narrow web page: Bu ay, controls, Yaklaşan, days', (t) async {
    await pumpWebApp(
      t,
      location: '/hareketler',
      size: const Size(860, 1400),
      moves: moves(),
      recurring: FakeRecurring(
        rules: [rec('r1', name: 'Netflix', amount: 22999, day: 1)],
      ),
      wallet: testWallet(
        accounts: [
          cashAcc(),
          acc('is', name: 'Maaş hesabı'),
        ],
        cards: [cardRow('max', name: 'Maximum')],
      ),
    );
    expect(find.byKey(const Key('sidePane')), findsNothing);
    final tops = [
      for (final key in [
        'movesMonth',
        'movesControls',
        'upcomingTray',
        'movesDays',
      ])
        t.getRect(find.byKey(Key(key))).top,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(
      [
        for (final key in [
          'movesMonth',
          'movesControls',
          'upcomingTray',
          'movesDays',
        ])
          orderOf(t, key),
      ],
      [0, 1, 2, 3],
    );
  });

  testWidgets('phone list below 620', (t) async {
    await open(t, size: const Size(800, 900));
    expect(find.byType(MoveTable), findsNothing);
    expect(find.byType(MoveRow), findsWidgets);
  });

  for (final width in [900.0, 1110.0, 1130.0, 1200.0]) {
    testWidgets('no overflow at $width with scale 1.6 and long names', (
      t,
    ) async {
      await open(t, size: Size(width, 1600), textScale: 1.6, note: _long);
      await t.enterText(find.byType(TextField), 'a');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
