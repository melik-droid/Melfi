import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/shortcuts.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/design/tokens.dart';
import 'package:melfi/features/debts/debts_screen.dart';
import 'package:melfi/features/transactions/add_transaction_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/overrides.dart';

Future<void> _pumpShellApp(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);

  final router = buildRouter();
  addTearDown(router.dispose);

  await t.pumpWidget(
    ProviderScope(
      overrides: emptyDbOverrides,
      child: MaterialApp.router(theme: buildLightTheme(), routerConfig: router),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('G then B navigates to /debt', (t) async {
    String? went;
    await t.pumpWidget(
      MaterialApp(
        home: KeyboardShortcutsScope(
          onGo: (p) => went = p,
          onAddExpense: () {},
          child: const SizedBox(),
        ),
      ),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.keyG);
    await t.sendKeyEvent(LogicalKeyboardKey.keyB);
    expect(went, '/debt');
  });

  testWidgets('typing g b inside a TextField does not navigate', (t) async {
    String? went;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KeyboardShortcutsScope(
            onGo: (p) => went = p,
            onAddExpense: () {},
            child: const TextField(),
          ),
        ),
      ),
    );
    await t.tap(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'gb');
    await t.sendKeyEvent(LogicalKeyboardKey.keyG);
    await t.sendKeyEvent(LogicalKeyboardKey.keyB);
    expect(went, isNull);
  });

  testWidgets(
    'N opens add expense; ? shows the shortcut list without animation',
    (t) async {
      var adds = 0;
      await t.pumpWidget(
        MaterialApp(
          home: KeyboardShortcutsScope(
            onGo: (_) {},
            onAddExpense: () => adds++,
            child: const SizedBox(),
          ),
        ),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.keyN);
      expect(adds, 1);
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.slash);
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.pump(); // one frame, no settle
      expect(find.text('Bölüme git'), findsOneWidget);
    },
  );

  testWidgets('G sequence expires after 1500 ms', (t) async {
    String? went;
    await t.pumpWidget(
      MaterialApp(
        home: KeyboardShortcutsScope(
          onGo: (p) => went = p,
          onAddExpense: () {},
          child: const SizedBox(),
        ),
      ),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.keyG);
    await t.pump(const Duration(milliseconds: 1600));
    await t.sendKeyEvent(LogicalKeyboardKey.keyB);
    expect(went, isNull);
  });

  testWidgets(
    'G sequence handles all destinations including İ/i and disarms on other keys',
    (t) async {
      final visited = <String>[];
      await t.pumpWidget(
        MaterialApp(
          home: KeyboardShortcutsScope(
            onGo: visited.add,
            onAddExpense: () {},
            child: const SizedBox(),
          ),
        ),
      );

      await t.sendKeyEvent(LogicalKeyboardKey.keyG);
      await t.sendKeyEvent(LogicalKeyboardKey.keyO);
      await t.sendKeyEvent(LogicalKeyboardKey.keyG);
      await t.sendKeyEvent(LogicalKeyboardKey.keyP);
      await t.sendKeyEvent(LogicalKeyboardKey.keyG);
      await t.sendKeyEvent(LogicalKeyboardKey.keyI);
      await t.sendKeyEvent(LogicalKeyboardKey.keyG);
      await t.sendKeyEvent(LogicalKeyboardKey.keyL);

      expect(visited, ['/', '/money', '/savings', '/plan']);

      // Pressing an unrelated key disarms G so a following B does not navigate.
      await t.sendKeyEvent(LogicalKeyboardKey.keyG);
      await t.sendKeyEvent(LogicalKeyboardKey.keyX);
      await t.sendKeyEvent(LogicalKeyboardKey.keyB);
      expect(visited, ['/', '/money', '/savings', '/plan']);
    },
  );

  testWidgets('Meta+K invokes command palette on macOS even in TextField', (
    t,
  ) async {
    var paletteCount = 0;

    await t.pumpWidget(
      MaterialApp(
        theme: buildLightTheme().copyWith(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: KeyboardShortcutsScope(
            onGo: (_) {},
            onAddExpense: () {},
            onCommandPalette: () => paletteCount++,
            child: const TextField(),
          ),
        ),
      ),
    );
    await t.tap(find.byType(TextField));
    await t.pump();

    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(paletteCount, 0);

    await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(paletteCount, 1);
  });

  testWidgets('Ctrl+K invokes command palette on non-Apple even in TextField', (
    t,
  ) async {
    var paletteCount = 0;

    await t.pumpWidget(
      MaterialApp(
        theme: buildLightTheme().copyWith(platform: TargetPlatform.windows),
        home: Scaffold(
          body: KeyboardShortcutsScope(
            onGo: (_) {},
            onAddExpense: () {},
            onCommandPalette: () => paletteCount++,
            child: const TextField(),
          ),
        ),
      ),
    );
    await t.tap(find.byType(TextField));
    await t.pump();

    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(paletteCount, 1);
  });

  testWidgets(
    'shortcuts dialog shows all spec rows, reads dark tokens, and closes on Esc',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: buildDarkTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showShortcutsDialog(context),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      );

      await t.tap(find.text('Aç'));
      await t.pump(); // zero animation duration -> visible on first frame

      for (final label in [
        'Harcama gir',
        'Komut paleti',
        'Bölüme git',
        'Listede gezin',
        'Detayı aç',
        'Düzenle',
        'Sil',
        'Önceki / sonraki ay',
        'Kapat',
      ]) {
        expect(find.text(label), findsOneWidget);
      }

      final dialog = t.widget<Dialog>(find.byType(Dialog));
      expect(dialog.backgroundColor, BerrakColors.dark.surf);

      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets('AppShell wires G+B, N, and sidebar Kısayollar button', (
    t,
  ) async {
    await _pumpShellApp(t, const Size(1024, 900));

    await t.sendKeyEvent(LogicalKeyboardKey.keyG);
    await t.sendKeyEvent(LogicalKeyboardKey.keyB);
    await t.pumpAndSettle();
    expect(find.byType(DebtsScreen), findsOneWidget);

    await t.tap(
      find.descendant(
        of: find.byKey(const Key('sidebar')),
        matching: find.text('Kısayollar'),
      ),
    );
    await t.pump();
    expect(find.text('Bölüme git'), findsOneWidget);

    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(find.text('Bölüme git'), findsNothing);

    await t.sendKeyEvent(LogicalKeyboardKey.keyN);
    await t.pumpAndSettle();
    expect(find.byType(AddTransactionSheet), findsOneWidget);
  });
}
