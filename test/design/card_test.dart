import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  testWidgets(
    'content with its own background stays inside the rounded border',
    (t) async {
      const ratio = 4.0;
      const key = Key('shot');
      await t.pumpWidget(
        host(
          const RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 200,
              height: 100,
              child: MCard(
                padding: EdgeInsets.zero,
                child: ColoredBox(
                  color: Color(0xFFFF0000),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );

      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
      late final ui.Image image;
      late final ByteData bytes;
      await t.runAsync(() async {
        image = await boundary.toImage(pixelRatio: ratio);
        bytes = (await image.toByteData())!;
      });

      Color at(double x, double y) {
        final i = ((y * ratio).floor() * image.width + (x * ratio).floor()) * 4;
        return Color.fromARGB(
          bytes.getUint8(i + 3),
          bytes.getUint8(i),
          bytes.getUint8(i + 1),
          bytes.getUint8(i + 2),
        );
      }

      // The middle of the 1 px border, half way round each corner.
      const r = Radii.card;
      const near = r - (r - 0.5) * 0.7071;
      for (final (x, y) in [
        (near, near),
        (200 - near, near),
        (near, 100 - near),
        (200 - near, 100 - near),
      ]) {
        expect(at(x, y), MelfiColors.light.line, reason: 'corner at $x, $y');
      }
      // The content still fills the card.
      expect(at(100, 50), const Color(0xFFFF0000));
      image.dispose();
    },
  );
}
