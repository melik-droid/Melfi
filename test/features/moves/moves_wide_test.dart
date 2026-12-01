import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/features/ledger/move_row.dart';
import 'package:melfi/features/ledger/move_table.dart';

import '../../support/ledger.dart';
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
    await open(t);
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

  testWidgets('phone list below 620', (t) async {
    await open(t, size: const Size(800, 900));
    expect(find.byType(MoveTable), findsNothing);
    expect(find.byType(MoveRow), findsWidgets);
  });

  for (final width in [900.0, 1200.0]) {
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
