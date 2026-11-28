import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/debt/widgets/wallet_stack.dart';

(Account, CreditCardProfile) _makeCard({
  required String id,
  required String bank,
  required String name,
  required String last4,
  required int colorHex,
  int debtKurus = 1000000,
  DateTime? createdAt,
}) {
  final ts = createdAt ?? DateTime(2026, 11, 1);
  final account = Account(
    id: id,
    name: name,
    type: 'credit_card',
    bankName: bank,
    balanceKurus: -debtKurus,
    currency: 'TRY',
    colorHex: colorHex,
    isArchived: false,
    createdAt: ts,
    updatedAt: ts,
  );
  final profile = CreditCardProfile(
    accountId: id,
    creditLimitKurus: 10000000,
    closingDay: 10,
    dueDay: 20,
    minPaymentRate: 0.40,
    contractualMonthlyRate: 0.045,
    overdueMonthlyRate: 0.048,
    kkdfRate: 0.15,
    bsmvRate: 0.15,
    last4: last4,
    updatedAt: ts,
  );
  return (account, profile);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  final threeCards = [
    _makeCard(
      id: 'card_1',
      bank: 'İş Bankası',
      name: 'Maximum',
      last4: '1111',
      colorHex: 0xFF1E3A8A,
      debtKurus: 4252528,
      createdAt: DateTime(2026, 11, 1),
    ),
    _makeCard(
      id: 'card_2',
      bank: 'Garanti',
      name: 'Bonus',
      last4: '2222',
      colorHex: 0xFF0B6E4F,
      debtKurus: 1500000,
      createdAt: DateTime(2026, 11, 2),
    ),
    _makeCard(
      id: 'card_3',
      bank: 'Akbank',
      name: 'Axess',
      last4: '3333',
      colorHex: 0xFFB4232B,
      debtKurus: 800000,
      createdAt: DateTime(2026, 11, 3),
    ),
  ];

  group('WalletStack', () {
    testWidgets(
      'with 3 cards, tapping back card brings it to front and tapping front calls onOpen',
      (t) async {
        String? openedId;
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);

        await t.pumpWidget(
          MaterialApp(
            theme: buildLightTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: WalletStack(
                  cards: threeCards,
                  onOpen: (id) => openedId = id,
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        // First card (oldest) starts at the front; newest (card_3) is at the back.
        expect(
          find.descendant(
            of: find.byKey(const Key('walletFront')),
            matching: find.text('İş Bankası'),
          ),
          findsOneWidget,
        );

        // Tap the back card's visible peek area (bank title is in top 56 px).
        await t.tap(find.text('Akbank'));
        await t.pumpAndSettle();

        expect(openedId, isNull);
        expect(
          find.descendant(
            of: find.byKey(const Key('walletFront')),
            matching: find.text('Akbank'),
          ),
          findsOneWidget,
        );

        // Check paint order: front CardFace is painted last in Stack.
        final faces = t.widgetList<CardFace>(find.byType(CardFace)).toList();
        expect(faces.last.bank, 'Akbank');

        // Tapping the front card calls onOpen with its account id.
        await t.tap(find.byKey(const Key('walletFront')));
        await t.pumpAndSettle();
        expect(openedId, 'card_3');
      },
    );

    testWidgets('with 1, 2 and 5 cards at 360 px there is no overflow', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);

      final fiveCards = [
        ...threeCards,
        _makeCard(
          id: 'card_4',
          bank: 'Yapı Kredi',
          name: 'World',
          last4: '4444',
          colorHex: 0xFF4B3FF2,
          createdAt: DateTime(2026, 11, 4),
        ),
        _makeCard(
          id: 'card_5',
          bank: 'QNB',
          name: 'CardFinans',
          last4: '5555',
          colorHex: 0xFF0E0E12,
          createdAt: DateTime(2026, 11, 5),
        ),
      ];

      for (final count in [1, 2, 5]) {
        await t.pumpWidget(
          MaterialApp(
            theme: buildLightTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: WalletStack(
                  cards: fiveCards.take(count).toList(),
                  onOpen: (_) {},
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(CardFace), findsNWidgets(count));
        expect(t.takeException(), isNull);
      }
    });

    testWidgets('under disableAnimations the swap completes in a single pump', (
      t,
    ) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: MaterialApp(
            theme: buildLightTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: WalletStack(cards: threeCards, onOpen: (_) {}),
              ),
            ),
          ),
        ),
      );
      await t.pump();

      final initialFrontTop = t.getTopLeft(find.byKey(const Key('walletFront'))).dy;

      // Tap back card and pump exactly ONE frame.
      await t.tap(find.text('Akbank'));
      await t.pump();

      expect(
        find.descendant(
          of: find.byKey(const Key('walletFront')),
          matching: find.text('Akbank'),
        ),
        findsOneWidget,
      );
      final newFrontTop = t.getTopLeft(find.byKey(const Key('walletFront'))).dy;
      expect(newFrontTop, closeTo(initialFrontTop, 0.01));
      expect(t.binding.hasScheduledFrame, isFalse);
    });
  });
}
