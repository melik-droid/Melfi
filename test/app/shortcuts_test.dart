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

  testWidgets('N opens the add dialog', (t) async {
    await pumpWebApp(t);
    await n(t);
    expect(find.byKey(sheet), findsOneWidget);
    expect(find.text('Tutar gir'), findsOneWidget);
  });

  testWidgets('a shifted N opens it too', (t) async {
    await pumpWebApp(t);
    await key(t, LogicalKeyboardKey.keyN, 'N');
    expect(find.byKey(sheet), findsOneWidget);
  });

  for (final (logical, letter, label) in const [
    (LogicalKeyboardKey.keyO, 'o', 'Özet'),
    (LogicalKeyboardKey.keyH, 'h', 'Hareketler'),
    (LogicalKeyboardKey.keyC, 'c', 'Cüzdan'),
    (LogicalKeyboardKey.keyB, 'b', 'Bütçe'),
    (LogicalKeyboardKey.keyT, 't', 'Tekrarlayanlar'),
    (LogicalKeyboardKey.keyA, 'a', 'Ayarlar'),
  ]) {
    testWidgets('G then $letter goes to $label', (t) async {
      await pumpWebApp(t, location: label == 'Özet' ? '/butce' : '/');
      await g(t);
      await key(t, logical, letter);
      expect(title(t), label);
    });
  }

  testWidgets('G then wait 2 s then H does nothing', (t) async {
    await pumpWebApp(t);
    await g(t);
    await t.pump(const Duration(seconds: 2));
    await key(t, LogicalKeyboardKey.keyH, 'h');
    expect(title(t), 'Özet');
  });

  testWidgets('G then X cancels', (t) async {
    await pumpWebApp(t);
    await g(t);
    await key(t, LogicalKeyboardKey.keyX, 'x');
    await key(t, LogicalKeyboardKey.keyH, 'h');
    expect(title(t), 'Özet');
  });

  testWidgets('N in the search field types and opens nothing', (t) async {
    await pumpWebApp(t, location: '/hareketler');
    await t.tap(find.byType(TextField));
    await t.pump();
    await n(t);
    await g(t);
    await key(t, LogicalKeyboardKey.keyO, 'o');
    expect(find.byKey(sheet), findsNothing);
    expect(title(t), 'Hareketler');
  });

  testWidgets('N and G with a dialog open do nothing', (t) async {
    await pumpWebApp(t);
    await n(t);
    await n(t);
    await g(t);
    await key(t, LogicalKeyboardKey.keyH, 'h');
    expect(find.byKey(sheet), findsOneWidget);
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
    expect(find.byKey(sheet), findsOneWidget);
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
