import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/entry_sheet.dart';

import '../../support/focus.dart';
import '../../support/ledger.dart';

void main() {
  late FakeMoves moves;

  Future<void> open(WidgetTester t, {Size size = const Size(1280, 800)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    moves = FakeMoves();
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(moves: moves),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) =>
              WideLayout(allowed: true, child: ToastHost(child: app!)),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) =>
                    MButton(label: 'Aç', onPressed: () => openEntry(context)),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String digits) async {
    for (final d in digits.split('')) {
      await t.sendKeyEvent(
        LogicalKeyboardKey(0x30 + int.parse(d)),
        character: d,
      );
    }
    await t.pump();
  }

  Future<void> enter(WidgetTester t) async {
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
  }

  testWidgets(
    'wide add dialog has no Keypad',
    (t) async {
      await open(t);
      expect(find.byType(Keypad), findsNothing);
      expect(t.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }),
  );

  testWidgets('phone width keeps the keypad', (t) async {
    await open(t, size: const Size(390, 844));
    expect(find.byType(Keypad), findsOneWidget);
  });

  testWidgets('typing 450 then enter saves one expense', (t) async {
    await open(t);
    await type(t, '450');
    expect(find.text('Kaydet · ₺450'), findsOneWidget);
    await enter(t);
    expect(moves.calls, hasLength(1));
    expect(moves.calls.single, contains('45000'));
    expect(find.text('Gider kaydedildi · ₺450'), findsOneWidget);
    expect(find.byKey(const Key('sheet')), findsNothing);
  });

  testWidgets('enter in the note field saves', (t) async {
    await open(t);
    await type(t, '450');
    await t.enterText(find.byType(TextField), 'migros');
    await enter(t);
    expect(moves.calls, hasLength(1));
  });

  testWidgets('two quick enters save one record', (t) async {
    await open(t);
    await type(t, '450');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(moves.calls, hasLength(1));
  });

  testWidgets('enter with no amount saves nothing', (t) async {
    await open(t);
    await enter(t);
    expect(moves.calls, isEmpty);
    expect(find.byKey(const Key('sheet')), findsOneWidget);
  });

  testWidgets(
    'digits and enter work after typing a note and clicking a category',
    (t) async {
      await open(t);
      await t.tap(find.byType(TextField));
      await t.pump();
      await t.enterText(find.byType(TextField), 'ekmek');
      await t.tap(find.text('Yemek'), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      await type(t, '75');
      await enter(t);
      expect(moves.calls, hasLength(1));
      expect(moves.calls.single, contains('7500'));
      expect(moves.calls.single, contains('ekmek yemek'));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'a wide touch browser keeps the keypad',
    (t) async {
      await open(t);
      expect(find.byType(Keypad), findsOneWidget);
      expect(t.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('leaving the window and coming back keeps the note focused', (
    t,
  ) async {
    await open(t);
    await type(t, '45');
    await t.tap(find.byType(TextField));
    await t.pump();
    await switchAway(t);
    expect(
      t
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .hasPrimaryFocus,
      isTrue,
    );
    await type(t, '101');
    expect(find.text('Kaydet · ₺45'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('digits count after the keyboard moved to a category', (t) async {
    await open(t);
    Focus.of(t.element(find.text('Yemek'))).requestFocus();
    await t.pump();
    await enter(t);
    expect(moves.calls, isEmpty);
    await type(t, '75');
    expect(find.text('Kaydet · ₺75'), findsOneWidget);
    await enter(t);
    expect(moves.calls.single, contains(' yemek '));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
