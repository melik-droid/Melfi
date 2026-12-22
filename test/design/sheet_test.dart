import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/haptics.dart';
import '../support/host.dart';

const sheet = Key('sheet');
const handle = Key('sheetHandle');
const back = Key('sheetBack');

SheetPage simplePage() => SheetPage(
  title: 'Ayarlar',
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 200, child: Text('içerik')),
      MButton(
        label: 'ileri',
        onPressed: () => SheetController.of(context).push(
          SheetPage(title: 'Görünüm', builder: (_) => const Text('ikinci')),
        ),
      ),
      MButton(
        label: 'bitir',
        onPressed: () => SheetController.of(context).close('tamam'),
      ),
    ],
  ),
);

SheetPage longPage() => SheetPage(
  title: 'Uzun',
  builder: (context) => Column(
    children: [
      for (var i = 0; i < 30; i++)
        SizedBox(height: 50, child: Text('satır $i')),
    ],
  ),
);

void main() {
  final results = <String?>[];

  Future<void> open(
    WidgetTester t, {
    SheetPage? page,
    bool reduceMotion = false,
    bool settle = true,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    results.clear();
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => MButton(
            label: 'Aç',
            onPressed: () async => results.add(
              await showMelfiSheet<String>(context, page ?? simplePage()),
            ),
          ),
        ),
        reduceMotion: reduceMotion,
      ),
    );
    await t.tap(find.text('Aç'));
    if (settle) await t.pumpAndSettle();
  }

  Future<void> dragHandle(WidgetTester t, double dy) async {
    await t.timedDrag(
      find.byKey(handle),
      Offset(0, dy),
      const Duration(seconds: 1),
    );
    await t.pumpAndSettle();
  }

  testWidgets('shows the title and content', (t) async {
    await open(t);
    expect(find.text('Ayarlar'), findsOneWidget);
    expect(find.text('içerik'), findsOneWidget);
    expect(t.getBottomLeft(find.byKey(sheet)).dy, 844);
  });

  testWidgets('a 50 px drag returns', (t) async {
    await open(t);
    final top = t.getTopLeft(find.byKey(sheet)).dy;
    await dragHandle(t, 50);
    expect(find.byKey(sheet), findsOneWidget);
    expect(t.getTopLeft(find.byKey(sheet)).dy, closeTo(top, 0.5));
  });

  testWidgets('the sheet follows the finger', (t) async {
    await open(t);
    final top = t.getTopLeft(find.byKey(sheet)).dy;
    final gesture = await t.startGesture(t.getCenter(find.byKey(handle)));
    await gesture.moveBy(const Offset(0, 30));
    await gesture.moveBy(const Offset(0, 30));
    await t.pump();
    expect(t.getTopLeft(find.byKey(sheet)).dy, closeTo(top + 60, 0.5));
    await gesture.up();
    await t.pumpAndSettle();
  });

  testWidgets('dragging up resists', (t) async {
    await open(t);
    final top = t.getTopLeft(find.byKey(sheet)).dy;
    final gesture = await t.startGesture(t.getCenter(find.byKey(handle)));
    await gesture.moveBy(const Offset(0, -50));
    await gesture.moveBy(const Offset(0, -50));
    await t.pump();
    expect(t.getTopLeft(find.byKey(sheet)).dy, closeTo(top - 20, 0.5));
    await gesture.up();
    await t.pumpAndSettle();
  });

  testWidgets('a drag past 28 % closes', (t) async {
    await open(t);
    final height = t.getSize(find.byKey(sheet)).height;
    await dragHandle(t, height * 0.28 + 12);
    expect(find.byKey(sheet), findsNothing);
    expect(results, [null]);
  });

  testWidgets('a drag just under 28 % returns', (t) async {
    await open(t);
    final height = t.getSize(find.byKey(sheet)).height;
    await dragHandle(t, height * 0.28 - 12);
    expect(find.byKey(sheet), findsOneWidget);
  });

  testWidgets('a fling closes', (t) async {
    await open(t);
    await t.fling(find.byKey(handle), const Offset(0, 60), 1200);
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('a fling shorter than 24 px stays', (t) async {
    await open(t);
    await t.fling(find.byKey(handle), const Offset(0, 22), 1200);
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsOneWidget);
  });

  testWidgets('the body drags the sheet when it cannot scroll', (t) async {
    await open(t);
    await t.fling(find.text('içerik'), const Offset(0, 120), 1200);
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('a scrollable body scrolls and does not close', (t) async {
    await open(t, page: longPage());
    final first = t.getTopLeft(find.text('satır 0')).dy;
    await t.drag(find.text('satır 5'), const Offset(0, -200));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('satır 0')).dy, lessThan(first - 100));
    await t.fling(find.text('satır 8'), const Offset(0, 600), 1500);
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsOneWidget);
  });

  testWidgets('the header still closes a scrollable sheet', (t) async {
    await open(t, page: longPage());
    expect(t.getTopLeft(find.byKey(sheet)).dy, greaterThanOrEqualTo(24));
    await t.fling(find.text('Uzun'), const Offset(0, 120), 1200);
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('a barrier tap closes, even on a pushed page', (t) async {
    await open(t);
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(195, 30));
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
  });

  group('haptics on leaving', () {
    testWidgets('the close button taps once', (t) async {
      final log = recordHaptics(t);
      await open(t);
      await t.tap(find.byIcon(Lu.x));
      await t.pumpAndSettle();
      expect(log, ['lightImpact']);
    });

    testWidgets('the backdrop taps once', (t) async {
      final log = recordHaptics(t);
      await open(t);
      await t.tapAt(const Offset(195, 30));
      await t.pumpAndSettle();
      expect(log, ['lightImpact']);
    });

    testWidgets('system back taps once when it closes the sheet', (t) async {
      final log = recordHaptics(t);
      await open(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(log, ['lightImpact']);
    });

    testWidgets('a fling taps once', (t) async {
      final log = recordHaptics(t);
      await open(t);
      await t.fling(find.byKey(handle), const Offset(0, 60), 1200);
      await t.pumpAndSettle();
      expect(find.byKey(sheet), findsNothing);
      expect(log, ['lightImpact']);
    });

    testWidgets('a drag past the line bumps once and does not tap again', (
      t,
    ) async {
      final log = recordHaptics(t);
      await open(t);
      final height = t.getSize(find.byKey(sheet)).height;
      await dragHandle(t, height * 0.28 + 12);
      expect(find.byKey(sheet), findsNothing);
      expect(log, ['mediumImpact']);
    });

    testWidgets('crossing the line back bumps again', (t) async {
      final log = recordHaptics(t);
      await open(t);
      final height = t.getSize(find.byKey(sheet)).height;
      final g = await t.startGesture(t.getCenter(find.byKey(handle)));
      await g.moveBy(Offset(0, height * 0.28 + 12));
      await t.pump();
      await g.moveBy(Offset(0, -40));
      await t.pump();
      await g.up();
      await t.pumpAndSettle();
      expect(log, ['mediumImpact', 'mediumImpact']);
      expect(find.byKey(sheet), findsOneWidget);
    });

    testWidgets('a save closing the sheet adds no tap of its own', (t) async {
      final log = recordHaptics(t);
      await open(t);
      await t.tap(find.text('bitir'));
      await t.pumpAndSettle();
      expect(results, ['tamam']);
      expect(log, isEmpty);
    });
  });

  testWidgets('push shows a back button and back returns', (t) async {
    await open(t);
    expect(find.byKey(back), findsNothing);
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();
    expect(find.text('Görünüm'), findsOneWidget);
    expect(find.text('ikinci'), findsOneWidget);
    expect(find.text('içerik'), findsNothing);
    await t.tap(find.byKey(back));
    await t.pumpAndSettle();
    expect(find.text('içerik'), findsOneWidget);
  });

  testWidgets('a page keeps its state while another is on top', (t) async {
    await open(
      t,
      page: SheetPage(
        title: 'Form',
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MTextField(label: 'Not'),
            MButton(
              label: 'ileri',
              onPressed: () => SheetController.of(context).push(
                SheetPage(title: 'Alt', builder: (_) => const Text('ikinci')),
              ),
            ),
          ],
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'migros');
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(back));
    await t.pumpAndSettle();
    expect(find.text('migros'), findsOneWidget);
  });

  testWidgets('Tab cannot reach a field on a covered page', (t) async {
    await open(
      t,
      page: SheetPage(
        title: 'Form',
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MTextField(label: 'Not'),
            MButton(
              label: 'ileri',
              onPressed: () => SheetController.of(context).push(
                SheetPage(title: 'Alt', builder: (_) => const Text('ikinci')),
              ),
            ),
          ],
        ),
      ),
    );
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();
    final field = t.widget<EditableText>(
      find.byType(EditableText, skipOffstage: false),
    );
    for (var i = 0; i < 8; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(field.focusNode.hasFocus, isFalse, reason: 'tab $i');
    }
  });

  testWidgets('a page keeps its scroll position while covered', (t) async {
    await open(
      t,
      page: SheetPage(
        title: 'Uzun form',
        builder: (context) => Column(
          children: [
            for (var i = 0; i < 30; i++)
              SizedBox(height: 50, child: Text('satır $i')),
            MButton(
              label: 'ileri',
              onPressed: () => SheetController.of(context).push(
                SheetPage(title: 'Alt', builder: (_) => const Text('ikinci')),
              ),
            ),
          ],
        ),
      ),
    );
    await t.ensureVisible(find.text('ileri'));
    await t.pumpAndSettle();
    final before = t.getTopLeft(find.text('ileri')).dy;
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();
    expect(
      t.getSize(find.byKey(sheet)).height,
      lessThan(200),
      reason: 'a short page makes a short sheet',
    );
    await t.tap(find.byKey(back));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('ileri')).dy, closeTo(before, 0.5));
  });

  testWidgets('pops several pages at once, or closes', (t) async {
    SheetPage page(int n) => SheetPage(
      title: 'Sayfa $n',
      builder: (context) => Column(
        children: [
          Text('sayfa $n'),
          MButton(
            label: 'ileri $n',
            onPressed: () => SheetController.of(context).push(page(n + 1)),
          ),
          MButton(
            label: 'iki geri $n',
            onPressed: () => SheetController.of(context).pop(2),
          ),
        ],
      ),
    );
    await open(t, page: page(1));
    await t.tap(find.text('ileri 1'));
    await t.pumpAndSettle();
    await t.tap(find.text('ileri 2'));
    await t.pumpAndSettle();
    await t.tap(find.text('iki geri 3'));
    // The page in between is not seen on the way.
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(find.text('sayfa 2'), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('sayfa 1'), findsOneWidget);
    await t.tap(find.text('ileri 1'));
    await t.pumpAndSettle();
    await t.tap(find.text('iki geri 2'));
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
  });

  group('replace', () {
    SheetPage page(int n, {int pages = 1}) => SheetPage(
      title: 'Sayfa $n',
      builder: (context) => Column(
        children: [
          Text('sayfa $n'),
          const TextField(),
          MButton(
            label: 'ileri $n',
            onPressed: () => SheetController.of(context).push(page(n + 1)),
          ),
          MButton(
            label: 'yerine $n',
            onPressed: () =>
                SheetController.of(context).replace(page(n + 10), pages: pages),
          ),
        ],
      ),
    );

    testWidgets('puts a page where the last one was', (t) async {
      await open(t, page: page(1));
      await t.tap(find.text('ileri 1'));
      await t.pumpAndSettle();
      await t.showKeyboard(find.byType(TextField));
      await t.tap(find.text('yerine 2'));
      await t.pumpAndSettle();
      expect(find.text('sayfa 12'), findsOneWidget);
      expect(find.text('Sayfa 12'), findsOneWidget);
      expect(find.text('sayfa 2', skipOffstage: false), findsNothing);
      // The field that had the focus is gone.
      expect(t.testTextInput.isVisible, isFalse);
      await t.tap(find.byKey(back));
      await t.pumpAndSettle();
      expect(find.text('sayfa 1'), findsOneWidget);
    });

    testWidgets('the only page, so that back closes the sheet', (t) async {
      await open(t, page: page(1));
      await t.tap(find.text('yerine 1'));
      await t.pumpAndSettle();
      expect(find.text('sayfa 11'), findsOneWidget);
      expect(find.byKey(back), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(sheet), findsNothing);
    });

    testWidgets('several pages by one', (t) async {
      await open(t, page: page(1));
      await t.tap(find.text('ileri 1'));
      await t.pumpAndSettle();
      final controller = SheetController.of(t.element(find.text('sayfa 2')));
      controller.push(page(3));
      await t.pumpAndSettle();
      controller.replace(page(4), pages: 2);
      // The page in between is not seen on the way.
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(find.text('sayfa 2'), findsNothing);
      await t.pumpAndSettle();
      expect(find.text('sayfa 4'), findsOneWidget);
      await t.tap(find.byKey(back));
      await t.pumpAndSettle();
      expect(find.text('sayfa 1'), findsOneWidget);
      controller.replace(page(5), pages: 3);
      await t.pumpAndSettle();
      expect(find.text('sayfa 5'), findsOneWidget);
      expect(find.byKey(back), findsNothing);
    });
  });

  testWidgets('a page can take going back into its own hands', (t) async {
    var asked = 0;
    await open(t);
    final controller = SheetController.of(t.element(find.text('içerik')));
    controller.push(
      SheetPage(
        title: 'Soran',
        onBack: () => asked++,
        builder: (_) => const Text('soran'),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(back));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(asked, 2);
    expect(find.text('soran'), findsOneWidget);
    controller.pop();
    await t.pumpAndSettle();
    expect(asked, 2);
    expect(find.text('içerik'), findsOneWidget);
  });

  testWidgets('system back pops the page, then closes', (t) async {
    await open(t);
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('içerik'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('opening twice shows one sheet', (t) async {
    await open(t, settle: false);
    await t.tap(find.text('Aç'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsOneWidget);
    await t.tapAt(const Offset(195, 30));
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsOneWidget);
  });

  testWidgets('the keyboard does not cover the content', (t) async {
    await open(t, page: longPage());
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await t.pumpAndSettle();
    expect(t.getBottomLeft(find.byKey(sheet)).dy, lessThanOrEqualTo(544));
    expect(t.getTopLeft(find.byKey(sheet)).dy, greaterThanOrEqualTo(24));
  });

  testWidgets('reduce motion does not translate', (t) async {
    await open(t, reduceMotion: true, settle: false);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final during = t.getTopLeft(find.byKey(sheet)).dy;
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byKey(sheet)).dy, closeTo(during, 0.5));
  });

  testWidgets('returns the closed result', (t) async {
    await open(t);
    await t.tap(find.text('bitir'));
    await t.pumpAndSettle();
    expect(results, ['tamam']);
  });

  testWidgets('a page header replaces the title', (t) async {
    await open(
      t,
      page: SheetPage(
        title: 'T',
        header: (_) => const Text('H'),
        builder: (_) => const Text('gövde'),
      ),
    );
    expect(find.text('H'), findsOneWidget);
    expect(find.text('T'), findsNothing);
    expect(find.bySemanticsLabel('T'), findsOneWidget);
  });

  testWidgets('padded: false spans the full sheet width', (t) async {
    await open(
      t,
      page: SheetPage(
        title: 'T',
        padded: false,
        builder: (_) => const SizedBox(
          key: Key('fullBleed'),
          width: double.infinity,
          height: 40,
        ),
      ),
    );
    expect(
      t.getSize(find.byKey(const Key('fullBleed'))).width,
      t.getSize(find.byKey(sheet)).width,
    );
  });

  testWidgets('close during the exit leaves the page underneath', (t) async {
    late SheetController controller;
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => MButton(
            label: 'Aç',
            onPressed: () => showMelfiSheet<void>(
              context,
              SheetPage(
                title: 'T',
                builder: (context) {
                  controller = SheetController.of(context);
                  return const Text('İçerik');
                },
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();

    controller.close<void>();
    await t.pump(const Duration(milliseconds: 100));
    controller.close<void>();
    await t.pumpAndSettle();

    expect(t.takeException(), isNull);
    expect(find.text('Aç'), findsOneWidget);
    expect(find.text('İçerik'), findsNothing);
  });
}
