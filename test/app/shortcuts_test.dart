import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/shortcuts.dart';

import '../support/web.dart';

void main() {
  const sheet = Key('sheet');

  Future<void> key(
    WidgetTester t,
    LogicalKeyboardKey key,
    String character,
  ) async {
    await t.sendKeyEvent(key, character: character);
    await t.pumpAndSettle();
  }

  Future<void> n(WidgetTester t) => key(t, LogicalKeyboardKey.keyN, 'n');
  Future<void> g(WidgetTester t) => key(t, LogicalKeyboardKey.keyG, 'g');

  String title(WidgetTester t) =>
      t.widget<Text>(find.byKey(const Key('pageTitle'))).data!;

  testWidgets('N opens the quick add dialog', (t) async {
    await pumpWebApp(t);
    await n(t);
    expect(find.byKey(const Key('quickAdd')), findsOneWidget);
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('a shifted N opens it too', (t) async {
    await pumpWebApp(t);
    await key(t, LogicalKeyboardKey.keyN, 'N');
    expect(find.byKey(const Key('quickAdd')), findsOneWidget);
  });

  for (final (logical, digit, label) in const [
    (LogicalKeyboardKey.digit1, '1', 'Özet'),
    (LogicalKeyboardKey.digit2, '2', 'Hareketler'),
    (LogicalKeyboardKey.digit3, '3', 'Cüzdan'),
    (LogicalKeyboardKey.digit4, '4', 'Birikim'),
    (LogicalKeyboardKey.digit5, '5', 'Bütçe'),
    (LogicalKeyboardKey.digit6, '6', 'Tekrarlayanlar'),
    (LogicalKeyboardKey.digit7, '7', 'Ayarlar'),
  ]) {
    testWidgets('$digit goes to $label', (t) async {
      await pumpWebApp(t, location: label == 'Özet' ? '/butce' : '/');
      await key(t, logical, digit);
      expect(title(t), label);
    });
  }

  testWidgets('the letter keys of the old chords do nothing', (t) async {
    await pumpWebApp(t);
    await g(t);
    await key(t, LogicalKeyboardKey.keyH, 'h');
    expect(title(t), 'Özet');
  });

  testWidgets('N and digits in the search field type and open nothing', (
    t,
  ) async {
    await pumpWebApp(t, location: '/hareketler');
    await t.tap(find.byType(TextField));
    await t.pump();
    await n(t);
    await key(t, LogicalKeyboardKey.digit1, '1');
    expect(find.byKey(sheet), findsNothing);
    expect(title(t), 'Hareketler');
  });

  testWidgets('N and digits with a dialog open do nothing', (t) async {
    await pumpWebApp(t);
    await n(t);
    await n(t);
    await key(t, LogicalKeyboardKey.digit2, '2');
    expect(find.byKey(const Key('quickAdd')), findsOneWidget);
    expect(title(t), 'Özet');
  });

  testWidgets('meta N is not handled', (t) async {
    await pumpWebApp(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    final handled = await t.sendKeyEvent(
      LogicalKeyboardKey.keyN,
      character: 'n',
    );
    await t.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await t.pumpAndSettle();
    expect(handled, isFalse);
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('phone ignores N', (t) async {
    await pumpWebApp(t, phone: true);
    await n(t);
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('works after clicking empty space', (t) async {
    await pumpWebApp(t, location: '/hareketler');
    await t.tap(find.byType(TextField));
    await t.pump();
    await t.tapAt(const Offset(1270, 790));
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await n(t);
    expect(find.byKey(const Key('quickAdd')), findsOneWidget);
  });

  group('palette keys', () {
    late int calls;

    Future<void> pump(WidgetTester t) async {
      calls = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: TextField()),
          ),
        ],
      );
      addTearDown(router.dispose);
      await t.pumpWidget(
        ProviderScope(
          overrides: [phoneProvider.overrideWithValue(false)],
          child: MaterialApp.router(
            routerConfig: router,
            builder: (_, child) => AppShortcuts(
              router: router,
              onPalette: (_) => calls++,
              child: child!,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    for (final (name, modifier) in const [
      ('cmd', LogicalKeyboardKey.metaLeft),
      ('ctrl', LogicalKeyboardKey.controlLeft),
    ]) {
      testWidgets('$name K calls onPalette, also from a text field', (t) async {
        await pump(t);
        Future<void> press() async {
          await t.sendKeyDownEvent(modifier);
          await t.sendKeyEvent(LogicalKeyboardKey.keyK);
          await t.sendKeyUpEvent(modifier);
          await t.pumpAndSettle();
        }

        await press();
        expect(calls, 1);
        await t.tap(find.byType(TextField));
        await t.pump();
        await press();
        expect(calls, 2);
      });
    }
  });
}
