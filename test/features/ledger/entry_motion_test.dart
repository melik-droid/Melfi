import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/calendar.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/entry_sheet.dart';
import 'package:melfi/features/payments/payment_sheet.dart';
import 'package:melfi/features/recurring/rule_form.dart';

import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/sheet.dart';
import '../../support/wallet.dart';

void main() {
  late FakeMoves moves;

  Future<void> open(WidgetTester t, {SheetPage? page, bool card = true}) async {
    moves = FakeMoves();
    await pumpSheet(
      t,
      page ?? entryPage(),
      overrides: ledgerOverrides(
        moves: moves,
        wallet: testWallet(
          cards: [cardRow('max', name: 'Maximum')],
          settings: card ? {'default_payment': 'card:max'} : const {},
        ),
        debts: aliDebts(),
      ),
    );
  }

  final calendar = find.byType(MonthCalendar);
  final keypad = find.byType(Keypad);
  final installments = find.byType(InstallmentPicker);

  double height(WidgetTester t) =>
      t.getSize(find.byKey(const Key('sheet'))).height;

  Future<void> toggle(WidgetTester t, [int ms = 0]) async {
    await t.tap(find.byType(DateButton).first);
    await t.pump();
    if (ms > 0) await t.pump(Duration(milliseconds: ms));
  }

  Future<void> type(WidgetTester t, String digits) async {
    for (final d in digits.split('')) {
      await t.sendKeyEvent(
        LogicalKeyboardKey(0x30 + int.parse(d)),
        character: d,
      );
    }
  }

  testWidgets('calendar opens over time and the rest closes', (t) async {
    await open(t);
    await toggle(t, 120);
    expect(calendar, findsOneWidget);
    expect(keypad, findsOneWidget);
    await t.pumpAndSettle();
    expect(calendar, findsOneWidget);
    expect(keypad, findsNothing);
    expect(installments, findsNothing);
  });

  testWidgets('picking a day brings the keypad back', (t) async {
    await open(t);
    final before = height(t);
    await toggle(t);
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: calendar, matching: find.text('12')));
    await t.pumpAndSettle();
    expect(calendar, findsNothing);
    expect(keypad, findsOneWidget);
    expect(installments, findsOneWidget);
    expect(height(t), before);
  });

  testWidgets('installments close when cash is picked', (t) async {
    await open(t);
    final open_ = height(t);
    await t.ensureVisible(find.text('Nakit'));
    await t.tap(find.text('Nakit'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    expect(installments, findsOneWidget);
    expect(height(t), lessThanOrEqualTo(open_));
    await t.pumpAndSettle();
    expect(installments, findsNothing);
  });

  testWidgets('a closing keypad takes no taps', (t) async {
    await open(t);
    await toggle(t, 60);
    expect(
      find.descendant(of: keypad, matching: find.text('5')).hitTestable(),
      findsNothing,
    );
    await t.pumpAndSettle();
  });

  testWidgets('typing during the transition counts', (t) async {
    await open(t);
    await toggle(t, 60);
    await type(t, '45');
    await toggle(t, 60);
    await type(t, '0');
    await t.pumpAndSettle();
    expect(find.text('Kaydet · ₺450'), findsOneWidget);
  });

  testWidgets('toggling twice fast ends closed once', (t) async {
    await open(t);
    await toggle(t, 60);
    await toggle(t, 60);
    await t.pumpAndSettle();
    expect(calendar, findsNothing);
    expect(keypad, findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('payment calendar opens over time', (t) async {
    await open(t, page: cardPaymentPage('max'));
    await toggle(t, 120);
    expect(calendar, findsOneWidget);
    expect(keypad, findsOneWidget);
    await t.pumpAndSettle();
    expect(keypad, findsNothing);
    await toggle(t, 120);
    expect(calendar, findsOneWidget);
    expect(keypad, findsOneWidget);
    await t.pumpAndSettle();
    expect(calendar, findsNothing);
  });

  testWidgets('rule calendar opens over time', (t) async {
    await open(t, page: ruleFormPage());
    await t.ensureVisible(find.text('Özel'));
    await t.tap(find.text('Özel'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byType(DateButton).first);
    await t.pumpAndSettle();
    await toggle(t, 120);
    expect(calendar, findsOneWidget);
    final part = t.getSize(
      find.ancestor(of: calendar, matching: find.byType(ClipRect)).first,
    );
    await t.pumpAndSettle();
    expect(t.getSize(calendar).height, greaterThan(part.height));
  });

  testWidgets('reduced motion is instant', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(t);
    await toggle(t);
    await t.pump();
    expect(calendar, findsOneWidget);
    expect(keypad, findsNothing);
  });
}
