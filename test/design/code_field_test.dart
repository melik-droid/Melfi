import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  final done = <String>[];

  setUp(done.clear);

  Widget field({
    bool error = false,
    bool enabled = true,
    int clearCount = 0,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    double? width,
  }) => host(
    SizedBox(
      width: width,
      child: CodeField(
        label: '6 haneli kod',
        onDone: done.add,
        error: error,
        enabled: enabled,
        autofocus: true,
        clearCount: clearCount,
      ),
    ),
    textScale: textScale,
    brightness: brightness,
  );

  Future<void> pump(WidgetTester t, Widget w) async {
    await t.pumpWidget(w);
    await t.pump();
  }

  String text(WidgetTester t) =>
      t.widget<EditableText>(find.byType(EditableText)).controller.text;

  /// The keyboard's next key, or a paste at the cursor: [added] goes in after
  /// what is there.
  Future<void> type(WidgetTester t, String added) async {
    final next = text(t) + added;
    t.testTextInput.updateEditingValue(
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      ),
    );
    await t.pump();
  }

  Future<void> typeEach(WidgetTester t, String digits) async {
    for (var i = 0; i < digits.length; i++) {
      await type(t, digits[i]);
    }
  }

  Future<void> backspace(WidgetTester t) async {
    final next = text(t).substring(0, text(t).length - 1);
    t.testTextInput.updateEditingValue(
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      ),
    );
    await t.pump();
  }

  void clipboard(WidgetTester t, String value) {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => switch (call.method) {
        'Clipboard.getData' => {'text': value},
        'Clipboard.hasStrings' => {'value': true},
        _ => null,
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  Finder box(int i) => find.byKey(ValueKey('codeBox$i'));

  String digit(WidgetTester t, int i) => t
      .widget<Text>(find.descendant(of: box(i), matching: find.byType(Text)))
      .data!;

  String shown(WidgetTester t) =>
      [for (var i = 0; i < 6; i++) digit(t, i)].join();

  Color line(WidgetTester t, int i) =>
      ((t.widget<DecoratedBox>(box(i)).decoration as BoxDecoration).border!
              as Border)
          .top
          .color;

  testWidgets('six digits are sent once', (t) async {
    await pump(t, field());
    await typeEach(t, '48291');
    expect(done, isEmpty);
    expect(shown(t), '48291');
    await type(t, '5');
    expect(done, ['482915']);
    expect(shown(t), '482915');
    await t.pumpWidget(field());
    expect(done, ['482915']);
  });

  testWidgets('a seventh digit changes nothing', (t) async {
    await pump(t, field());
    await typeEach(t, '482915');
    await type(t, '7');
    expect(text(t), '482915');
    expect(done, ['482915']);
  });

  testWidgets('a pasted code with a space fills all six', (t) async {
    await pump(t, field());
    await type(t, '482 915');
    expect(shown(t), '482915');
    expect(done, ['482915']);
  });

  testWidgets('a pasted line with words around the code fills all six', (
    t,
  ) async {
    await pump(t, field());
    await type(t, 'Kod: 482915');
    expect(shown(t), '482915');
    expect(done, ['482915']);
  });

  testWidgets('a pasted code replaces what was half typed', (t) async {
    await pump(t, field());
    await typeEach(t, '48');
    await type(t, '482915');
    expect(shown(t), '482915');
    expect(done, ['482915']);
  });

  testWidgets('other numbers around a pasted code are passed over', (t) async {
    await pump(t, field());
    await type(t, '10 dakika geçerli kodun: 482915');
    expect(done, ['482915']);
  });

  testWidgets('letters are left out', (t) async {
    await pump(t, field());
    await typeEach(t, '4a8-');
    expect(text(t), '48');
    expect(done, isEmpty);
  });

  testWidgets('backspace takes the last digit', (t) async {
    await pump(t, field());
    await typeEach(t, '482915');
    await backspace(t);
    expect(shown(t), '48291');
    await type(t, '5');
    // Edited in between, so it goes again.
    expect(done, ['482915', '482915']);
  });

  testWidgets('typing after an error starts over', (t) async {
    await pump(t, field());
    await typeEach(t, '482913');
    await t.pumpWidget(field(error: true));
    const danger = MelfiColors.light;
    expect(line(t, 0), danger.danger);
    expect(line(t, 5), danger.danger);
    await type(t, '4');
    expect(shown(t), '4');
    expect(line(t, 0), danger.line);
    expect(line(t, 1), danger.accent);
    await typeEach(t, '82915');
    expect(done, ['482913', '482915']);
  });

  testWidgets('a code pasted after an error is taken whole', (t) async {
    await pump(t, field());
    await typeEach(t, '482913');
    await t.pumpWidget(field(error: true));
    await type(t, '482915');
    expect(done, ['482913', '482915']);
  });

  testWidgets('a second error marks the boxes again', (t) async {
    await pump(t, field(error: true));
    await type(t, '4');
    await t.pumpWidget(field());
    await typeEach(t, '82913');
    await t.pumpWidget(field(error: true));
    expect(line(t, 0), MelfiColors.light.danger);
  });

  testWidgets('a new clear count empties the field', (t) async {
    await pump(t, field());
    await typeEach(t, '482915');
    await t.pumpWidget(field(clearCount: 1));
    expect(text(t), '');
    expect(shown(t), '');
    await type(t, '482915');
    expect(done, ['482915', '482915']);
  });

  testWidgets('a disabled field takes nothing', (t) async {
    await pump(t, field());
    await typeEach(t, '48');
    await t.pumpWidget(field(enabled: false));
    await type(t, '2');
    expect(text(t), '48');
    await t.pumpWidget(field());
    await type(t, '2');
    expect(text(t), '482');
  });

  testWidgets('the next box has the accent line', (t) async {
    await pump(t, field());
    await typeEach(t, '48');
    const c = MelfiColors.light;
    expect(
      [for (var i = 0; i < 4; i++) line(t, i)],
      [c.line, c.line, c.accent, c.line],
    );
  });

  testWidgets('a tap before the end still types at the end', (t) async {
    await pump(t, field());
    await typeEach(t, '482');
    final controller = t
        .widget<EditableText>(find.byType(EditableText))
        .controller;
    controller.selection = const TextSelection.collapsed(offset: 0);
    await t.pump();
    expect(controller.selection, const TextSelection.collapsed(offset: 3));
  });

  testWidgets(
    'a long press on a box offers to paste',
    (t) async {
      clipboard(t, '482 915');
      await pump(t, field());
      // Near the top edge of the first box: all of it is the field.
      await t.longPressAt(t.getTopLeft(box(0)) + const Offset(6, 6));
      await t.pumpAndSettle();
      await t.tap(find.text('Paste'));
      await t.pumpAndSettle();
      expect(shown(t), '482915');
      expect(done, ['482915']);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'a code pasted over a wrong one is taken whole',
    (t) async {
      // The two codes start alike.
      clipboard(t, '482915');
      await pump(t, field());
      await typeEach(t, '482000');
      await t.pumpWidget(field(error: true));
      await t.longPress(find.byType(CodeField));
      await t.pumpAndSettle();
      final all = find.text('Select all');
      if (all.evaluate().isNotEmpty) {
        await t.tap(all);
        await t.pumpAndSettle();
      }
      await t.tap(find.text('Paste'));
      await t.pumpAndSettle();
      expect(done, ['482000', '482915']);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('the paste shortcut works', (t) async {
    clipboard(t, '482915');
    await pump(t, field());
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyV);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pumpAndSettle();
    expect(done, ['482915']);
  });

  testWidgets('asks for a code from a number keyboard', (t) async {
    await pump(t, field());
    final input = t.widget<EditableText>(find.byType(EditableText));
    expect(input.keyboardType, TextInputType.number);
    expect(input.autofillHints, [AutofillHints.oneTimeCode]);
  });

  testWidgets('screen readers find one named text field', (t) async {
    final semantics = t.ensureSemantics();
    await pump(t, field());
    await typeEach(t, '48');
    expect(
      find.semantics.byPredicate((n) => n.flagsCollection.isTextField),
      findsOne,
    );
    expect(
      t.getSemantics(find.byType(EditableText)),
      isSemantics(isTextField: true, label: '6 haneli kod', value: '48'),
    );
    // The drawn digits are not read a second time.
    expect(find.semantics.byLabel('4'), findsNothing);
    semantics.dispose();
  });

  testWidgets('boxes keep their size where there is room', (t) async {
    await pump(t, field(width: 350));
    expect(t.getSize(box(0)), const Size(46, 56));
    expect(t.getTopLeft(box(1)).dx - t.getTopRight(box(0)).dx, 8);
    // In the middle of the room.
    expect(
      (t.getTopLeft(box(0)).dx + t.getTopRight(box(5)).dx) / 2,
      t.getCenter(find.byType(CodeField)).dx,
    );
  });

  testWidgets('fits at 320 px and large text', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pump(t, field(textScale: 2, width: 280));
    await typeEach(t, '482915');
    expect(t.takeException(), isNull);
    for (var i = 0; i < 6; i++) {
      expect(t.getSize(box(i)), t.getSize(box(0)));
      final digit = find.descendant(of: box(i), matching: find.byType(Text));
      expect(
        t.getRect(box(i)).expandToInclude(t.getRect(digit)),
        t.getRect(box(i)),
      );
    }
    expect(
      t.getTopRight(box(5)).dx - t.getTopLeft(box(0)).dx,
      closeTo(280, 0.1),
    );
  });
}
