import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/entry_sheet.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/wallet.dart';

void main() {
  final wallet = testWallet(
    accounts: [
      cashAcc(balance: 125000),
      acc('a', name: 'Garanti Vadesiz', balance: 4230000),
    ],
  );

  Future<BuildContext> pump(
    WidgetTester t, {
    AppPrefs prefs = const AppPrefs(),
  }) async {
    t.view.physicalSize = const Size(390, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        const SizedBox.expand(key: Key('page')),
        overrides: [...ledgerOverrides(wallet: wallet, prefs: prefs)],
      ),
    );
    return t.element(find.byKey(const Key('page')));
  }

  testWidgets(
    'prefill opens a new expense with amount, note, category and account',
    (t) async {
      final context = await pump(t);
      EntryDraft? saved;
      showMelfiSheet<void>(
        context,
        entryPage(
          prefill: EntryPrefill(
            amountKurus: 1899900,
            note: 'Çamaşır makinesi',
            categoryId: 'diger',
            payment: const PaymentRef(PaymentKind.account, 'a'),
          ),
          banner: (payment) => Text('banner ${payment?.id}'),
          onSave: (ref, draft) async => saved = draft,
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('banner a'), findsOneWidget);
      expect(find.text('Çamaşır makinesi'), findsOneWidget);
      // Not a Gider/Gelir choice: a purchase is an expense.
      expect(find.text('Gelir'), findsNothing);
      await t.tap(find.widgetWithText(MButton, 'Kaydet · ₺18.999'));
      await t.pumpAndSettle();
      expect(saved!.amountKurus, 1899900);
      expect(saved!.kind, EntryKind.expense);
      expect(saved!.note, 'Çamaşır makinesi');
      expect(saved!.categoryId, 'diger');
      expect(saved!.payment, const PaymentRef(PaymentKind.account, 'a'));
      expect(saved!.installments, 1);
    },
  );

  testWidgets('prefill with hidden amounts keeps the price', (t) async {
    final context = await pump(t, prefs: const AppPrefs(hideAmounts: true));
    EntryDraft? saved;
    showMelfiSheet<void>(
      context,
      entryPage(
        prefill: const EntryPrefill(amountKurus: 340000, note: 'Kış montu'),
        onSave: (ref, draft) async => saved = draft,
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AmountDisplay),
        matching: find.text('₺***'),
      ),
      findsOneWidget,
    );
    await t.tap(find.byType(MButton).last);
    await t.pumpAndSettle();
    expect(saved!.amountKurus, 340000);
  });
}
