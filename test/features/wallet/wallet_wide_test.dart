import 'package:melfi/features/wallet/cards_section.dart';
import 'package:melfi/features/debts/debts_section.dart';
import 'package:melfi/features/wallet/accounts_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:melfi/design/design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/features/wallet/card_stack.dart';
import 'package:melfi/features/wallet/wallet_model.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../../support/wallet.dart';
import '../../support/web.dart';

const _long = 'Çok uzun bir kart adı burada durmadan devam ediyor';

void main() {
  Wallet two({String first = 'Maximum'}) => testWallet(
    accounts: [
      cashAcc(),
      acc('is', name: 'Maaş hesabı'),
    ],
    cards: [
      cardRow('max', name: first),
      cardRow('bonus', name: 'Bonus', order: 1, cut: 10, due: 20),
    ],
  );

  Future<void> open(
    WidgetTester t, {
    Size size = const Size(1280, 900),
    double textScale = 1,
    Wallet? wallet,
  }) => pumpWebApp(
    t,
    location: '/cuzdan',
    size: size,
    textScale: textScale,
    wallet: wallet ?? two(),
  );

  Finder panel(String id) => find.byKey(Key('cardPanel-$id'));

  ProviderContainer container(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(Scaffold).first));

  /// The part of a covered card that stays in view.
  Future<void> tapCard(WidgetTester t, String id) async {
    await t.tapAt(
      t.getTopLeft(find.byKey(Key('card-$id'))) + const Offset(40, 24),
    );
    await t.pumpAndSettle();
  }

  Finder inPane(String pane, Finder f) =>
      find.descendant(of: find.byKey(Key(pane)), matching: f);

  /// A tile's own intro, or the one around [f].
  int orderOf(WidgetTester t, Finder f) {
    final own = find.descendant(of: f, matching: find.byType(Enter));
    return t
        .widget<Enter>(
          own.evaluate().isNotEmpty
              ? own.first
              : find.ancestor(of: f, matching: find.byType(Enter)).first,
        )
        .order;
  }

  testWidgets('panes: the deck and figures right, the panel left', (t) async {
    await open(t);
    expect(inPane('sidePane', find.byType(CardStack)), findsOneWidget);
    expect(inPane('sidePane', find.text('Toplam borç')), findsOneWidget);
    expect(inPane('sidePane', find.text('Sırala')), findsOneWidget);
    expect(
      inPane('sidePane', find.bySemanticsLabel('Kart ekle')),
      findsOneWidget,
    );
    final tray = find.byKey(const Key('cardTray'));
    expect(inPane('mainPane', tray), findsOneWidget);
    expect(t.widget<Tile>(tray).kind, TileKind.tray);
    expect(find.descendant(of: tray, matching: panel('max')), findsOneWidget);
    expect(
      t.getRect(tray).right,
      lessThan(t.getRect(find.byType(CardStack)).left),
    );
  });

  testWidgets('panes: intro order', (t) async {
    await open(t);
    expect(orderOf(t, find.byKey(const Key('cardTray'))), 0);
    expect(orderOf(t, find.byKey(const Key('cardFigures'))), 1);
    expect(orderOf(t, find.byType(CardStack)), 2);
  });

  testWidgets('the width never changes between parts', (t) async {
    await open(t);
    final widths = <double>[t.getSize(find.byKey(const Key('cardTray'))).width];
    for (final (part, key) in [
      ('Hesaplar', 'accountsTray'),
      ('Borçlar', 'debtsTray'),
    ]) {
      await t.tap(find.text(part));
      await t.pumpAndSettle();
      widths.add(t.getSize(find.byKey(Key(key))).width);
    }
    expect(widths.toSet(), hasLength(1), reason: '$widths');
  });

  testWidgets('a narrow web page keeps its width between parts', (t) async {
    await open(t, size: const Size(1050, 900));
    expect(find.byKey(const Key('sidePane')), findsNothing);
    final widths = <double>[t.getSize(find.byType(CardsSection)).width];
    for (final (part, type) in [
      ('Hesaplar', AccountsSection),
      ('Borçlar', DebtsSection),
    ]) {
      await t.tap(find.text(part));
      await t.pumpAndSettle();
      widths.add(t.getSize(find.byType(type)).width);
    }
    expect(widths.toSet(), hasLength(1), reason: '$widths');
  });

  testWidgets('Hesaplar: the total and Aktar right, the list left', (t) async {
    await open(t);
    await t.tap(find.text('Hesaplar'));
    await t.pumpAndSettle();
    expect(inPane('sidePane', find.text('Toplam bakiye')), findsOneWidget);
    expect(inPane('sidePane', find.text('Aktar')), findsOneWidget);
    expect(
      inPane('sidePane', find.bySemanticsLabel('Hesap ekle')),
      findsOneWidget,
    );
    expect(inPane('mainPane', find.text('Maaş hesabı')), findsOneWidget);
  });

  testWidgets('no cards: the empty state left, Kart ekle right', (t) async {
    await open(t, wallet: testWallet());
    expect(
      inPane('mainPane', find.text('Henüz kart eklemedin.')),
      findsOneWidget,
    );
    expect(
      inPane('sidePane', find.bySemanticsLabel('Kart ekle')),
      findsOneWidget,
    );
    expect(find.byType(CardStack), findsNothing);
  });

  testWidgets('resizing across 840 keeps the open card', (t) async {
    await open(t);
    await tapCard(t, 'bonus');
    t.view.physicalSize = const Size(1000, 900);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sidePane')), findsNothing);
    expect(panel('bonus'), findsOneWidget);
    t.view.physicalSize = const Size(1280, 900);
    await t.pumpAndSettle();
    expect(panel('bonus'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('first card selected without a tap', (t) async {
    await open(t);
    expect(panel('max'), findsOneWidget);
    expect(find.text('Tüm kartlar'), findsNothing);
    expect(find.text('Ayrıntı için bir karta dokun'), findsNothing);
    expect(find.text('Sırala'), findsOneWidget);
    expect(find.bySemanticsLabel('Kart ekle'), findsOneWidget);
    expect(container(t).read(walletViewProvider).selectedCardId, isNull);
  });

  testWidgets('tapping another card switches the panel', (t) async {
    await open(t);
    await tapCard(t, 'bonus');
    expect(panel('bonus'), findsOneWidget);
    expect(panel('max'), findsNothing);
    // The deck stays a deck, so the other card can be picked again.
    await tapCard(t, 'max');
    expect(panel('max'), findsOneWidget);
    // A second click on the shown card leaves it shown.
    await tapCard(t, 'max');
    expect(panel('max'), findsOneWidget);
    expect(find.text('Sırala'), findsOneWidget);
  });

  testWidgets('archived selection falls back to the first card', (t) async {
    await open(t);
    container(t).read(walletViewProvider.notifier).select('gone');
    await t.pumpAndSettle();
    expect(panel('max'), findsOneWidget);
    expect(container(t).read(walletViewProvider).selectedCardId, 'gone');
  });

  testWidgets('no cards shows the empty state', (t) async {
    await open(t, wallet: testWallet());
    expect(find.text('Henüz kart eklemedin.'), findsOneWidget);
    expect(find.byType(CardStack), findsNothing);
  });

  testWidgets('account row opens the side panel', (t) async {
    await open(t);
    await t.tap(find.text('Hesaplar'));
    await t.pumpAndSettle();
    expect(
      t.getSize(find.byKey(const Key('accountsTray'))).width,
      greaterThan(600),
    );
    await t.tap(find.text('Maaş hesabı'));
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(const Key('sheet'))).right, 1268);
    expect(cashAccountId, isNotEmpty);
  });

  testWidgets('crossing 720 keeps the selected card', (t) async {
    await open(t);
    await tapCard(t, 'bonus');
    t.view.physicalSize = const Size(500, 900);
    await t.pumpAndSettle();
    expect(find.text('Tüm kartlar'), findsOneWidget);
    expect(panel('bonus'), findsOneWidget);
    t.view.physicalSize = const Size(1280, 900);
    await t.pumpAndSettle();
    expect(panel('bonus'), findsOneWidget);
    expect(find.text('Tüm kartlar'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('one column below 840 of content', (t) async {
    await open(t, size: const Size(900, 900));
    expect(find.text('Ayrıntı için bir karta dokun'), findsOneWidget);
    expect(panel('max'), findsNothing);
  });

  for (final width in [720.0, 900.0, 1100.0, 1110.0, 1130.0, 1280.0]) {
    testWidgets('no overflow at $width with scale 1.6', (t) async {
      await open(
        t,
        size: Size(width, 2000),
        textScale: 1.6,
        wallet: two(first: _long),
      );
      expect(t.takeException(), isNull);
      for (final part in ['Hesaplar', 'Borçlar']) {
        await t.tap(find.text(part));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: part);
      }
    });
  }
}
