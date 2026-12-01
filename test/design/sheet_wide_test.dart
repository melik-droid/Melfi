import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

const sheet = Key('sheet');

SheetPage page([SheetPlacement placement = SheetPlacement.dialog]) => SheetPage(
  title: 'Ayarlar',
  placement: placement,
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 200, child: TextField()),
      MButton(
        label: 'ileri',
        onPressed: () => SheetController.of(context).push(
          SheetPage(title: 'Görünüm', builder: (_) => const Text('ikinci')),
        ),
      ),
    ],
  ),
);

void main() {
  Future<void> open(
    WidgetTester t, {
    SheetPage? root,
    Size size = const Size(1280, 800),
    bool allowed = true,
    bool layout = true,
    bool reduceMotion = false,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        builder: (context, app) {
          final child = MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: app!,
          );
          return layout ? WideLayout(allowed: allowed, child: child) : child;
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => MButton(
              label: 'Aç',
              onPressed: () => showMelfiSheet<void>(context, root ?? page()),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
  }

  testWidgets('dialog is centred and 460 wide', (t) async {
    await open(t);

    final rect = t.getRect(find.byKey(sheet));
    expect(rect.width, 460);
    expect(rect.center.dx, 640);
    expect(rect.center.dy, 400);
  });

  testWidgets('a tall dialog stays inside the window', (t) async {
    await open(
      t,
      root: SheetPage(
        title: 'Uzun',
        builder: (_) => const SizedBox(height: 2000),
      ),
    );

    final rect = t.getRect(find.byKey(sheet));
    expect(rect.top, 16);
    expect(rect.bottom, 784);
    expect(t.takeException(), isNull);
  });

  testWidgets('panel sits 12 from the right and fills the height', (t) async {
    await open(t, root: page(SheetPlacement.panel));

    expect(
      t.getRect(find.byKey(sheet)),
      const Rect.fromLTRB(908, 12, 1268, 788),
    );
  });

  testWidgets('a pushed page keeps the panel', (t) async {
    await open(t, root: page(SheetPlacement.panel));
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();

    expect(t.getRect(find.byKey(sheet)).right, 1268);
  });

  testWidgets('no handle when wide', (t) async {
    await open(t);

    expect(find.byKey(const Key('sheetHandle')), findsNothing);
  });

  testWidgets('dragging the header down does not close it', (t) async {
    await open(t);
    await t.drag(find.text('Ayarlar'), const Offset(0, 500));
    await t.pumpAndSettle();

    expect(find.byKey(sheet), findsOneWidget);
    expect(t.getRect(find.byKey(sheet)).center.dy, 400);
  });

  testWidgets('reduced motion draws it in place at once', (t) async {
    await open(t, reduceMotion: true);

    expect(t.getRect(find.byKey(sheet)).center, const Offset(640, 400));
    expect(
      find.ancestor(
        of: find.byKey(sheet),
        matching: find.byType(ScaleTransition),
      ),
      findsNothing,
    );
  });

  testWidgets('escape closes the root page', (t) async {
    await open(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();

    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('escape on a pushed page goes back one page', (t) async {
    await open(t);
    await t.tap(find.text('ileri'));
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();

    expect(find.byKey(sheet), findsOneWidget);
    expect(find.text('ikinci'), findsNothing);
    expect(find.text('ileri'), findsOneWidget);
  });

  testWidgets('click on the barrier closes', (t) async {
    await open(t, root: page(SheetPlacement.panel));
    await t.tapAt(const Offset(100, 400));
    await t.pumpAndSettle();

    expect(find.byKey(sheet), findsNothing);
  });

  for (final (name, size, allowed, layout) in const [
    ('a narrow view', Size(500, 800), true, true),
    ('a phone app', Size(1280, 800), false, true),
    ('no WideLayout', Size(1280, 800), true, false),
  ]) {
    testWidgets('$name shows the bottom sheet', (t) async {
      await open(t, size: size, allowed: allowed, layout: layout);

      expect(t.getRect(find.byKey(sheet)).bottom, size.height);
      expect(find.byKey(const Key('sheetHandle')), findsOneWidget);
    });
  }

  testWidgets('typed text survives crossing the breakpoint', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'migros');

    t.view.physicalSize = const Size(500, 800);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sheetHandle')), findsOneWidget);
    expect(find.text('migros'), findsOneWidget);

    t.view.physicalSize = const Size(1280, 800);
    await t.pumpAndSettle();
    expect(find.text('migros'), findsOneWidget);
    expect(find.byKey(sheet), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
