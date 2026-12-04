import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/wallet/top_pull.dart';

import '../../support/host.dart';

void main() {
  late ScrollController scroll;
  var starts = 0;

  Future<void> pump(
    WidgetTester t, {
    double offset = 0,
    bool up = false,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    starts = 0;
    scroll = ScrollController(initialScrollOffset: offset);
    addTearDown(scroll.dispose);
    await t.pumpWidget(
      host(
        ListView(
          controller: scroll,
          children: [
            Builder(
              builder: (context) => RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: {
                  TopPullRecognizer:
                      GestureRecognizerFactoryWithHandlers<TopPullRecognizer>(
                        () => TopPullRecognizer(
                          atTop: () => pageAtTop(context),
                          up: () => up,
                        ),
                        (r) => r.onStart = (_) => starts++,
                      ),
                },
                child: const SizedBox(key: Key('pull'), height: 300),
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
  }

  testWidgets('claims a downward drag while the page is at the top', (t) async {
    await pump(t);
    await t.drag(find.byKey(const Key('pull')), const Offset(0, 100));
    await t.pump();
    expect(starts, 1);
    expect(scroll.offset, 0);
  });

  testWidgets('leaves an upward drag to the page', (t) async {
    await pump(t);
    await t.drag(find.byKey(const Key('pull')), const Offset(0, -100));
    await t.pump();
    expect(starts, 0);
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('leaves every drag to the page when it is scrolled down', (
    t,
  ) async {
    await pump(t, offset: 150);
    await t.drag(find.byKey(const Key('pull')), const Offset(0, 60));
    await t.pump();
    expect(starts, 0);
    expect(scroll.offset, lessThan(150));
  });

  testWidgets('claims an upward drag when the stack may take one', (t) async {
    await pump(t, up: true);
    await t.drag(find.byKey(const Key('pull')), const Offset(0, -100));
    await t.pump();
    expect(starts, 1);
    expect(scroll.offset, 0);
  });

  testWidgets('an upward-only claim leaves a downward drag to the page', (
    t,
  ) async {
    await pump(t, offset: 150, up: true);
    await t.drag(find.byKey(const Key('pull')), const Offset(0, 60));
    await t.pump();
    expect(starts, 0);
    expect(scroll.offset, lessThan(150));
  });

  testWidgets('pageAtBottom is true only at the end of the page', (t) async {
    late BuildContext inner;
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await t.pumpWidget(
      host(
        SingleChildScrollView(
          controller: controller,
          child: Column(
            children: [
              Builder(
                builder: (context) {
                  inner = context;
                  return const SizedBox(height: 300);
                },
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    );
    expect(pageAtBottom(inner), isFalse);
    controller.jumpTo(controller.position.maxScrollExtent);
    await t.pump();
    expect(pageAtBottom(inner), isTrue);
  });

  testWidgets('pageAtTop is true without a scrollable above', (t) async {
    late bool top;
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) {
            top = pageAtTop(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(top, isTrue);
  });
}
