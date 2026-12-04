import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

BoxDecoration _decoration(WidgetTester t, Type type) {
  final box = t.widget<DecoratedBox>(
    find
        .descendant(of: find.byType(type), matching: find.byType(DecoratedBox))
        .first,
  );
  return box.decoration as BoxDecoration;
}

Widget _sized(Widget child) => SizedBox(width: 200, height: 100, child: child);

void main() {
  testWidgets('a plain tile is the card colour with a soft shadow in light', (
    t,
  ) async {
    await t.pumpWidget(host(_sized(const Tile(child: SizedBox.expand()))));
    final d = _decoration(t, Tile);
    expect(d.color, MelfiColors.light.card);
    expect(d.boxShadow, hasLength(2));
    expect(d.border, isNull);
    expect(d.borderRadius, BorderRadius.circular(Radii.tile));
  });

  testWidgets('a plain tile has a line and no shadow in dark', (t) async {
    await t.pumpWidget(
      host(
        _sized(const Tile(child: SizedBox.expand())),
        brightness: Brightness.dark,
      ),
    );
    final d = _decoration(t, Tile);
    expect(d.color, MelfiColors.dark.card);
    expect(d.boxShadow ?? const [], isEmpty);
    expect((d.border! as Border).top.color, MelfiColors.dark.tileLine);
  });

  testWidgets('a tray tile is the tray colour with no shadow', (t) async {
    await t.pumpWidget(
      host(_sized(const Tile(kind: TileKind.tray, child: SizedBox.expand()))),
    );
    final d = _decoration(t, Tile);
    expect(d.color, MelfiColors.light.tray);
    expect(d.boxShadow ?? const [], isEmpty);
    expect(d.border, isNull);
  });

  testWidgets('an inner card is the inner colour', (t) async {
    await t.pumpWidget(host(_sized(const InnerCard(child: SizedBox.expand()))));
    final d = _decoration(t, InnerCard);
    expect(d.color, MelfiColors.light.inner);
    expect(d.borderRadius, BorderRadius.circular(Radii.inner));
  });

  testWidgets('a half tile has the smaller radius', (t) async {
    await t.pumpWidget(
      host(_sized(const Tile(half: true, child: SizedBox.expand()))),
    );
    expect(
      _decoration(t, Tile).borderRadius,
      BorderRadius.circular(Radii.tileHalf),
    );
  });

  testWidgets('a tile does not react to hover', (t) async {
    await t.pumpWidget(host(_sized(const Tile(child: SizedBox.expand()))));
    final before = _decoration(t, Tile);
    final rect = t.getRect(find.byType(Tile));
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(rect.center);
    await t.pump(const Duration(milliseconds: 500));
    expect(_decoration(t, Tile), before);
    expect(t.getRect(find.byType(Tile)), rect);
    final regions = t.widgetList<MouseRegion>(
      find.descendant(
        of: find.byType(Tile),
        matching: find.byType(MouseRegion),
      ),
    );
    expect(regions.where((r) => r.onEnter != null), isEmpty);
  });

  testWidgets(
    'content with its own background stays inside the rounded corner',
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
              child: Tile(
                kind: TileKind.tray,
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
      int alphaAt(double x, double y) => bytes.getUint8(
        ((y * ratio).floor() * image.width + (x * ratio).floor()) * 4 + 3,
      );
      expect(alphaAt(1, 1), 0);
      expect(alphaAt(199, 99), 0);
      expect(alphaAt(100, 50), 255);
      image.dispose();
    },
  );

  testWidgets('a tile with an order enters with its page', (t) async {
    await t.pumpWidget(
      host(
        EntranceHost(
          mode: EntranceMode.lively,
          child: Column(
            children: [
              _sized(const Tile(order: 3, child: SizedBox.expand())),
              _sized(const Tile(child: SizedBox.expand())),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(Enter), findsOneWidget);
    expect(t.widget<Enter>(find.byType(Enter)).order, 3);
  });

  testWidgets('an accent tile is accentSoft', (t) async {
    await t.pumpWidget(
      host(_sized(const Tile(kind: TileKind.accent, child: SizedBox.expand()))),
    );
    final d = _decoration(t, Tile);
    expect(d.color, MelfiColors.light.accentSoft);
    expect(d.boxShadow ?? const [], isEmpty);
    expect(d.border, isNull);
  });

  testWidgets('a pair is as tall as its taller side', (t) async {
    await t.pumpWidget(
      host(
        const SizedBox(
          width: 300,
          child: TilePair(
            start: Tile(key: Key('a'), child: SizedBox(height: 40)),
            end: Tile(key: Key('b'), child: SizedBox(height: 90)),
          ),
        ),
      ),
    );
    final a = t.getRect(find.byKey(const Key('a')));
    final b = t.getRect(find.byKey(const Key('b')));
    expect(a.height, b.height);
    expect(b.left - a.right, 10);
  });

  testWidgets('a pair with one side is full width', (t) async {
    await t.pumpWidget(
      host(
        const SizedBox(
          width: 300,
          child: TilePair(
            start: Tile(key: Key('a'), child: SizedBox(height: 40)),
            end: null,
          ),
        ),
      ),
    );
    expect(t.getSize(find.byKey(const Key('a'))).width, 300);
  });

  testWidgets('a pair may hold a LayoutBuilder', (t) async {
    await t.pumpWidget(
      host(
        SizedBox(
          width: 300,
          child: TilePair(
            start: const Tile(key: Key('a'), child: SizedBox(height: 40)),
            end: Tile(
              key: const Key('b'),
              child: LayoutBuilder(
                builder: (context, box) =>
                    SizedBox(width: box.maxWidth, height: 90),
              ),
            ),
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    final a = t.getRect(find.byKey(const Key('a')));
    final b = t.getRect(find.byKey(const Key('b')));
    expect(a.height, b.height);
    expect(a.width, b.width);
  });

  testWidgets('a pair grows when its shorter side grows', (t) async {
    late StateSetter grow;
    var height = 40.0;
    await t.pumpWidget(
      host(
        SizedBox(
          width: 300,
          child: TilePair(
            start: Tile(
              key: const Key('a'),
              child: StatefulBuilder(
                builder: (context, setState) {
                  grow = setState;
                  return SizedBox(height: height);
                },
              ),
            ),
            end: const Tile(key: Key('b'), child: SizedBox(height: 90)),
          ),
        ),
      ),
    );
    final before = t.getSize(find.byKey(const Key('b'))).height;
    grow(() => height = 140);
    await t.pump();
    expect(t.takeException(), isNull);
    final a = t.getSize(find.byKey(const Key('a'))).height;
    final b = t.getSize(find.byKey(const Key('b'))).height;
    expect(a, b);
    // The taller side now: 140 plus the tile's padding.
    expect(b, before - 90 + 140);
  });
}
