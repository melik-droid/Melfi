import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/home/home_parts.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/home/home_tiles.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/tile_parts.dart';
import 'package:melfi/features/wallet/card_face.dart';
import 'package:melfi/features/wallet/cards_section.dart';
import 'package:melfi/features/wallet/wallet_model.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/sheet.dart';
import '../../support/wallet.dart';

final _dec6 = DateTime(2026, 12, 6, 10);

void main() {
  MelfiColors colors(WidgetTester t) =>
      t.element(find.byType(Scaffold).first).colors;

  group('Özet', () {
    Future<ProviderContainer> pump(
      WidgetTester t,
      Wallet wallet, {
      DateTime? now,
      AppPrefs prefs = const AppPrefs(),
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        host(
          const HomeScreen(),
          textScale: textScale,
          overrides: ledgerOverrides(
            wallet: wallet,
            now: now,
            prefs: prefs,
            // An October record, so the previous month can be opened.
            moves: FakeMoves(
              moves: [mv('old', date: DateTime(2026, 10, 3), account: 'is')],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      return ProviderScope.containerOf(t.element(find.byType(HomeScreen)));
    }

    Color strip(WidgetTester t) =>
        (t.widget<Container>(find.byKey(const Key('cardWarn-max'))).decoration!
                as BoxDecoration)
            .color!;

    testWidgets('a near payment warns and offers to pay', (t) async {
      await pump(t, paymentWallet());
      expect(find.text('Maximum son ödemesi 5 gün sonra'), findsOneWidget);
      expect(find.text('5 Ara · ekstreden ₺500 kaldı'), findsOneWidget);
      expect(strip(t), colors(t).warnSoft);
      // Inside the Kartlar tile, under the cards.
      final label = find.byKey(const Key('cardWarn-max'));
      expect(
        find.ancestor(of: label, matching: find.byType(CardsTile)),
        findsOneWidget,
      );
      expect(
        t.getTopLeft(label).dy,
        greaterThan(t.getBottomLeft(find.byType(MiniCard)).dy),
      );

      // The warning carries the payment; no second button below it.
      expect(find.widgetWithText(TileButton, 'Ödeme gir'), findsNothing);
      await tapOn(t, find.descendant(of: label, matching: find.text('Öde')));
      expect(find.text('Nereden ödedin?'), findsOneWidget);
    });

    testWidgets('a cut statement asks for its amount', (t) async {
      await pump(
        t,
        paymentWallet(statement: null, settings: {'due_warn_days': '3'}),
      );
      expect(find.text('Maximum ekstresi kesildi'), findsOneWidget);
      expect(find.text('25 Kas kesimi · son ödeme 5 Ara'), findsOneWidget);
      expect(strip(t), colors(t).accentSoft);
      await tapOn(t, find.text('Ekstreyi gir'));
      expect(find.text('Ekstreyi kaydet'), findsOneWidget);
    });

    testWidgets('a late payment is red', (t) async {
      await pump(t, paymentWallet(today: _dec6), now: _dec6);
      expect(find.text('Maximum son ödemesi geçti'), findsOneWidget);
      expect(find.text('5 Ara · ekstreden ₺500 kaldı'), findsOneWidget);
      expect(strip(t), colors(t).dangerSoft);
    });

    testWidgets('late without a statement names the debt', (t) async {
      await pump(
        t,
        paymentWallet(statement: null, paid: 0, today: _dec6),
        now: _dec6,
      );
      expect(find.text('5 Ara · borç ₺1.000'), findsOneWidget);
    });

    testWidgets('tapping the text opens the card in Cüzdan', (t) async {
      final container = await pump(t, paymentWallet());
      // The screen alone has no router; the view is what changes.
      await t.ensureVisible(find.text('Maximum son ödemesi 5 gün sonra'));
      await t.pumpAndSettle();
      await t.tap(find.text('Maximum son ödemesi 5 gün sonra'));
      expect(container.read(walletViewProvider).selectedCardId, 'max');
      t.takeException();
    });

    testWidgets('nothing in a past month, nothing when paid', (t) async {
      final container = await pump(t, paymentWallet());
      container.read(selectedMonthProvider.notifier).step(-1);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('cardWarn-max')), findsNothing);

      await t.pumpWidget(const SizedBox());
      await pump(t, paymentWallet(statement: 30000));
      expect(find.byKey(const Key('cardWarn-max')), findsNothing);
    });

    testWidgets('the warning shows once, the small card still says it', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await pump(t, paymentWallet());
      expect(
        find.descendant(
          of: find.byType(MiniCard),
          matching: find.text('5 gün'),
        ),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel('Maximum kartı, borç ₺700, 5 gün'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await pump(
        t,
        paymentWallet(),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('selected card', () {
    Future<void> pump(
      WidgetTester t,
      Wallet wallet, {
      DateTime? now,
      AppPrefs prefs = const AppPrefs(),
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        host(
          ListView(
            padding: const EdgeInsets.all(20),
            children: [CardsSection(selectedId: 'max', onSelect: (_) {})],
          ),
          textScale: textScale,
          overrides: ledgerOverrides(wallet: wallet, now: now, prefs: prefs),
        ),
      );
      await t.pumpAndSettle();
    }

    Color? dueColor(WidgetTester t) => t
        .widget<Text>(
          find.descendant(
            of: find.byKey(const Key('dueDate')),
            matching: find.textContaining('Ara'),
          ),
        )
        .style!
        .color;

    testWidgets('shows how far the statement is paid', (t) async {
      await pump(t, paymentWallet());
      expect(find.text('25 Kas ekstresi · ₺800'), findsOneWidget);
      expect(find.text('₺500 kaldı'), findsOneWidget);
      expect(find.text('Ödenen ₺300'), findsOneWidget);
      expect(find.text('Son ödeme yaklaşıyor'), findsOneWidget);
      expect(find.text('Kartı düzenle'), findsOneWidget);
      expect(dueColor(t), colors(t).warn);
      final pay = t.getRect(find.widgetWithText(MButton, 'Ödeme gir'));
      final spend = t.getRect(find.widgetWithText(MButton, 'Harcama ekle'));
      expect(pay.top, spend.top);
      expect(pay.right, lessThan(spend.left));

      await tapOn(t, find.text('Tutarı düzelt'));
      expect(find.text('Ekstreyi kaydet'), findsOneWidget);
    });

    testWidgets('Ödeme gir opens the payment sheet', (t) async {
      await pump(t, paymentWallet());
      await tapOn(t, find.widgetWithText(MButton, 'Ödeme gir'));
      expect(find.text('Nereden ödedin?'), findsOneWidget);
    });

    testWidgets('asks for a missing statement', (t) async {
      await pump(t, paymentWallet(statement: null));
      expect(find.text('25 Kas ekstresinin tutarı girilmedi'), findsOneWidget);
      await tapOn(t, find.text('Tutarı gir'));
      expect(find.text('Ekstreyi kaydet'), findsOneWidget);
    });

    testWidgets('a paid statement', (t) async {
      await pump(t, paymentWallet(statement: 30000));
      expect(find.text('Ekstrenin tamamı ödendi'), findsOneWidget);
      expect(find.text('₺0 kaldı'), findsOneWidget);
      expect(dueColor(t), colors(t).text);
    });

    testWidgets('a period paid without a statement', (t) async {
      await pump(t, paymentWallet(statement: null, today: _dec6), now: _dec6);
      expect(find.text('Bu dönem için ödeme girildi'), findsOneWidget);
      expect(find.text('Tutarı gir'), findsOneWidget);
    });

    testWidgets('a late one is red', (t) async {
      await pump(t, paymentWallet(today: _dec6), now: _dec6);
      expect(find.text('Son ödeme geçti'), findsOneWidget);
      expect(find.text('Gecikti'), findsOneWidget);
      expect(dueColor(t), colors(t).danger);
    });

    testWidgets('without debt it says so and asks nothing', (t) async {
      await pump(t, paymentWallet(debt: 0, paid: 0, statement: null));
      expect(find.text('Borç yok'), findsOneWidget);
      expect(find.text('Tutarı gir'), findsNothing);
    });

    testWidgets('a period before the card was added stays quiet', (t) async {
      final wallet = testWallet(
        cards: [cardRow('max', debt: 100000, created: _dec6)],
        today: _dec6,
      );
      await pump(t, wallet, now: _dec6);
      expect(find.text('Tutarı gir'), findsNothing);
      expect(find.text('Borç yok'), findsNothing);
      expect(find.text('Son ödeme geçti'), findsNothing);
    });

    testWidgets('the card face carries the warning label', (t) async {
      final handle = t.ensureSemantics();
      await pump(t, paymentWallet());
      expect(
        find.descendant(
          of: find.byType(CardFace),
          matching: find.text('5 gün'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('borç ₺700, 5 gün')), findsWidgets);
      handle.dispose();
    });

    testWidgets('hidden amounts', (t) async {
      await pump(t, paymentWallet(), prefs: const AppPrefs(hideAmounts: true));
      expect(find.textContaining(RegExp(r'₺[0-9]')), findsNothing);
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await pump(
        t,
        paymentWallet(),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('figures sit at the right edge with short text', (t) async {
      await pump(t, paymentWallet(), size: const Size(600, 900));
      final rest = t.getTopRight(find.text('₺500 kaldı')).dx;
      final fix = t.getTopRight(find.text('Tutarı düzelt')).dx;
      expect(rest, closeTo(fix, 1));
      // The page's 20, the card tray's 12, the card's 15.
      expect(rest, closeTo(600 - 20 - 12 - 15, 1));
    });
  });

  test('the wallet used here warns', () {
    expect(paymentWallet().hasUrgent, isTrue);
    expect(testWallet().hasUrgent, isFalse);
  });
}
