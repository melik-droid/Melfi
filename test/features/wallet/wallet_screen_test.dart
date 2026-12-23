import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:melfi/data/sync/user_edits.dart';
import 'package:melfi/features/savings/savings_model.dart';
import 'package:melfi/features/wallet/card_stack.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/wallet_model.dart';
import 'package:melfi/features/wallet/wallet_screen.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../../support/edits.dart';
import '../../support/ledger.dart';
import '../../support/wallet.dart';

void main() {
  final wallet = testWallet(
    accounts: [
      cashAcc(balance: 45000),
      acc('a', name: 'Maaş hesabı'),
    ],
    cards: [
      cardRow('max', name: 'Maximum'),
      cardRow('bonus', name: 'Bonus', order: 1),
    ],
  );

  Future<void> pump(
    WidgetTester t, {
    AsyncValue<Wallet>? value,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          walletProvider.overrideWithValue(value ?? AsyncData(wallet)),
          userEditsProvider.overrideWithValue(PlainEdits()),
          reservedProvider.overrideWithValue(const {}),
          initialPrefsProvider.overrideWithValue(const AppPrefs()),
          cardsRepoProvider.overrideWithValue(FakeCards()),
          accountsRepoProvider.overrideWithValue(FakeAccounts()),
          movesRepoProvider.overrideWithValue(FakeMoves()),
          categoriesRepoProvider.overrideWithValue(FakeCategories()),
          walletSettingsProvider.overrideWithValue(FakeWalletSettings()),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 30, 10)),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(body: WalletScreen()),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  /// The opacity the intro gives the widget under [f]; 1 at rest.
  double introOpacity(WidgetTester t, Finder f) {
    final intro = find.ancestor(
      of: f,
      matching: find.byWidgetPredicate(
        // The intro: fade, rise, then scale; the part cross-fade has no
        // scale.
        (w) =>
            w is Opacity &&
            w.child is Transform &&
            (w.child! as Transform).child is Transform,
      ),
    );
    return intro.evaluate().isEmpty
        ? 1
        : t.widget<Opacity>(intro.first).opacity;
  }

  testWidgets('the stack enters first, then the open card', (t) async {
    await pump(t);
    final container = ProviderScope.containerOf(
      t.element(find.byType(WalletScreen)),
    );
    container.read(walletViewProvider.notifier).select('max');
    await t.pumpAndSettle();
    final stack = t.widget<Enter>(
      find.ancestor(of: find.byType(CardStack), matching: find.byType(Enter)),
    );
    final tray = t.widget<Enter>(
      find.descendant(
        of: find.byKey(const Key('cardTray')),
        matching: find.byType(Enter),
      ),
    );
    expect(stack.order, lessThan(tray.order));
  });

  testWidgets('switching parts does not replay the intro', (t) async {
    await pump(t);
    await t.tap(find.text('Hesaplar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(introOpacity(t, find.byKey(const Key('accountsTray'))), 1);
    await t.pumpAndSettle();
  });

  testWidgets('segments switch between cards and accounts', (t) async {
    await pump(t);
    expect(find.text('Toplam borç'), findsOneWidget);
    expect(find.text('Toplam bakiye'), findsNothing);
    await t.tap(find.text('Hesaplar'));
    await t.pumpAndSettle();
    expect(find.text('Toplam bakiye'), findsOneWidget);
    expect(find.text('Maaş hesabı'), findsOneWidget);
    expect(find.text('Toplam borç'), findsNothing);
  });

  testWidgets('header actions follow the segment and the selection', (t) async {
    await pump(t);
    expect(find.bySemanticsLabel('Kart ekle'), findsOneWidget);
    expect(find.text('Sırala'), findsOneWidget);
    await t.tap(find.text('Sırala'));
    await t.pumpAndSettle();
    expect(find.text('Kart sırası'), findsOneWidget);
    await t.tapAt(const Offset(195, 20));
    await t.pumpAndSettle();

    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(find.text('Tüm kartlar'), findsOneWidget);
    expect(find.text('Sırala'), findsNothing);
    expect(find.text('Hesaplar'), findsNothing);
    await t.tap(find.text('Tüm kartlar'));
    await t.pumpAndSettle();
    expect(find.text('Hesaplar'), findsOneWidget);

    await t.tap(find.text('Hesaplar'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Hesap ekle'), findsOneWidget);
    expect(find.bySemanticsLabel('Kart ekle'), findsNothing);
    await t.tap(find.bySemanticsLabel('Hesap ekle'));
    await t.pumpAndSettle();
    expect(find.text('Yeni hesap'), findsOneWidget);
  });

  testWidgets('no sort button without cards', (t) async {
    await pump(t, value: AsyncData(testWallet()));
    expect(find.text('Sırala'), findsNothing);
    expect(find.text('Henüz kart eklemedin.'), findsOneWidget);
  });

  testWidgets('an error says so', (t) async {
    await pump(t, value: AsyncError(StateError('x'), StackTrace.empty));
    expect(find.text('Cüzdan açılamadı.'), findsOneWidget);
  });

  testWidgets('the wallet view provider drives the part and the selection', (
    t,
  ) async {
    await pump(t);
    final container = ProviderScope.containerOf(
      t.element(find.byType(WalletScreen)),
    );
    final view = container.read(walletViewProvider.notifier);
    expect(container.read(walletViewProvider).part, WalletPart.cards);
    expect(container.read(walletViewProvider).selectedCardId, isNull);

    view.showAccounts();
    await t.pumpAndSettle();
    expect(find.text('Toplam bakiye'), findsOneWidget);
    expect(find.text('Toplam borç'), findsNothing);

    view.showCard('bonus');
    await t.pumpAndSettle();
    expect(container.read(walletViewProvider).part, WalletPart.cards);
    expect(find.text('Tüm kartlar'), findsOneWidget);
    expect(find.text('Toplam bakiye'), findsNothing);

    await t.tap(find.text('Tüm kartlar'));
    await t.pumpAndSettle();
    expect(container.read(walletViewProvider).selectedCardId, isNull);
    expect(find.text('Toplam borç'), findsOneWidget);

    // Picking a card on screen is the same state.
    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(container.read(walletViewProvider).selectedCardId, 'max');

    // A selection is dropped when the part changes to accounts.
    view.showPart(WalletPart.accounts);
    expect(container.read(walletViewProvider).selectedCardId, isNull);
    await t.pumpAndSettle();
    expect(find.text('Toplam bakiye'), findsOneWidget);

    await t.tap(find.text('Kartlar'));
    await t.pumpAndSettle();
    expect(container.read(walletViewProvider).part, WalletPart.cards);
    expect(find.text('Toplam borç'), findsOneWidget);
  });

  testWidgets('a card archived while selected is no longer shown selected', (
    t,
  ) async {
    await pump(t);
    final container = ProviderScope.containerOf(
      t.element(find.byType(WalletScreen)),
    );
    container.read(walletViewProvider.notifier).showCard('gone');
    await t.pumpAndSettle();
    expect(find.text('Tüm kartlar'), findsNothing);
    expect(find.text('Toplam borç'), findsOneWidget);
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    await pump(t, size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.text('Tüm kartlar'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: 'after Tüm kartlar');
    await t.tap(find.text('Hesaplar'));
    await t.pump();
    expect(t.takeException(), isNull, reason: 'first frame');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
