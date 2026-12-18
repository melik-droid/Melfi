import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';

import '../../support/ledger.dart';
import '../../support/wallet.dart';
import '../../support/web.dart';

void main() {
  const palette = Key('palette');
  late FakeMoves moves;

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
    await t.tap(find.bySemanticsLabel('Komut ara'));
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

  testWidgets('page commands show their number key', (t) async {
    await open(t);
    await type(t, 'büt');
    expect(
      find.descendant(of: find.byKey(palette), matching: find.text('5')),
      findsOneWidget,
    );
    expect(find.text('G B'), findsNothing);
  });

  testWidgets('palette offers İstek ekle and Hedef ekle', (t) async {
    await open(t);
    await type(t, 'ekle');
    Finder inPalette(String s) =>
        find.descendant(of: find.byKey(palette), matching: find.text(s));
    expect(inPalette('İstek ekle'), findsOneWidget);
    expect(inPalette('Hedef ekle'), findsOneWidget);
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

  testWidgets('theme and hide commands act', (t) async {
    await open(t);
    await type(t, 'tutarları');
    await enter(t);
    expect(find.bySemanticsLabel('Tutarları göster'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Komut ara'));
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

  testWidgets('a typed amount line saves nothing', (t) async {
    await open(t);
    await type(t, '450 migros');
    expect(find.text('Eşleşen komut yok.'), findsOneWidget);
    await enter(t);
    expect(moves.calls, isEmpty);
    expect(find.byKey(palette), findsOneWidget);
  });

  testWidgets('Gelir ekle opens the sheet on Gelir', (t) async {
    await open(t);
    await type(t, 'gelir');
    await enter(t);
    expect(find.byKey(palette), findsNothing);
    expect(find.byKey(const Key('sheet')), findsOneWidget);
    expect(find.byKey(const Key('quickAdd')), findsNothing);
  });

  testWidgets('Gider ekle opens the quick add dialog', (t) async {
    await open(t);
    await type(t, 'gider');
    await enter(t);
    expect(find.byKey(palette), findsNothing);
    expect(find.byKey(const Key('quickAdd')), findsOneWidget);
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
}
