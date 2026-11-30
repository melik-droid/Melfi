import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  testWidgets('a mouse drag scrolls the strip', (t) async {
    t.view.physicalSize = const Size(390, 400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      host(
        SizedBox(
          width: 390,
          child: HStrip(
            children: [
              for (var i = 0; i < 20; i++)
                SizedBox(
                  key: ValueKey('box-$i'),
                  width: 100,
                  height: 44,
                  child: Text('kutu $i'),
                ),
            ],
          ),
        ),
      ),
    );

    final first = find.byKey(const ValueKey('box-0'));
    expect(t.getTopLeft(first).dx, greaterThanOrEqualTo(0));

    final gesture = await t.startGesture(
      const Offset(350, 200),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-300, 0));
    await gesture.up();
    await t.pumpAndSettle();

    expect(t.getTopLeft(first).dx, lessThan(0));
  });
}
