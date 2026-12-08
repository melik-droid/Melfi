import 'package:flutter/services.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/payments/statement_sheet.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/sheet.dart';

void main() {
  late FakeStatements statements;

  Future<void> open(
    WidgetTester t, {
    Wallet? wallet,
    AppPrefs prefs = const AppPrefs(),
    FakeStatements? fake,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) {
    statements = fake ?? FakeStatements();
    return pumpSheet(
      t,
      statementPage('max'),
      overrides: ledgerOverrides(
        prefs: prefs,
        wallet: wallet ?? paymentWallet(statement: null),
        statements: statements,
      ),
      size: size,
      textScale: textScale,
    );
  }

  Future<void> keys(WidgetTester t, String digits) async {
    for (final d in digits.split('')) {
      await tapOn(
        t,
        find.descendant(of: find.byType(Keypad), matching: find.text(d)),
      );
    }
  }

  String preview(WidgetTester t, String label) =>
      t.widget<Text>(find.byKey(Key('preview-value-$label'))).data!;

  String amount(WidgetTester t) =>
      t.widget<AmountDisplay>(find.byType(AmountDisplay)).text;

  bool enabled(WidgetTester t) =>
      t
          .widget<MButton>(find.widgetWithText(MButton, 'Ekstreyi kaydet'))
          .onPressed !=
      null;

  testWidgets('asks for the amount of the last cut', (t) async {
    await open(t);
    expect(find.text('Ekstre tutarı'), findsOneWidget);
    expect(
      find.text('Maximum ••4821 · 25 Kas kesimli ekstrede yazan tutar'),
      findsOneWidget,
    );
    expect(preview(t, 'Son ödeme'), '5 Ara · 5 gün sonra');
    expect(preview(t, 'Bu kesimden sonra ödenen'), '₺300');
    expect(preview(t, 'Ödenecek kalan'), '₺0');
    expect(enabled(t), isFalse);

    await keys(t, '800');
    expect(preview(t, 'Ödenecek kalan'), '₺500');
    await tapOn(t, find.text('Ekstreyi kaydet'));
    expect(statements.calls, ['save max 2026-11-25 80000']);
    expect(find.text('Maximum ekstresi kaydedildi'), findsOneWidget);
    expect(find.text('Ekstreyi kaydet'), findsNothing);
    await tapOn(t, find.text('Geri al'));
    expect(statements.calls.last, 'undoSave max 2026-11-25 null');
  });

  testWidgets('zero can be saved', (t) async {
    await open(t);
    await keys(t, '0');
    expect(enabled(t), isTrue);
    await tapOn(t, find.text('Ekstreyi kaydet'));
    expect(statements.calls, ['save max 2026-11-25 0']);
  });

  testWidgets('a saved amount is shown and can be corrected', (t) async {
    final fake = FakeStatements(previous: statementRow(80000));
    await open(t, wallet: paymentWallet(), fake: fake);
    expect(amount(t), '₺800');
    expect(enabled(t), isTrue);
    await tapOn(t, find.text('Borcun tamamı'));
    expect(amount(t), '₺700');
    await tapOn(t, find.text('Ekstreyi kaydet'));
    await tapOn(t, find.text('Geri al'));
    expect(statements.calls, [
      'save max 2026-11-25 70000',
      'undoSave max 2026-11-25 80000',
    ]);
  });

  testWidgets('a double tap saves once', (t) async {
    final gate = Completer<void>();
    final fake = FakeStatements()..delay = () => gate.future;
    await open(t, wallet: paymentWallet(), fake: fake);
    await t.ensureVisible(find.text('Ekstreyi kaydet'));
    await t.tap(find.text('Ekstreyi kaydet'));
    await t.pump();
    await t.tap(find.text('Ekstreyi kaydet'));
    gate.complete();
    await t.pumpAndSettle();
    expect(statements.calls, hasLength(1));
  });

  testWidgets('hidden amounts show no digit', (t) async {
    await open(
      t,
      wallet: paymentWallet(),
      prefs: const AppPrefs(hideAmounts: true),
    );
    expect(amount(t), '₺***');
    expect(find.textContaining(RegExp(r'₺[0-9]')), findsNothing);
    await tapOn(t, find.text('Ekstreyi kaydet'));
    expect(statements.calls, ['save max 2026-11-25 80000']);
  });

  testWidgets('no overflow on a small screen with large text', (t) async {
    await open(t, size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
  });
  testWidgets('enter saves the statement', (t) async {
    await open(t);
    await keys(t, '800');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(statements.calls, ['save max 2026-11-25 80000']);
  });
}
