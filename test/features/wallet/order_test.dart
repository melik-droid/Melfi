import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/sync/user_edits.dart';
import 'package:melfi/features/savings/savings_model.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/order_sheet.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/edits.dart';
import '../../support/host.dart';
import '../../support/wallet.dart';

void main() {
  late FakeCards cards;
  late FakeWalletSettings settings;

  final wallet = testWallet(
    accounts: [
      cashAcc(),
      acc('bank', name: 'Maaş hesabı'),
    ],
    cards: [
      cardRow('a', name: 'Maximum', debt: 100000, order: 0),
      cardRow('b', name: 'Bonus', last4: '1190', debt: 500000, order: 1),
      cardRow('c', name: 'Axess', last4: null, debt: 300000, order: 2),
    ],
    settings: {defaultPaymentKey: 'card:a'},
  );

  Future<void> pump(
    WidgetTester t, {
    AppPrefs prefs = const AppPrefs(),
    Wallet? value,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    cards = FakeCards();
    settings = FakeWalletSettings();
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => MButton(
            label: 'Aç',
            onPressed: () => showMelfiSheet<void>(context, orderPage()),
          ),
        ),
        textScale: textScale,
        overrides: [
          walletProvider.overrideWithValue(AsyncData(value ?? wallet)),
          userEditsProvider.overrideWithValue(PlainEdits()),
          reservedProvider.overrideWithValue(const {}),
          initialPrefsProvider.overrideWithValue(prefs),
          cardsRepoProvider.overrideWithValue(cards),
          walletSettingsProvider.overrideWithValue(settings),
        ],
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
  }

  testWidgets('shows rows in order with debt and last four', (t) async {
    await pump(t);
    expect(find.text('Kart sırası'), findsOneWidget);
    expect(find.text('₺1.000 borç · ••4821'), findsOneWidget);
    expect(find.text('₺3.000 borç'), findsOneWidget);
    final ys = [
      for (final n in ['Maximum', 'Bonus', 'Axess'])
        t.getTopLeft(find.text(n)).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
  });

  testWidgets('sort segment switches order', (t) async {
    await pump(t);
    await t.tap(find.text('Borca göre'));
    await t.pumpAndSettle();
    expect(settings.calls, ['sort debt']);
  });

  testWidgets('arrow down on a handle moves the card', (t) async {
    await pump(t);
    final handle = find.byKey(const Key('handle-a'));
    t
        .widget<Focus>(
          find.descendant(of: handle, matching: find.byType(Focus)).first,
        )
        .focusNode!
        .requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pump();
    expect(cards.calls, ['reorder b,a,c']);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pump();
    expect(cards.calls, hasLength(1), reason: 'the first card cannot go up');
  });

  testWidgets('star sets the default', (t) async {
    await pump(t);
    expect(
      t.getSemantics(find.bySemanticsLabel('Maximum kartını varsayılan yap')),
      isSemantics(isSelected: true, isButton: true),
    );
    await t.tap(find.bySemanticsLabel('Bonus kartını varsayılan yap'));
    await t.pump();
    expect(settings.calls, ['default card:b']);
  });

  testWidgets('default page lists accounts and cards and sets the choice', (
    t,
  ) async {
    await pump(t);
    expect(find.text('Maximum ••4821 ›'), findsOneWidget);
    await t.tap(find.text('Varsayılan ödeme'));
    await t.pumpAndSettle();
    for (final name in [
      'Nakit',
      'Maaş hesabı',
      'Maximum ••4821',
      'Bonus ••1190',
      'Axess',
    ]) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    await t.tap(find.text('Nakit'));
    await t.pumpAndSettle();
    expect(settings.calls, ['default account:$cashAccountId']);
    expect(find.text('Kart sırası'), findsOneWidget);
  });

  testWidgets('Eklenme sırasına dön calls resetOrder', (t) async {
    await pump(t);
    await t.tap(find.text('Eklenme sırasına dön'));
    await t.pump();
    expect(cards.calls, ['resetOrder']);
  });

  testWidgets('hidden amounts in the order rows', (t) async {
    await pump(t, prefs: const AppPrefs(hideAmounts: true));
    expect(find.text('₺*** borç · ••4821'), findsOneWidget);
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    await pump(t, size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
  });

  testWidgets('the default name sits at the right edge', (t) async {
    await pump(
      t,
      value: testWallet(cards: [cardRow('a', name: 'A')]),
      size: const Size(900, 844),
    );
    final row = find
        .ancestor(
          of: find.text('Varsayılan ödeme'),
          matching: find.byType(Container),
        )
        .first;
    expect(
      t.getTopRight(find.text('Nakit ›')).dx,
      closeTo(t.getTopRight(row).dx - 15, 1),
    );
  });
}
