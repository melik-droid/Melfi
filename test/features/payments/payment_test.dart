import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/debts/debts_model.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/payments/payment_sheet.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/debts.dart';
import '../../support/focus.dart';
import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/sheet.dart';

void main() {
  late FakeMoves moves;

  Future<void> open(
    WidgetTester t,
    SheetPage page, {
    Wallet? wallet,
    DebtsView? debts,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
    FakeMoves? fake,
  }) {
    moves = fake ?? FakeMoves();
    return pumpSheet(
      t,
      page,
      overrides: ledgerOverrides(
        prefs: prefs,
        wallet: wallet ?? paymentWallet(),
        moves: moves,
        debts: debts ?? aliDebts(),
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

  /// The value beside [label] in the preview box.
  String preview(WidgetTester t, String label) =>
      t.widget<Text>(find.byKey(Key('preview-value-$label'))).data!;

  String amount(WidgetTester t) =>
      t.widget<AmountDisplay>(find.byType(AmountDisplay)).text;

  bool enabled(WidgetTester t, String label) =>
      t.widget<MButton>(find.widgetWithText(MButton, label)).onPressed != null;

  group('card payment', () {
    testWidgets('starts at what is left of the statement', (t) async {
      await open(t, cardPaymentPage('max'));
      expect(find.text('Kart ödemesi'), findsOneWidget);
      expect(find.text('Maximum ••4821 · borç ₺700'), findsOneWidget);
      expect(find.text('Nereden ödedin?'), findsOneWidget);
      expect(amount(t), '₺500');
      expect(preview(t, 'Kalan borç şu olacak'), '₺200');
      expect(preview(t, 'Ekstreden kalacak'), '₺0');
      expect(preview(t, 'Maaş hesabı hesabında kalacak'), '₺9.200');
    });

    testWidgets('saves from the first bank account today, with undo', (
      t,
    ) async {
      await open(t, cardPaymentPage('max'));
      await tapOn(t, find.text('Ödedim'));
      expect(moves.calls, ['add cardPayment is→max 50000 2026-11-30']);
      expect(find.text('₺500 ödeme kaydedildi'), findsOneWidget);
      expect(find.text('Ödedim'), findsNothing);
      await tapOn(t, find.text('Geri al'));
      expect(moves.calls.last, 'remove move:new');
    });

    testWidgets('a preset or typing replaces the start', (t) async {
      await open(t, cardPaymentPage('max'));
      await tapOn(t, find.text('Tüm borç'));
      expect(amount(t), '₺700');
      expect(preview(t, 'Kalan borç şu olacak'), '₺0');
      await keys(t, '900');
      expect(amount(t), '₺900');
      expect(preview(t, 'Fazla ödeme olacak'), '₺200');
      await tapOn(t, find.text('Ekstre kalanı'));
      expect(amount(t), '₺500');
    });

    testWidgets('another account can pay', (t) async {
      await open(t, cardPaymentPage('max'));
      await tapOn(t, find.text('Nakit'));
      expect(preview(t, 'Nakit hesabında kalacak'), '−₺500');
      await tapOn(t, find.text('Ödedim'));
      expect(moves.calls.single, contains('$cashAccountId→max'));
    });

    testWidgets('with nothing owed it starts empty and cannot save', (t) async {
      await open(
        t,
        cardPaymentPage('max'),
        wallet: paymentWallet(debt: 0, paid: 0, statement: null),
      );
      expect(amount(t), '₺0');
      expect(enabled(t, 'Ödedim'), isFalse);
      expect(find.text('Tüm borç'), findsNothing);
      expect(find.text('Ekstre kalanı'), findsNothing);
      expect(find.text('Ekstreden kalacak'), findsNothing);
    });

    testWidgets('editing leaves the old payment out of every figure', (
      t,
    ) async {
      final old = cardPayment(30000, DateTime(2026, 11, 26));
      await open(t, cardPaymentPage('max', editing: old));
      expect(find.text('Ödemeyi düzenle'), findsOneWidget);
      expect(find.text('Maximum ••4821 · borç ₺1.000'), findsOneWidget);
      expect(amount(t), '₺300');
      expect(preview(t, 'Kalan borç şu olacak'), '₺700');
      expect(preview(t, 'Ekstreden kalacak'), '₺500');
      expect(preview(t, 'Maaş hesabı hesabında kalacak'), '₺9.700');
      await tapOn(t, find.text('Ekstre kalanı'));
      expect(amount(t), '₺800');
      await tapOn(t, find.text('Ödedim'));
      expect(
        moves.calls.single,
        'replace move:${old.id} cardPayment is→max 80000 2026-11-26',
      );
      expect(find.text('Değişiklik kaydedildi'), findsOneWidget);
      await tapOn(t, find.text('Geri al'));
      expect(moves.calls.last, 'undoReplace move:${old.id} move:${old.id}');
    });

    testWidgets('a date before the cut leaves the statement alone', (t) async {
      await open(t, cardPaymentPage('max'));
      await tapOn(t, find.bySemanticsLabel('Tarih seç'));
      await tapOn(t, find.text('24'));
      expect(preview(t, 'Ekstreden kalacak'), '₺500');
      expect(preview(t, 'Kalan borç şu olacak'), '₺200');
      await tapOn(t, find.text('Ödedim'));
      expect(moves.calls.single, endsWith('2026-11-24'));
    });

    testWidgets('a double tap saves once', (t) async {
      final gate = Completer<void>();
      final fake = FakeMoves()..delay = () => gate.future;
      await open(t, cardPaymentPage('max'), fake: fake);
      await t.ensureVisible(find.text('Ödedim'));
      await t.tap(find.text('Ödedim'));
      await t.pump();
      await t.tap(find.text('Ödedim'));
      gate.complete();
      await t.pumpAndSettle();
      expect(moves.calls, hasLength(1));
    });

    testWidgets('figures hold still while the sheet saves and leaves', (
      t,
    ) async {
      final gate = Completer<void>();
      final fake = FakeMoves()..delay = () => gate.future;
      await open(t, cardPaymentPage('max'), fake: fake);
      await t.tap(find.text('Ödedim'));
      await t.pump();
      // The saved payment reaches the wallet before the sheet is gone.
      final scope = ProviderScope.containerOf(
        t.element(find.byType(AmountDisplay)),
      );
      scope.updateOverrides(
        ledgerOverrides(
          wallet: paymentWallet(debt: 50000),
          moves: fake,
          debts: aliDebts(),
        ).cast(),
      );
      await t.pump();
      expect(preview(t, 'Kalan borç şu olacak'), '₺200');
      expect(preview(t, 'Maaş hesabı hesabında kalacak'), '₺9.200');
      gate.complete();
      await t.pumpAndSettle();
    });

    testWidgets('hidden amounts show no digit until a key', (t) async {
      await open(
        t,
        cardPaymentPage('max'),
        prefs: const AppPrefs(hideAmounts: true),
      );
      expect(amount(t), '₺***');
      expect(find.textContaining(RegExp(r'₺[0-9]')), findsNothing);
      await tapOn(t, find.text('Tüm borç'));
      expect(amount(t), '₺***');
      await tapOn(t, find.text('Ödedim'));
      expect(moves.calls.single, contains(' 70000 '));
      expect(find.textContaining(RegExp(r'₺[0-9]')), findsNothing);
    });

    testWidgets('hardware keys type the amount', (t) async {
      await open(t, cardPaymentPage('max'));
      await t.sendKeyEvent(LogicalKeyboardKey.digit4);
      await t.sendKeyEvent(LogicalKeyboardKey.digit2);
      await t.pump();
      expect(amount(t), '₺42');
    });

    testWidgets('Ödedim is on screen without scrolling', (t) async {
      await open(t, cardPaymentPage('max'), size: const Size(390, 760));
      expect(
        t.getRect(find.widgetWithText(MButton, 'Ödedim')).bottom,
        lessThanOrEqualTo(760),
      );
    });

    testWidgets('preview values sit at the right edge', (t) async {
      await open(t, cardPaymentPage('max'), size: const Size(600, 900));
      final value = t.getTopRight(
        find.byKey(const Key('preview-value-Kalan borç şu olacak')),
      );
      final box = t.getTopRight(find.byKey(const Key('previewBox')));
      expect(box.dx - value.dx, closeTo(14, 1));
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await open(
        t,
        cardPaymentPage('max'),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('debt payment', () {
    testWidgets('starts empty; Tamamı pays what is left', (t) async {
      await open(t, debtPaymentPage('ali'));
      expect(find.text('Borç ödemesi'), findsOneWidget);
      expect(find.text('Ali · kalan ₺1.500'), findsOneWidget);
      expect(enabled(t, 'Ödedim'), isFalse);
      await tapOn(t, find.text('Tamamı'));
      expect(amount(t), '₺1.500');
      expect(preview(t, 'Kalan borç şu olacak'), '₺0');
      expect(preview(t, 'Maaş hesabı hesabında kalacak'), '₺8.200');
      await tapOn(t, find.text('Ödedim'));
      expect(moves.calls, ['add debtPayment is→ali 150000 2026-11-30']);
      expect(find.text('₺1.500 ödeme kaydedildi'), findsOneWidget);
    });

    testWidgets('more than what is left cannot be paid', (t) async {
      await open(t, debtPaymentPage('ali'));
      await keys(t, '2000');
      expect(find.text('Kalandan fazla olamaz.'), findsOneWidget);
      expect(enabled(t, 'Ödedim'), isFalse);
    });

    testWidgets('editing counts the old payment as still owed', (t) async {
      final old = debtMove('ali', 50000);
      await open(t, debtPaymentPage('ali', editing: old));
      expect(find.text('Ali · kalan ₺2.000'), findsOneWidget);
      expect(amount(t), '₺500');
      expect(preview(t, 'Kalan borç şu olacak'), '₺1.500');
      await tapOn(t, find.text('Ödedim'));
      expect(moves.calls.single, startsWith('replace move:${old.id} '));
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await open(
        t,
        debtPaymentPage('ali'),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  });
  testWidgets('enter saves the card payment', (t) async {
    await open(t, cardPaymentPage('max'));
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(moves.calls, ['add cardPayment is→max 50000 2026-11-30']);
  });
  testWidgets('leaving the window keeps the digits going to the amount', (
    t,
  ) async {
    await open(t, cardPaymentPage('max'));
    await switchAway(t);
    // The ₺500 filled in is rubbed out digit by digit.
    for (var i = 0; i < 3; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    }
    for (final d in ['1', '2', '5']) {
      await t.sendKeyEvent(
        LogicalKeyboardKey(0x30 + int.parse(d)),
        character: d,
      );
    }
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(moves.calls, ['add cardPayment is→max 12500 2026-11-30']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
