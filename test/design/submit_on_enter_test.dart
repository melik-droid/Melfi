import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  late int submits;
  late int presses;

  Future<void> pump(WidgetTester t, Widget child, {bool enabled = true}) async {
    submits = 0;
    presses = 0;
    await t.pumpWidget(
      host(
        SubmitOnEnter(
          onSubmit: enabled ? () => submits++ : null,
          child: Column(mainAxisSize: MainAxisSize.min, children: [child]),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> enter(
    WidgetTester t, [
    LogicalKeyboardKey key = LogicalKeyboardKey.enter,
  ]) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  testWidgets('enter with nothing focused submits', (t) async {
    await pump(t, const Text('form'));
    await enter(t);
    expect(submits, 1);
    await enter(t, LogicalKeyboardKey.numpadEnter);
    expect(submits, 2);
  });

  testWidgets('enter in a single-line field submits', (t) async {
    await pump(t, const TextField());
    await t.tap(find.byType(TextField));
    await t.pump();
    await enter(t);
    expect(submits, 1);
  });

  testWidgets('autofocus field keeps focus', (t) async {
    await pump(t, const TextField(autofocus: true));
    final editable = t.state<EditableTextState>(find.byType(EditableText));
    expect(editable.widget.focusNode.hasPrimaryFocus, isTrue);
    await enter(t);
    expect(submits, 1);
  });

  testWidgets('enter on a focused button presses it only', (t) async {
    await pump(t, MButton(label: 'Sil', onPressed: () => presses++));
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    await enter(t);
    expect(presses, 1);
    expect(submits, 0);
  });

  testWidgets('enter in a multi-line field does not submit', (t) async {
    await pump(t, const TextField(maxLines: 3));
    await t.tap(find.byType(TextField));
    await t.pump();
    await enter(t);
    expect(submits, 0);
  });

  testWidgets('key repeat does not submit', (t) async {
    await pump(t, const Text('form'));
    await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(submits, 1);
  });

  testWidgets('enter with a modifier does not submit', (t) async {
    await pump(t, const Text('form'));
    await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await enter(t);
    await t.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(submits, 0);
  });

  testWidgets('null callback does nothing', (t) async {
    await pump(t, const Text('form'), enabled: false);
    await enter(t);
    expect(submits, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('enter still submits after a click outside the field', (t) async {
    await pump(
      t,
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [TextField(), SizedBox(width: 100, height: 100)],
      ),
    );
    await t.tap(find.byType(TextField));
    await t.pump();
    // On the desktop a click elsewhere takes the focus out of the field.
    await t.tapAt(
      t.getBottomLeft(find.byType(TextField)) + const Offset(10, 50),
      kind: PointerDeviceKind.mouse,
    );
    await t.pumpAndSettle();
    expect(
      t
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .hasFocus,
      isFalse,
    );
    await enter(t);
    expect(submits, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
