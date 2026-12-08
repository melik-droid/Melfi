import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

void main() {
  const sheet = Key('sheet');
  const back = Key('sheetBack');

  late ValueNotifier<double> extra;

  SheetPage second() => SheetPage(
    title: 'İki',
    builder: (_) => const SizedBox(height: 400, child: Text('ikinci')),
  );

  SheetPage first() => SheetPage(
    title: 'Bir',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const TextField(),
        ValueListenableBuilder(
          valueListenable: extra,
          builder: (_, height, _) => SizedBox(height: height),
        ),
        MButton(
          label: 'ileri',
          onPressed: () => SheetController.of(context).push(second()),
        ),
      ],
    ),
  );

  Future<void> open(
    WidgetTester t, {
    bool reduceMotion = false,
    bool wide = false,
  }) async {
    extra = ValueNotifier(0);
    t.view.physicalSize = wide ? const Size(1280, 800) : const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        builder: (context, app) => WideLayout(
          allowed: wide,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: app!,
          ),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => MButton(
              label: 'Aç',
              onPressed: () => showMelfiSheet<void>(context, first()),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
  }

  double height(WidgetTester t) => t.getSize(find.byKey(sheet)).height;

  Future<void> forward(WidgetTester t, [int ms = 0]) async {
    await t.tap(find.text('ileri'));
    await t.pump();
    if (ms > 0) await t.pump(Duration(milliseconds: ms));
  }

  Future<void> backward(WidgetTester t, [int ms = 0]) async {
    await t.tap(find.byKey(back));
    await t.pump();
    if (ms > 0) await t.pump(Duration(milliseconds: ms));
  }

  double opacityOf(WidgetTester t, String text) => t
      .widget<Opacity>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  testWidgets('height moves between pages', (t) async {
    await open(t);
    final small = height(t);
    await forward(t, 100);
    final mid = height(t);
    await t.pumpAndSettle();
    final tall = height(t);
    expect(tall, greaterThan(small + 100));
    expect(mid, greaterThan(small));
    expect(mid, lessThan(tall));

    await backward(t, 100);
    expect(height(t), lessThan(tall));
    expect(height(t), greaterThan(small));
    await t.pumpAndSettle();
    expect(height(t), small);
  });

  testWidgets('incoming page starts shifted, right on push, left on pop', (
    t,
  ) async {
    await open(t);
    final home = t.getTopLeft(find.byType(TextField)).dx;
    await forward(t);
    final start = t.getTopLeft(find.text('ikinci')).dx;
    expect(opacityOf(t, 'ikinci'), 0);
    await t.pumpAndSettle();
    expect(start - t.getTopLeft(find.text('ikinci')).dx, Motion.pageShift);

    await backward(t);
    expect(t.getTopLeft(find.byType(TextField)).dx, home - Motion.pageShift);
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byType(TextField)).dx, home);
  });

  testWidgets('outgoing page shows while it fades and ignores taps', (t) async {
    await open(t);
    await forward(t, 60);
    expect(find.text('ileri'), findsOneWidget);
    final out = t.widget<Opacity>(
      find
          .ancestor(of: find.byType(TextField), matching: find.byType(Opacity))
          .first,
    );
    expect(out.opacity, lessThan(1));
    expect(find.text('ileri').hitTestable(), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('ileri'), findsNothing);
  });

  testWidgets('popped page is gone after the fade', (t) async {
    await open(t);
    await forward(t);
    await t.pumpAndSettle();
    await backward(t, 60);
    expect(find.text('ikinci'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('ikinci', skipOffstage: false), findsNothing);
  });

  testWidgets('typed text survives push and pop', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'migros');
    await forward(t);
    await t.pumpAndSettle();
    await backward(t);
    await t.pumpAndSettle();
    expect(find.text('migros'), findsOneWidget);
  });

  testWidgets('back twice fast settles on the first page', (t) async {
    await open(t);
    await forward(t);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump(const Duration(milliseconds: 40));
    await t.pumpAndSettle();
    expect(find.text('ileri'), findsOneWidget);
    expect(find.byKey(back), findsNothing);
    await forward(t, 40);
    await backward(t, 40);
    await forward(t, 40);
    await backward(t);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('ileri'), findsOneWidget);
    expect(find.text('ikinci', skipOffstage: false), findsNothing);
  });

  testWidgets('close during a transition closes cleanly', (t) async {
    await open(t);
    await forward(t, 80);
    await t.tap(find.bySemanticsLabel('Kapat').last);
    await t.pumpAndSettle();
    expect(find.byKey(sheet), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a height change inside a page is followed at once', (t) async {
    await open(t);
    final small = height(t);
    extra.value = 120;
    await t.pump();
    await t.pump();
    expect(height(t), small + 120);
    // Also after a page change has finished.
    await forward(t);
    await t.pumpAndSettle();
    await backward(t);
    await t.pumpAndSettle();
    extra.value = 0;
    await t.pump();
    await t.pump();
    expect(height(t), small);
  });

  testWidgets('reduced motion is instant', (t) async {
    await open(t, reduceMotion: true);
    final small = height(t);
    await forward(t);
    await t.pump();
    expect(find.text('ileri'), findsNothing);
    expect(height(t), greaterThan(small + 100));
    expect(opacityOf(t, 'ikinci'), 1);
  });

  testWidgets('wide dialog stays centred while its height moves', (t) async {
    await open(t, wide: true);
    await forward(t, 100);
    expect(t.getRect(find.byKey(sheet)).center.dy, 400);
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(sheet)).center.dy, 400);
  });
}
