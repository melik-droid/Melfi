import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/debts/debts_model.dart';
import 'package:melfi/features/ledger/move_detail.dart';
import 'package:melfi/features/wallet/wallet_model.dart';
import 'package:melfi/features/wallet/wallet_ui.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/payments.dart';

void main() {
  late FakeMoves moves;
  late FakeCategories categories;

  Future<void> pumpDetail(
    WidgetTester t,
    String movementId, {
    List<Movement> items = const [],
    List<InstallmentPurchase> purchases = const [],
    List<Category>? cats,
    Map<String, String>? names,
    Wallet? wallet,
    DebtsView debts = const DebtsView(loans: [], debts: []),
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
    bool openImmediately = true,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    moves = FakeMoves(moves: items, purchases: purchases, names: names);
    categories = FakeCategories(categories: cats);
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => Center(
            child: MButton(
              label: 'Aç',
              onPressed: () => openMove(context, movementId),
            ),
          ),
        ),
        textScale: textScale,
        overrides: ledgerOverrides(
          wallet: wallet,
          debts: debts,
          prefs: prefs,
          moves: moves,
          categories: categories,
        ),
      ),
    );
    if (openImmediately) {
      await t.tap(find.text('Aç'));
      await t.pumpAndSettle();
    }
  }

  ProviderContainer container(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(Scaffold)));

  List<Container> segmentBars(WidgetTester t) => t
      .widgetList<Container>(
        find.descendant(
          of: find.byKey(const Key('detailSegments')),
          matching: find.byType(Container),
        ),
      )
      .toList();

  testWidgets('expense shows Kategori, Tarih, Ödeme and Tek seferlik', (
    t,
  ) async {
    await pumpDetail(
      t,
      'm1',
      items: [
        mv(
          'm1',
          kind: 'expense',
          amount: 45000,
          date: DateTime(2026, 11, 28),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    expect(find.text('Ayrıntı'), findsOneWidget);
    expect(find.byIcon(Lu.shoppingCart), findsOneWidget);
    expect(find.text('M'), findsNothing);
    expect(find.text('Migros'), findsOneWidget);
    final amountText = t.widget<Text>(find.text('−₺450'));
    expect(amountText.style!.fontSize, 40);
    expect(amountText.style!.fontWeight, FontWeight.w600);
    expect(amountText.style!.color, MelfiColors.light.text);

    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Tarih'), findsOneWidget);
    expect(find.text('28 Kasım 2026'), findsOneWidget);
    expect(find.text('Ödeme'), findsOneWidget);
    expect(find.text('Maximum'), findsOneWidget);
    expect(find.text('Tür'), findsOneWidget);
    expect(find.text('Tek seferlik'), findsOneWidget);
  });

  testWidgets('income shows Kategori, Tarih, Hesap and Tek seferlik', (
    t,
  ) async {
    await pumpDetail(
      t,
      'm2',
      items: [
        mv(
          'm2',
          kind: 'income',
          amount: 4200000,
          date: DateTime(2026, 11, 15),
          note: 'Kasım maaşı',
          category: 'maas',
          account: 'is',
        ),
      ],
    );

    final amountText = t.widget<Text>(find.text('+₺42.000'));
    expect(amountText.style!.color, MelfiColors.light.income);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Maaş'), findsOneWidget);
    expect(find.text('Tarih'), findsOneWidget);
    expect(find.text('15 Kasım 2026'), findsOneWidget);
    expect(find.text('Hesap'), findsOneWidget);
    expect(find.text('Maaş hesabı'), findsOneWidget);
    expect(find.text('Tür'), findsOneWidget);
    expect(find.text('Tek seferlik'), findsOneWidget);
    expect(find.text('Ödeme'), findsNothing);
  });

  testWidgets('transfer shows Nereden → nereye, Tarih and Aktarım', (t) async {
    await pumpDetail(
      t,
      'm3',
      items: [
        mv(
          'm3',
          kind: 'transfer',
          amount: 50000,
          date: DateTime(2026, 11, 20),
          account: 'is',
          toAccount: cashAccountId,
        ),
      ],
    );

    final amountText = t.widget<Text>(find.text('₺500'));
    expect(amountText.style!.color, MelfiColors.light.muted);
    expect(find.text('Nereden → nereye'), findsOneWidget);
    expect(find.text('Maaş hesabı → Nakit'), findsOneWidget);
    expect(find.text('Tarih'), findsOneWidget);
    expect(find.text('20 Kasım 2026'), findsOneWidget);
    expect(find.text('Tür'), findsOneWidget);
    expect(find.text('Aktarım'), findsNWidgets(2)); // header title + Tür value
    expect(find.text('Kategori'), findsNothing);
  });

  testWidgets('installment rows and progress panel', (t) async {
    await pumpDetail(
      t,
      'm4',
      purchases: [
        purchaseRow(
          'p1',
          card: 'max',
          category: 'diger',
          note: 'Televizyon',
          total: 600000,
          count: 6,
          date: DateTime(2026, 10, 15),
        ),
      ],
      items: [
        mv(
          'm4',
          kind: 'expense',
          amount: 100000,
          date: DateTime(2026, 11, 25),
          note: 'Televizyon',
          category: 'diger',
          card: 'max',
          purchase: 'p1',
          installmentNo: 2,
        ),
      ],
    );

    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Diğer'), findsOneWidget);
    expect(find.text('Ekstre'), findsOneWidget);
    expect(find.text('25 Kasım 2026'), findsOneWidget);
    expect(find.text('Alışveriş'), findsOneWidget);
    expect(find.text('15 Ekim 2026'), findsOneWidget);
    expect(find.text('Ödeme'), findsOneWidget);
    expect(find.text('Maximum'), findsOneWidget);
    expect(find.text('Tür'), findsOneWidget);
    expect(find.text('Taksitli'), findsOneWidget);

    expect(find.text('Taksit 2/6'), findsOneWidget);
    expect(find.text('Toplam ₺6.000'), findsOneWidget);
    expect(
      find.text('Kalan 4 taksit. Her ay kendiliğinden yazılır.'),
      findsOneWidget,
    );

    final bars = segmentBars(t);
    expect(bars, hasLength(6));
    for (var i = 0; i < 6; i++) {
      final box = bars[i].decoration! as BoxDecoration;
      expect(
        box.color,
        i < 2 ? MelfiColors.light.accent : MelfiColors.light.line,
      );
    }
  });

  testWidgets('last installment says Son taksit.', (t) async {
    await pumpDetail(
      t,
      'm6',
      purchases: [
        purchaseRow(
          'p1',
          card: 'max',
          category: 'diger',
          note: 'Kulaklık',
          total: 300000,
          count: 3,
          date: DateTime(2026, 9, 10),
        ),
      ],
      items: [
        mv(
          'm6',
          kind: 'expense',
          amount: 100000,
          date: DateTime(2026, 11, 25),
          note: 'Kulaklık',
          category: 'diger',
          card: 'max',
          purchase: 'p1',
          installmentNo: 3,
        ),
      ],
    );

    expect(find.text('Taksit 3/3'), findsOneWidget);
    expect(find.text('Son taksit.'), findsOneWidget);
    final bars = segmentBars(t);
    expect(bars, hasLength(3));
    for (final bar in bars) {
      expect(
        (bar.decoration! as BoxDecoration).color,
        MelfiColors.light.accent,
      );
    }
  });

  testWidgets('Sil removes and offers undo', (t) async {
    await pumpDetail(
      t,
      'm1',
      items: [
        mv(
          'm1',
          kind: 'expense',
          amount: 45000,
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    await t.tap(find.widgetWithText(MButton, 'Sil'));
    await t.pumpAndSettle();

    expect(find.text('Ayrıntı'), findsNothing);
    expect(moves.calls, ['remove move:m1']);
    expect(container(t).read(toastProvider)?.message, 'Migros silindi');

    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(moves.calls.last, 'restore move:m1');
  });

  testWidgets('a slow delete still offers undo', (t) async {
    await pumpDetail(
      t,
      'm1',
      items: [
        mv(
          'm1',
          kind: 'expense',
          amount: 45000,
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );
    moves.delay = () => Future<void>.delayed(const Duration(milliseconds: 200));

    await t.tap(find.widgetWithText(MButton, 'Sil'));
    await t.pump(const Duration(milliseconds: 50));
    await t.pumpAndSettle();
    expect(find.text('Ayrıntı'), findsNothing);
    expect(t.takeException(), isNull);
    expect(container(t).read(toastProvider)?.message, 'Migros silindi');

    container(t).read(toastProvider.notifier).undo();
    await t.pump(const Duration(milliseconds: 250));
    expect(moves.calls, ['remove move:m1', 'restore move:m1']);
  });

  testWidgets('an installment asks before deleting the whole purchase', (
    t,
  ) async {
    await pumpDetail(
      t,
      'm4',
      purchases: [
        purchaseRow(
          'p1',
          card: 'max',
          category: 'diger',
          note: 'Televizyon',
          total: 600000,
          count: 6,
          date: DateTime(2026, 10, 15),
        ),
      ],
      items: [
        mv(
          'm4',
          kind: 'expense',
          amount: 100000,
          date: DateTime(2026, 11, 25),
          note: 'Televizyon',
          category: 'diger',
          card: 'max',
          purchase: 'p1',
          installmentNo: 2,
        ),
      ],
    );

    await t.tap(find.widgetWithText(MButton, 'Sil'));
    await t.pumpAndSettle();

    expect(moves.calls, isEmpty);
    expect(find.byType(FormNote), findsOneWidget);
    expect(
      find.text('Bu alışverişin 6 taksidinin hepsi silinir.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(MButton, 'Hepsini sil'), findsOneWidget);

    await t.tap(find.widgetWithText(MButton, 'Hepsini sil'));
    await t.pumpAndSettle();

    expect(find.text('Ayrıntı'), findsNothing);
    expect(moves.calls, ['remove purchase:p1']);
    expect(container(t).read(toastProvider)?.message, 'Televizyon silindi');

    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(moves.calls.last, 'restore purchase:p1');
  });

  testWidgets('Düzenle opens the filled form', (t) async {
    await pumpDetail(
      t,
      'm1',
      items: [
        mv(
          'm1',
          kind: 'expense',
          amount: 45000,
          date: DateTime(2026, 11, 28),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    await t.tap(find.widgetWithText(MButton, 'Düzenle'));
    await t.pumpAndSettle();

    expect(find.bySemanticsLabel('Hareketi düzenle'), findsOneWidget);
    expect(find.text('₺450'), findsOneWidget);
    expect(find.bySemanticsLabel('Geri'), findsOneWidget);
  });

  testWidgets('a transfer opens the transfer form', (t) async {
    await pumpDetail(
      t,
      'm3',
      items: [
        mv(
          'm3',
          kind: 'transfer',
          amount: 50000,
          date: DateTime(2026, 11, 20),
          account: 'is',
          toAccount: cashAccountId,
        ),
      ],
    );

    await t.tap(find.widgetWithText(MButton, 'Düzenle'));
    await t.pumpAndSettle();

    expect(find.text('Aktarımı düzenle'), findsOneWidget);
    expect(find.text('₺500'), findsWidgets);
    expect(find.bySemanticsLabel('Geri'), findsOneWidget);
  });

  testWidgets(
    'an installment opens with the total, the purchase date and the count',
    (t) async {
      await pumpDetail(
        t,
        'm4',
        purchases: [
          purchaseRow(
            'p1',
            card: 'max',
            category: 'diger',
            note: 'Televizyon',
            total: 600000,
            count: 6,
            date: DateTime(2026, 10, 15),
          ),
        ],
        items: [
          mv(
            'm4',
            kind: 'expense',
            amount: 100000,
            date: DateTime(2026, 11, 25),
            note: 'Televizyon',
            category: 'diger',
            card: 'max',
            purchase: 'p1',
            installmentNo: 2,
          ),
        ],
      );

      await t.tap(find.widgetWithText(MButton, 'Düzenle'));
      await t.pumpAndSettle();

      expect(find.bySemanticsLabel('Hareketi düzenle'), findsOneWidget);
      expect(find.text('₺6.000'), findsOneWidget);
      expect(find.text('15 Eki'), findsOneWidget);
      expect(
        find.text('Değişiklik alışverişin 6 taksidine birden uygulanır.'),
        findsOneWidget,
      );
      expect(
        t
            .getSemantics(
              find.descendant(
                of: find.byType(MSegmented<int>),
                matching: find.text('6'),
              ),
            )
            .flagsCollection
            .isSelected
            .toBoolOrNull(),
        isTrue,
      );
    },
  );

  testWidgets('a movement that disappears shows nothing', (t) async {
    await pumpDetail(
      t,
      'm1',
      items: [
        mv(
          'm1',
          kind: 'expense',
          amount: 45000,
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );
    expect(find.text('Migros'), findsOneWidget);

    moves.setMoves(const []);
    await t.pumpAndSettle();

    expect(find.text('Migros'), findsNothing);
    expect(find.widgetWithText(MButton, 'Sil'), findsNothing);
  });

  testWidgets('hidden amounts', (t) async {
    await pumpDetail(
      t,
      'm4',
      prefs: const AppPrefs(hideAmounts: true),
      purchases: [
        purchaseRow(
          'p1',
          card: 'max',
          category: 'diger',
          note: 'Televizyon',
          total: 600000,
          count: 6,
          date: DateTime(2026, 10, 15),
        ),
      ],
      items: [
        mv(
          'm4',
          kind: 'expense',
          amount: 100000,
          date: DateTime(2026, 11, 25),
          note: 'Televizyon',
          category: 'diger',
          card: 'max',
          purchase: 'p1',
          installmentNo: 2,
        ),
      ],
    );

    expect(find.text('−₺***'), findsOneWidget);
    expect(find.text('Toplam ₺***'), findsOneWidget);
    final digits = RegExp(r'₺\d|\d.*₺');
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      expect(digits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
    }
  });

  testWidgets('values sit at the right edge with short text', (t) async {
    await pumpDetail(
      t,
      'm1',
      size: const Size(600, 844),
      cats: [catRow('a', name: 'A')],
      names: const {'c': 'B'},
      purchases: [
        purchaseRow(
          'p1',
          card: 'c',
          category: 'a',
          note: 'X',
          total: 500,
          count: 2,
          date: DateTime(2026, 11, 1),
        ),
      ],
      items: [
        mv(
          'm1',
          kind: 'expense',
          amount: 250,
          date: DateTime(2026, 11, 25),
          note: 'X',
          category: 'a',
          card: 'c',
          purchase: 'p1',
          installmentNo: 1,
        ),
      ],
    );

    final cards = find.descendant(
      of: find.byKey(const Key('sheet')),
      matching: find.byType(MCard),
    );
    final detailCardRight = t.getTopRight(cards.first).dx;
    expect(t.getTopRight(find.text('A')).dx, closeTo(detailCardRight - 15, 1));
    expect(t.getTopRight(find.text('B')).dx, closeTo(detailCardRight - 15, 1));

    final instCardRight = t.getTopRight(cards.at(1)).dx;
    expect(
      t.getTopRight(find.text('Toplam ₺5')).dx,
      closeTo(instCardRight - 15, 1),
    );
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    await pumpDetail(
      t,
      'm4',
      size: const Size(320, 640),
      textScale: 1.6,
      cats: [catRow('long', name: 'Çok uzun bir kategori adı örneği')],
      names: const {'max': 'Türkiye İş Bankası Maximum Platinum'},
      purchases: [
        purchaseRow(
          'p1',
          card: 'max',
          category: 'long',
          note: 'Çok uzun bir taksitli alışveriş başlığı',
          total: 123456789,
          count: 12,
          date: DateTime(2026, 10, 15),
        ),
      ],
      items: [
        mv(
          'm4',
          kind: 'expense',
          amount: 10288065,
          date: DateTime(2026, 11, 25),
          note: 'Çok uzun bir taksitli alışveriş başlığı',
          category: 'long',
          card: 'max',
          purchase: 'p1',
          installmentNo: 2,
        ),
      ],
    );
    expect(t.takeException(), isNull);

    await t.ensureVisible(find.widgetWithText(MButton, 'Sil'));
    await t.tap(find.widgetWithText(MButton, 'Sil'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('a record on an archived card or account cannot be edited', (
    t,
  ) async {
    for (final record in [
      mv('m1', card: 'archived'),
      mv('m1', account: 'archived'),
      mv('m1', kind: 'transfer', account: 'is', toAccount: 'archived'),
    ]) {
      await t.pumpWidget(const SizedBox());
      await pumpDetail(t, 'm1', items: [record]);

      expect(find.text('Düzenle'), findsNothing);
      expect(find.textContaining('arşivde'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);
    }
  });

  testWidgets('a card payment can be edited in the payment sheet', (t) async {
    await pumpDetail(
      t,
      'm1',
      items: [mv('m1', kind: 'card_payment', account: 'is', card: 'max')],
    );
    expect(find.text('Kart ödemesi'), findsWidgets);
    await t.tap(find.widgetWithText(MButton, 'Düzenle'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Ödemeyi düzenle'), findsWidgets);
    expect(find.text('Nereden ödedin?'), findsOneWidget);
  });

  testWidgets('a debt payment can be edited while its debt is there', (
    t,
  ) async {
    final payment = mv('m1', kind: 'debt_payment', account: 'is', debt: 'ali');
    await pumpDetail(t, 'm1', items: [payment], debts: aliDebts());
    await t.tap(find.widgetWithText(MButton, 'Düzenle'));
    await t.pumpAndSettle();
    expect(find.text('Ali · kalan ₺1.600'), findsOneWidget);
  });

  testWidgets('a removed debt’s payment cannot be edited', (t) async {
    await pumpDetail(
      t,
      'm1',
      items: [mv('m1', kind: 'debt_payment', account: 'is', debt: 'gone')],
    );
    expect(find.text('Düzenle'), findsNothing);
    expect(
      find.text('Bu ödemenin borcu kaldırılmış, bu yüzden düzenlenemez.'),
      findsOneWidget,
    );
    expect(find.text('Sil'), findsOneWidget);
  });
}
