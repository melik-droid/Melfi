import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/transfer_sheet.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/ledger.dart';
import '../../support/wallet.dart';

void main() {
  late FakeMoves moves;

  Future<void> openSheet(
    WidgetTester t, {
    SheetPage? page,
    String? fromId,
    FakeMoves? fakeMoves,
    Wallet? wallet,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    moves = fakeMoves ?? FakeMoves();
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(prefs: prefs, wallet: wallet, moves: moves),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: ToastHost(child: app!),
          ),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => MButton(
                  label: 'Aç',
                  onPressed: () => page != null
                      ? showMelfiSheet<void>(context, page)
                      : openTransfer(context, fromId: fromId),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
  }

  Finder keypadKey(String key) =>
      find.descendant(of: find.byType(Keypad), matching: find.text(key));

  Future<void> tapKeys(WidgetTester t, List<String> keys) async {
    for (final k in keys) {
      final finder = k == 'del' ? find.bySemanticsLabel('Sil') : keypadKey(k);
      await t.ensureVisible(finder);
      await t.tap(finder);
      await t.pump();
    }
  }

  Finder fromChip(String label) => find.descendant(
    of: find.byKey(const Key('transferFrom')),
    matching: find.bySemanticsLabel(label),
  );

  Finder toChip(String label) => find.descendant(
    of: find.byKey(const Key('transferTo')),
    matching: find.bySemanticsLabel(label),
  );

  bool chipSelected(WidgetTester t, Finder finder) {
    final node = t.getSemantics(finder);
    return node.flagsCollection.isSelected.toBoolOrNull() ?? false;
  }

  Finder aktarButton() => find.widgetWithText(MButton, 'Aktar');

  ProviderContainer container(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(Scaffold)));

  Wallet richWallet({int bankBalance = 1250000, int cashBalance = 45000}) =>
      testWallet(
        accounts: [
          cashAcc(balance: cashBalance),
          acc(
            'is',
            name: 'Maaş hesabı',
            bank: 'İş Bankası',
            balance: bankBalance,
          ),
        ],
      );

  testWidgets('defaults from the first bank account to Nakit', (t) async {
    final w = testWallet(
      accounts: [
        cashAcc(balance: 45000),
        acc('is', name: 'Maaş hesabı', bank: 'İş Bankası', balance: 1250000),
        acc(
          'gr',
          name: 'Yedek hesap',
          bank: 'Garanti',
          balance: 300000,
          created: DateTime(2026, 11, 2, 9),
        ),
      ],
    );
    await openSheet(t, wallet: w);

    expect(find.text('Nereden'), findsOneWidget);
    expect(find.text('Nereye'), findsOneWidget);

    // Every account appears in Nereden; Nereye excludes the selected source.
    expect(fromChip('Maaş hesabı'), findsOneWidget);
    expect(fromChip('Yedek hesap'), findsOneWidget);
    expect(fromChip('Nakit'), findsOneWidget);
    expect(toChip('Maaş hesabı'), findsNothing);
    expect(toChip('Yedek hesap'), findsOneWidget);
    expect(toChip('Nakit'), findsOneWidget);

    expect(chipSelected(t, fromChip('Maaş hesabı')), isTrue);
    expect(chipSelected(t, fromChip('Nakit')), isFalse);
    expect(chipSelected(t, toChip('Nakit')), isTrue);
    expect(chipSelected(t, toChip('Yedek hesap')), isFalse);

    // Hit targets are at least 44 px tall.
    expect(t.getSize(fromChip('Maaş hesabı')).height, greaterThanOrEqualTo(44));
    expect(t.getSize(toChip('Nakit')).height, greaterThanOrEqualTo(44));
  });

  testWidgets('starting from Nakit targets the first other account', (t) async {
    await openSheet(t, wallet: richWallet(), fromId: cashAccountId);
    expect(chipSelected(t, fromChip('Nakit')), isTrue);
    expect(toChip('Nakit'), findsNothing);
    expect(chipSelected(t, toChip('Maaş hesabı')), isTrue);
  });

  testWidgets('choosing the target as source swaps them', (t) async {
    await openSheet(t, wallet: richWallet());
    expect(chipSelected(t, fromChip('Maaş hesabı')), isTrue);
    expect(chipSelected(t, toChip('Nakit')), isTrue);

    await t.tap(fromChip('Nakit'));
    await t.pumpAndSettle();

    expect(chipSelected(t, fromChip('Nakit')), isTrue);
    expect(chipSelected(t, fromChip('Maaş hesabı')), isFalse);
    expect(toChip('Nakit'), findsNothing);
    expect(chipSelected(t, toChip('Maaş hesabı')), isTrue);

    // Swapping back works too.
    await t.tap(fromChip('Maaş hesabı'));
    await t.pumpAndSettle();
    expect(chipSelected(t, fromChip('Maaş hesabı')), isTrue);
    expect(chipSelected(t, toChip('Nakit')), isTrue);
  });

  testWidgets('picking another target updates preview and saved target', (
    t,
  ) async {
    final w = testWallet(
      accounts: [
        cashAcc(balance: 45000),
        acc('is', name: 'Maaş hesabı', bank: 'İş Bankası', balance: 1250000),
        acc(
          'gr',
          name: 'Yedek hesap',
          bank: 'Garanti',
          balance: 300000,
          created: DateTime(2026, 11, 2, 9),
        ),
      ],
    );
    await openSheet(t, wallet: w);
    await t.tap(toChip('Yedek hesap'));
    await t.pumpAndSettle();

    expect(chipSelected(t, toChip('Yedek hesap')), isTrue);
    await tapKeys(t, ['2', '0', '0']);
    expect(find.text('Maaş hesabı şu olacak'), findsOneWidget);
    expect(find.text('₺12.300'), findsOneWidget);
    expect(find.text('Yedek hesap şu olacak'), findsOneWidget);
    expect(find.text('₺3.200'), findsOneWidget);

    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pumpAndSettle();
    expect(moves.calls, ['add transfer is→gr 20000 2026-11-30']);
  });

  testWidgets('rows show both balances after the transfer', (t) async {
    await openSheet(t, wallet: richWallet());

    expect(find.text('Maaş hesabı şu olacak'), findsOneWidget);
    expect(find.text('₺12.500'), findsOneWidget);
    expect(find.text('Nakit şu olacak'), findsOneWidget);
    expect(find.text('₺450'), findsOneWidget);

    await tapKeys(t, ['5', '0', '0']);

    expect(find.text('Maaş hesabı şu olacak'), findsOneWidget);
    expect(find.text('₺12.000'), findsOneWidget);
    expect(find.text('Nakit şu olacak'), findsOneWidget);
    expect(find.text('₺950'), findsOneWidget);
  });

  testWidgets('Aktar saves and offers undo', (t) async {
    await openSheet(t, wallet: richWallet());
    await tapKeys(t, ['5', '0', '0']);
    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pumpAndSettle();

    expect(moves.calls, ['add transfer is→$cashAccountId 50000 2026-11-30']);
    expect(find.text('Nereden'), findsNothing);

    final toast = container(t).read(toastProvider);
    expect(toast?.message, '₺500 aktarıldı');
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(moves.calls.last, 'remove move:new');
  });

  testWidgets('Aktar is disabled without an amount', (t) async {
    await openSheet(t, wallet: richWallet());
    final btn = t.widget<MButton>(aktarButton());
    expect(btn.onPressed, isNull);

    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton(), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(moves.calls, isEmpty);
    expect(find.text('Nereden'), findsOneWidget);
  });

  testWidgets('double tap saves once', (t) async {
    final gate = Completer<void>();
    final fake = FakeMoves()..delay = () => gate.future;
    await openSheet(t, wallet: richWallet(), fakeMoves: fake);
    await tapKeys(t, ['5', '0', '0']);

    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pump();
    await t.tap(aktarButton(), warnIfMissed: false);
    await t.pump();

    gate.complete();
    await t.pumpAndSettle();

    expect(fake.calls.where((c) => c.startsWith('add ')), hasLength(1));
  });

  testWidgets('closing during a slow save still shows toast and undo', (
    t,
  ) async {
    final gate = Completer<void>();
    final fake = FakeMoves()..delay = () => gate.future;
    await openSheet(t, wallet: richWallet(), fakeMoves: fake);
    await tapKeys(t, ['5', '0', '0']);

    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pump();

    // Dismiss the sheet while the write is still in flight.
    await t.tapAt(const Offset(195, 20));
    await t.pumpAndSettle();
    expect(find.text('Nereden'), findsNothing);

    gate.complete();
    await t.pumpAndSettle();

    expect(t.takeException(), isNull);
    expect(container(t).read(toastProvider)?.message, '₺500 aktarıldı');
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(fake.calls.last, 'remove move:new');
  });

  testWidgets('failed save keeps sheet open and re-enables Aktar', (t) async {
    final fake = FakeMoves()..delay = () => Future<void>.error(StateError('x'));
    await openSheet(t, wallet: richWallet(), fakeMoves: fake);
    await tapKeys(t, ['5', '0', '0']);

    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pumpAndSettle();

    expect(find.text('Nereden'), findsOneWidget);
    expect(t.widget<MButton>(aktarButton()).onPressed, isNotNull);
    expect(container(t).read(toastProvider)?.message, 'Kaydedilemedi.');
  });

  testWidgets('an edit starts filled and replaces', (t) async {
    // Existing transfer of ₺500 from is -> Nakit on 2026-11-20 is already
    // reflected in the current wallet balances (12.000 and 950).
    final editing = mv(
      't1',
      kind: 'transfer',
      amount: 50000,
      date: DateTime(2026, 11, 20),
      account: 'is',
      toAccount: cashAccountId,
    );
    await openSheet(
      t,
      wallet: richWallet(bankBalance: 1200000, cashBalance: 95000),
      page: transferPage(editing: editing),
    );

    expect(find.text('Aktarımı düzenle'), findsOneWidget);
    expect(find.text('₺500'), findsOneWidget);
    // Rows take back the old ₺500 first, so applying ₺500 keeps 12.000 / 950.
    expect(find.text('₺12.000'), findsOneWidget);
    expect(find.text('₺950'), findsOneWidget);

    // Change amount from 500 to 800 → 12.500 - 800 = 11.700, 450 + 800 = 1.250.
    await tapKeys(t, ['del', 'del', 'del', '8', '0', '0']);
    expect(find.text('₺11.700'), findsOneWidget);
    expect(find.text('₺1.250'), findsOneWidget);

    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pumpAndSettle();

    expect(moves.calls, [
      'replace move:t1 transfer is→$cashAccountId 80000 2026-11-20',
    ]);
    expect(container(t).read(toastProvider)?.message, 'Değişiklik kaydedildi');
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(moves.calls.last, 'undoReplace move:new move:t1');
  });

  testWidgets('hidden amounts in the rows', (t) async {
    await openSheet(
      t,
      wallet: richWallet(),
      prefs: const AppPrefs(hideAmounts: true),
    );

    expect(find.text('₺•••'), findsNWidgets(2));
    expect(find.text('₺12.500'), findsNothing);
    expect(find.text('₺450'), findsNothing);

    await tapKeys(t, ['5', '0', '0']);
    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pumpAndSettle();

    expect(container(t).read(toastProvider)?.message, '₺••• aktarıldı');
  });

  testWidgets('hidden amounts when editing hide digits until typed', (t) async {
    final editing = mv(
      't1',
      kind: 'transfer',
      amount: 50000,
      date: DateTime(2026, 11, 20),
      account: 'is',
      toAccount: cashAccountId,
    );
    await openSheet(
      t,
      wallet: richWallet(bankBalance: 1200000, cashBalance: 95000),
      prefs: const AppPrefs(hideAmounts: true),
      page: transferPage(editing: editing),
    );

    final digits = RegExp(r'₺\d|\d.*₺');
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      expect(digits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
    }
    // Display + 2 rows all show ₺•••.
    expect(find.text('₺•••'), findsNWidgets(3));

    // Saving untouched keeps the original amount.
    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pumpAndSettle();
    expect(moves.calls, [
      'replace move:t1 transfer is→$cashAccountId 50000 2026-11-20',
    ]);
  });

  testWidgets('hidden edit starts fresh once the user types', (t) async {
    final editing = mv(
      't1',
      kind: 'transfer',
      amount: 50000,
      date: DateTime(2026, 11, 20),
      account: 'is',
      toAccount: cashAccountId,
    );
    await openSheet(
      t,
      wallet: richWallet(bankBalance: 1200000, cashBalance: 95000),
      prefs: const AppPrefs(hideAmounts: true),
      page: transferPage(editing: editing),
    );

    await tapKeys(t, ['7', '5']);
    expect(find.text('₺75'), findsOneWidget);
    // Rows stay hidden even after typing.
    expect(find.text('₺•••'), findsNWidgets(2));

    await t.ensureVisible(aktarButton());
    await t.tap(aktarButton());
    await t.pumpAndSettle();
    expect(moves.calls, [
      'replace move:t1 transfer is→$cashAccountId 7500 2026-11-20',
    ]);
  });

  testWidgets('row values sit at the right edge with short text', (t) async {
    final w = testWallet(
      accounts: [
        cashAcc(balance: 500),
        acc('a', name: 'A', balance: 500),
      ],
    );
    await openSheet(t, wallet: w, size: const Size(600, 900));

    final panelRight = t
        .getTopRight(find.byKey(const Key('transferPreview')))
        .dx;
    final values = find.descendant(
      of: find.byKey(const Key('transferPreview')),
      matching: find.text('₺5'),
    );
    expect(values, findsNWidgets(2));
    expect(t.getTopRight(values.first).dx, closeTo(panelRight - 14, 1));
    expect(t.getTopRight(values.last).dx, closeTo(panelRight - 14, 1));
  });

  testWidgets('hardware keys type into the keypad', (t) async {
    await openSheet(t, wallet: richWallet());
    await t.sendKeyEvent(LogicalKeyboardKey.digit2);
    await t.sendKeyEvent(LogicalKeyboardKey.digit5);
    await t.sendKeyEvent(LogicalKeyboardKey.comma);
    await t.sendKeyEvent(LogicalKeyboardKey.digit5);
    await t.pump();
    expect(find.text('₺25,5'), findsOneWidget);

    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await t.pump();
    expect(find.text('₺25,'), findsOneWidget);

    await simulateKeyDownEvent(LogicalKeyboardKey.digit4, character: r'$');
    await simulateKeyUpEvent(LogicalKeyboardKey.digit4);
    await t.pump();
    expect(find.text('₺25,'), findsOneWidget);
  });

  group('mapHardwareKeypadKey', () {
    KeyDownEvent key(
      LogicalKeyboardKey logicalKey, {
      PhysicalKeyboardKey physicalKey = PhysicalKeyboardKey.digit4,
      String? character,
    }) => KeyDownEvent(
      physicalKey: physicalKey,
      logicalKey: logicalKey,
      character: character,
      timeStamp: Duration.zero,
    );

    test('uses event.character first so shifted keys do not type digits', () {
      // Shift+4 produces '$' (US) or '+' (TR) with digit4 as logicalKey.
      expect(
        mapHardwareKeypadKey(key(LogicalKeyboardKey.digit4, character: r'$')),
        isNull,
      );
      expect(
        mapHardwareKeypadKey(key(LogicalKeyboardKey.digit4, character: '+')),
        isNull,
      );
      // Shifted comma/period must not map to ','.
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.comma,
            physicalKey: PhysicalKeyboardKey.comma,
            character: '<',
          ),
        ),
        isNull,
      );
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.period,
            physicalKey: PhysicalKeyboardKey.period,
            character: ':',
          ),
        ),
        isNull,
      );
      // Printable digits and decimal separators map via character.
      expect(
        mapHardwareKeypadKey(key(LogicalKeyboardKey.digit4, character: '4')),
        '4',
      );
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.period,
            physicalKey: PhysicalKeyboardKey.period,
            character: '.',
          ),
        ),
        ',',
      );
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.comma,
            physicalKey: PhysicalKeyboardKey.comma,
            character: ',',
          ),
        ),
        ',',
      );
    });

    test('falls back to logicalKey maps only when event.character is null', () {
      expect(mapHardwareKeypadKey(key(LogicalKeyboardKey.digit4)), '4');
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.numpad7,
            physicalKey: PhysicalKeyboardKey.numpad7,
          ),
        ),
        '7',
      );
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.numpadDecimal,
            physicalKey: PhysicalKeyboardKey.numpadDecimal,
          ),
        ),
        ',',
      );
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.numpadComma,
            physicalKey: PhysicalKeyboardKey.numpadComma,
          ),
        ),
        ',',
      );
      expect(
        mapHardwareKeypadKey(
          key(LogicalKeyboardKey.comma, physicalKey: PhysicalKeyboardKey.comma),
        ),
        ',',
      );
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.period,
            physicalKey: PhysicalKeyboardKey.period,
          ),
        ),
        ',',
      );
      expect(
        mapHardwareKeypadKey(
          key(LogicalKeyboardKey.keyA, physicalKey: PhysicalKeyboardKey.keyA),
        ),
        isNull,
      );
    });

    test('maps backspace to del', () {
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.backspace,
            physicalKey: PhysicalKeyboardKey.backspace,
          ),
        ),
        'del',
      );
      expect(
        mapHardwareKeypadKey(
          key(
            LogicalKeyboardKey.backspace,
            physicalKey: PhysicalKeyboardKey.backspace,
            character: '\b',
          ),
        ),
        'del',
      );
    });
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    final long = 'Türkiye Cumhuriyeti Ziraat Bankası A.Ş.';
    final w = testWallet(
      accounts: [
        cashAcc(balance: 123456789),
        acc('a', name: long, balance: 987654321),
        acc('b', name: 'Yedek hesap', balance: -250000),
      ],
    );
    await openSheet(t, wallet: w, size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
  });

  testWidgets('preview ignores a transfer older than the opening balance', (
    t,
  ) async {
    // Both balances were set on 1 Nov, after this October transfer, so
    // editing it changes neither of them.
    await openSheet(
      t,
      page: transferPage(
        editing: mv(
          't1',
          kind: 'transfer',
          account: 'is',
          toAccount: cashAccountId,
          amount: 50000,
          date: DateTime(2026, 10, 5),
          created: DateTime(2026, 10, 5, 12),
        ),
      ),
      wallet: testWallet(
        accounts: [
          acc('is', name: 'Maaş hesabı', balance: 100000),
          cashAcc(balance: 20000),
        ],
      ),
    );
    await tapKeys(t, ['del', 'del', 'del', '9', '0', '0']);

    final preview = find.byKey(const Key('transferPreview'));
    expect(
      find.descendant(of: preview, matching: find.text('₺1.000')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: preview, matching: find.text('₺200')),
      findsOneWidget,
    );
  });
  testWidgets('enter saves the transfer', (t) async {
    await openSheet(t, wallet: richWallet());
    await tapKeys(t, ['5', '0', '0']);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(moves.calls, ['add transfer is→$cashAccountId 50000 2026-11-30']);
  });
}
