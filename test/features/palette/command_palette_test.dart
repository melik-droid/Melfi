import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';

import '../../support/ledger.dart';
import '../../support/wallet.dart';
import '../../support/web.dart';

void main() {
  const palette = Key('palette');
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
    await t.tap(find.bySemanticsLabel('Ara veya yaz'));
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String text) async {
    await t.enterText(
      find.descendant(
        of: find.byKey(palette),
        matching: find.byType(TextField),
      ),
      text,
    );
    await t.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  Future<void> enter(WidgetTester t) => press(t, LogicalKeyboardKey.enter);

  String title(WidgetTester t) =>
      t.widget<Text>(find.byKey(const Key('pageTitle'))).data!;

  testWidgets('quick entry saves and shows Geri al', (t) async {
    await open(t);
    await type(t, '450 migros maximum');
    expect(find.text('Hızlı giriş'), findsOneWidget);
    for (final tag in ['Migros', 'Market', 'Maximum']) {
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
    expect(find.byKey(palette), findsNothing);
    expect(find.text('Gider kaydedildi · ₺450'), findsOneWidget);
    expect(find.text('Geri al'), findsOneWidget);
  });

  testWidgets('undo removes it', (t) async {
    await open(t);
    await type(t, '450 migros');
    await enter(t);
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(moves.calls.last, startsWith('remove '));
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
    expect(find.byKey(palette), findsOneWidget);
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
    await t.tap(find.bySemanticsLabel('Ara veya yaz'));
    await t.pumpAndSettle();
    await type(t, '75');
    await enter(t);
    expect(moves.calls, [
      'add expense 7500 2026-11-30 Shell ulasim $cash 1',
      'add expense 7500 2026-11-30 - diger $cash 1',
    ]);
  });

  testWidgets('page commands show their number key', (t) async {
    await open(t);
    await type(t, 'büt');
    expect(
      find.descendant(of: find.byKey(palette), matching: find.text('4')),
      findsOneWidget,
    );
    expect(find.text('G B'), findsNothing);
  });

  testWidgets('typing "büt" and enter goes to Bütçe', (t) async {
    await open(t);
    await type(t, 'büt');
    expect(find.text('Bütçe sayfasına git'), findsOneWidget);
    expect(find.text('Gider ekle'), findsOneWidget); // the top bar's only
    await enter(t);
    expect(find.byKey(palette), findsNothing);
    expect(title(t), 'Bütçe');
  });

  testWidgets('arrow down runs the second command', (t) async {
    await open(t);
    await press(t, LogicalKeyboardKey.arrowDown);
    await enter(t);
    expect(title(t), 'Hareketler');
  });

  testWidgets('arrow up stays on the first command', (t) async {
    await open(t);
    await press(t, LogicalKeyboardKey.arrowUp);
    await press(t, LogicalKeyboardKey.arrowDown);
    await press(t, LogicalKeyboardKey.arrowUp);
    await enter(t);
    expect(title(t), 'Özet');
  });

  testWidgets('Gider ekle opens the dialog', (t) async {
    await open(t);
    await type(t, 'gider');
    await enter(t);
    expect(find.byKey(palette), findsNothing);
    expect(find.byKey(const Key('sheet')), findsOneWidget);
  });

  testWidgets('theme and hide commands act', (t) async {
    await open(t);
    await type(t, 'tutarları');
    await enter(t);
    expect(find.bySemanticsLabel('Tutarları göster'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Ara veya yaz'));
    await t.pumpAndSettle();
    await type(t, 'koyu');
    await t.tap(find.text('Koyu temaya geç'));
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.byKey(const Key('sidebar')))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('no match, enter does nothing', (t) async {
    await open(t);
    await type(t, 'zzz');
    await enter(t);
    expect(find.byKey(palette), findsOneWidget);
    expect(moves.calls, isEmpty);
    expect(title(t), 'Özet');
  });

  testWidgets('escape closes', (t) async {
    await open(t);
    await press(t, LogicalKeyboardKey.escape);
    expect(find.byKey(palette), findsNothing);
  });

  testWidgets('top bar field and cmd K open one palette', (t) async {
    await open(t);
    Future<void> commandK() async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyK);
      await t.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await t.pumpAndSettle();
    }

    await commandK();
    expect(find.byKey(palette), findsOneWidget);
    await press(t, LogicalKeyboardKey.escape);
    await commandK();
    expect(find.byKey(palette), findsOneWidget);
    expect(t.getSize(find.byKey(palette)).width, 580);
    expect(t.getTopLeft(find.byKey(palette)).dy, 96);
  });

  testWidgets('hidden amounts show no digit in the preview', (t) async {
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

  Future<void> focusRow(WidgetTester t, String label) async {
    Focus.of(t.element(find.text(label))).requestFocus();
    await t.pump();
  }

  testWidgets('enter on a focused command runs that command', (t) async {
    await open(t);
    await focusRow(t, 'Cüzdan sayfasına git');
    await enter(t);
    expect(title(t), 'Cüzdan');
  });

  testWidgets('enter on a focused command saves nothing typed', (t) async {
    await open(t);
    await type(t, '450 migros');
    await focusRow(t, 'Cüzdan sayfasına git');
    await enter(t);
    expect(moves.calls, isEmpty);
    expect(title(t), 'Cüzdan');
  });
}
