import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';

import '../../support/ledger.dart';
import '../../support/wallet.dart';
import '../../support/web.dart';

void main() {
  const dialog = Key('quickAdd');
  const preview = Key('quickPreview');
  late FakeMoves moves;
  final cash = 'account:$cashAccountId';

  Future<void> open(
    WidgetTester t, {
    AppPrefs prefs = const AppPrefs(),
    Map<String, String> settings = const {},
    Size size = const Size(1280, 800),
    double textScale = 1,
  }) async {
    moves = FakeMoves();
    await pumpWebApp(
      t,
      prefs: prefs,
      size: size,
      textScale: textScale,
      moves: moves,
      wallet: testWallet(
        cards: [cardRow('max', name: 'Maximum')],
        settings: settings,
      ),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.keyN, character: 'n');
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String text) async {
    await t.enterText(
      find.descendant(of: find.byKey(dialog), matching: find.byType(TextField)),
      text,
    );
    await t.pumpAndSettle();
  }

  Future<void> enter(WidgetTester t) async {
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
  }

  testWidgets('N opens it with the field focused', (t) async {
    await open(t);
    expect(find.byKey(dialog), findsOneWidget);
    await type(t, '450 migros');
    expect(find.byKey(preview), findsOneWidget);
  });

  testWidgets('a line saves, shows chips and Geri al', (t) async {
    await open(t);
    await type(t, '450 migros maximum');
    for (final tag in ['₺450', 'Migros', 'Market', 'Maximum']) {
      expect(
        find.descendant(of: find.byKey(preview), matching: find.text(tag)),
        findsOneWidget,
        reason: tag,
      );
    }
    await enter(t);
    expect(moves.calls, [
      'add expense 45000 2026-11-30 Migros market card:max 1',
    ]);
    expect(find.byKey(dialog), findsNothing);
    expect(find.text('Gider kaydedildi · ₺450'), findsOneWidget);
    expect(find.text('Geri al'), findsOneWidget);
  });

  testWidgets('the Ekle button saves too', (t) async {
    await open(t);
    await type(t, '450 migros');
    await t.tap(find.text('Ekle'));
    await t.pumpAndSettle();
    expect(moves.calls, hasLength(1));
    expect(find.byKey(dialog), findsNothing);
  });

  testWidgets('undo removes it', (t) async {
    await open(t);
    await type(t, '450 migros');
    await enter(t);
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(moves.calls.last, startsWith('remove '));
  });

  testWidgets('dün writes yesterday', (t) async {
    await open(t);
    await type(t, '95 kahve dün');
    expect(
      find.descendant(of: find.byKey(preview), matching: find.text('Dün')),
      findsOneWidget,
    );
    await enter(t);
    expect(moves.calls, ['add expense 9500 2026-11-29 Kahve yemek $cash 1']);
  });

  testWidgets('three installments on a card write a purchase', (t) async {
    await open(t);
    await type(t, '450 migros maximum 3 taksit');
    expect(find.text('3 taksit'), findsOneWidget);
    await enter(t);
    expect(moves.calls, [
      'add expense 45000 2026-11-30 Migros market card:max 3',
    ]);
  });

  testWidgets('default payment when none named', (t) async {
    await open(t, settings: {'default_payment': 'card:max'});
    await type(t, '90 kahve');
    await enter(t);
    expect(moves.calls, ['add expense 9000 2026-11-30 Kahve yemek card:max 1']);
  });

  testWidgets('taksit with cash shows the problem and saves nothing', (
    t,
  ) async {
    await open(t);
    await type(t, '600 tv nakit 3 taksit');
    expect(find.text('Taksit yalnız kartta'), findsOneWidget);
    await enter(t);
    expect(moves.calls, isEmpty);
    expect(find.byKey(dialog), findsOneWidget);
  });

  testWidgets('nothing happens without an amount', (t) async {
    await open(t);
    await type(t, 'migros');
    await enter(t);
    expect(moves.calls, isEmpty);
    expect(find.byKey(dialog), findsOneWidget);
  });

  testWidgets('two enters save one record', (t) async {
    await open(t);
    await type(t, '450 migros');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(moves.calls, hasLength(1));
  });

  testWidgets('category guessed from the note, else fallback', (t) async {
    await open(t);
    await type(t, '75 shell');
    await enter(t);
    await t.sendKeyEvent(LogicalKeyboardKey.keyN, character: 'n');
    await t.pumpAndSettle();
    await type(t, '75');
    await enter(t);
    expect(moves.calls, [
      'add expense 7500 2026-11-30 Shell ulasim $cash 1',
      'add expense 7500 2026-11-30 - diger $cash 1',
    ]);
  });

  testWidgets('Ayrıntılı hands over to the full sheet', (t) async {
    await open(t);
    await t.tap(find.text('Ayrıntılı'));
    await t.pumpAndSettle();
    expect(find.byKey(dialog), findsNothing);
    expect(find.byKey(const Key('sheet')), findsOneWidget);
  });

  testWidgets('escape closes and saves nothing', (t) async {
    await open(t);
    await type(t, '450 migros');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.byKey(dialog), findsNothing);
    expect(moves.calls, isEmpty);
  });

  testWidgets('hidden amounts show no digit in the chips', (t) async {
    await open(t, prefs: const AppPrefs(hideAmounts: true));
    await type(t, '450 migros');
    expect(
      find.descendant(
        of: find.byKey(preview),
        matching: find.textContaining('450'),
      ),
      findsNothing,
    );
    expect(find.text('₺***'), findsWidgets);
  });

  testWidgets('no overflow at 720 with text scale 1.6', (t) async {
    await open(t, size: const Size(720, 600), textScale: 1.6);
    await type(
      t,
      '1.234.567,89 çok uzun bir açıklama metni burada durur maximum 36 taksit',
    );
    expect(t.takeException(), isNull);
  });
}
