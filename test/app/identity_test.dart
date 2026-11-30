import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// (width, height, has alpha) from a PNG header.
(int, int, bool) png(String path) {
  final bytes = File(path).readAsBytesSync();
  int at(int i) =>
      (bytes[i] << 24) |
      (bytes[i + 1] << 16) |
      (bytes[i + 2] << 8) |
      bytes[i + 3];
  final colorType = bytes[25];
  return (at(16), at(20), colorType == 4 || colorType == 6);
}

void main() {
  test('the web manifest names Melfi', () {
    final manifest = jsonDecode(
      File('web/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(manifest['name'], 'Melfi');
    expect(manifest['description'], 'Gelir ve gider takibi');
    expect(manifest['background_color'], '#FCFCFD');
    expect(manifest['theme_color'], '#FCFCFD');
    for (final icon in manifest['icons'] as List) {
      final size = int.parse((icon['sizes'] as String).split('x').first);
      expect(png('web/${icon['src']}').$1, size, reason: '${icon['src']}');
    }
  });

  test('platform names are Melfi', () {
    expect(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      contains('android:label="Melfi"'),
    );
    final index = File('web/index.html').readAsStringSync();
    expect(
      index,
      contains('name="apple-mobile-web-app-title" content="Melfi"'),
    );
    expect(index, contains('content="Gelir ve gider takibi"'));
  });

  test('the in-app marks are 96 px with transparency', () {
    for (final name in ['mark-light', 'mark-dark']) {
      expect(png('assets/brand/$name.png'), (96, 96, true), reason: name);
    }
  });

  test('iOS icons have the listed pixel size and no alpha', () {
    const dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final images =
        (jsonDecode(File('$dir/Contents.json').readAsStringSync())
                as Map<String, dynamic>)['images']
            as List;
    for (final image in images) {
      final points = double.parse((image['size'] as String).split('x').first);
      final scale = int.parse((image['scale'] as String).replaceAll('x', ''));
      final pixels = (points * scale).round();
      expect(png('$dir/${image['filename']}'), (
        pixels,
        pixels,
        false,
      ), reason: '${image['filename']}');
    }
  });

  testWidgets('app icons are the dark crowned m', (t) async {
    await t.runAsync(() async {
      for (final path in [
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
        'web/icons/Icon-maskable-512.png',
      ]) {
        final codec = await ui.instantiateImageCodec(
          File(path).readAsBytesSync(),
        );
        final image = (await codec.getNextFrame()).image;
        final data = (await image.toByteData())!;
        final corner = [data.getUint8(0), data.getUint8(1), data.getUint8(2)];
        // #0E0F12, allowing for the lossy alpha-removal round trip.
        for (final (i, expected) in [0x0E, 0x0F, 0x12].indexed) {
          expect(corner[i], closeTo(expected, 3), reason: path);
        }
      }
    });
  });

  test('Android launcher icons exist at every density', () {
    const sizes = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    final source = File('assets/brand/app-icon.svg').readAsStringSync();
    expect(source, contains('fill="#7D9BFF"'));
    sizes.forEach((density, size) {
      final path = 'android/app/src/main/res/mipmap-$density/ic_launcher.png';
      expect(png(path).$1, size, reason: density);
    });
  });
}
