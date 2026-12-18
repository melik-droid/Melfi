import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/savings/buy.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/savings.dart';
import '../../support/wallet.dart';

void main() {
  late FakeSavings repo;

  final wallet = testWallet(
    accounts: [
      cashAcc(balance: 125000),
      acc('a', name: 'Garanti Vadesiz', balance: 4230000),
      acc('b', name: 'Enpara Birikim', balance: 2000000),
    ],
    cards: [cardRow('k', name: 'Bonus')],
  );

  Future<BuildContext> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = FakeSavings();
    await t.pumpWidget(
      host(
        const SizedBox.expand(key: Key('page')),
        overrides: [
          ...ledgerOverrides(wallet: wallet, savings: sampleSavings()),
          savingsRepoProvider.overrideWithValue(repo),
        ],
      ),
    );
    return t.element(find.byKey(const Key('page')));
  }

  String? toast(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byKey(const Key('page'))))
          .read(toastProvider)
          ?.message;

  testWidgets('buy from account shows the account banner', (t) async {
    final context = await pump(t);
    openBuy(context, 'camasir');
    await t.pumpAndSettle();
    expect(
      find.text('₺6.000 ayrılmış para bu gidere sayılacak.'),
      findsOneWidget,
    );
    expect(find.text('Çamaşır makinesi'), findsOneWidget);
  });

  testWidgets('switching to a card shows the card banner', (t) async {
    final context = await pump(t);
    openBuy(context, 'camasir');
    await t.pumpAndSettle();
    await t.tap(find.text('Bonus'));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Ayrılan ₺6.000 serbest kalır ve hesaplarında durur. '
        'Kart borcunu ödemek için kullanabilirsin.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('no banner when nothing is set aside', (t) async {
    final context = await pump(t);
    openBuy(context, 'kulaklik');
    await t.pumpAndSettle();
    expect(find.textContaining('ayrılmış para'), findsNothing);
  });

  testWidgets('saving marks the item bought, and undo brings it back', (
    t,
  ) async {
    final context = await pump(t);
    openBuy(context, 'camasir');
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(MButton, 'Kaydet · ₺18.999'));
    await t.pumpAndSettle();
    expect(repo.calls, [
      'buy camasir|1899900|Çamaşır makinesi|diger|account:a|1',
    ]);
    expect(toast(t), 'Gider kaydedildi. Çamaşır makinesi alındı bölümünde.');
    ProviderScope.containerOf(t.element(find.byKey(const Key('page'))))
        .read(toastProvider.notifier)
        .undo();
    await t.pump();
    expect(repo.calls.last, 'undoBuy camasir');
  });

  testWidgets('edited price is stored as boughtKurus', (t) async {
    final context = await pump(t);
    openBuy(context, 'mont');
    await t.pumpAndSettle();
    // 3.400 becomes 3.200: delete the last digits and type new ones.
    for (var i = 0; i < 4; i++) {
      await t.tap(find.bySemanticsLabel('Sil'));
      await t.pump();
    }
    for (final k in ['3', '2', '0', '0']) {
      await t.tap(find.text(k).last);
      await t.pump();
    }
    await t.tap(find.widgetWithText(MButton, 'Kaydet · ₺3.200'));
    await t.pumpAndSettle();
    expect(repo.calls.single, startsWith('buy mont|320000|Kış montu|'));
  });
}
