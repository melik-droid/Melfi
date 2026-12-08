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
    for (final name in ['lockup-light', 'lockup-dark']) {
      final (width, height, alpha) = png('assets/brand/$name.png');
      expect((height, alpha), (96, true), reason: name);
      expect(width, greaterThan(height * 3), reason: name);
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

  testWidgets('app icons are the white mark on cobalt', (t) async {
    await t.runAsync(() async {
      // (file, x of the left stave), both measured at mid height.
      for (final (path, stave) in [
        (
          'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
          281,
        ),
        ('web/icons/Icon-maskable-512.png', 148),
      ]) {
        final codec = await ui.instantiateImageCodec(
          File(path).readAsBytesSync(),
        );
        final image = (await codec.getNextFrame()).image;
        final data = (await image.toByteData())!;
        List<int> pixel(int x, int y) => [
          for (var i = 0; i < 3; i++)
            data.getUint8((y * image.width + x) * 4 + i),
        ];
        // #2D5BE3, allowing for the lossy alpha-removal round trip.
        for (final (i, expected) in [0x2D, 0x5B, 0xE3].indexed) {
          expect(pixel(0, 0)[i], closeTo(expected, 4), reason: path);
        }
        for (final channel in pixel(stave, image.height ~/ 2)) {
          expect(channel, greaterThan(250), reason: path);
        }
      }
    });
  });

  test('the web page is dark before the app loads in a dark system', () {
    final index = File('web/index.html').readAsStringSync();
    expect(
      index,
      matches(
        RegExp(
          r'prefers-color-scheme:\s*dark\)\s*\{[^}]*background:\s*#0E0F12',
        ),
      ),
    );
    expect(index, matches(RegExp(r'background:\s*#FCFCFD')));
  });

  test('the iOS launch screen follows the system theme', () {
    final storyboard = File('ios/Runner/Base.lproj/LaunchScreen.storyboard')
        .readAsStringSync();
    expect(
      storyboard,
      contains('<color key="backgroundColor" name="LaunchBackground"/>'),
    );
    expect(storyboard, contains('<namedColor name="LaunchBackground">'));
    final colors =
        (jsonDecode(
              File(
                'ios/Runner/Assets.xcassets/LaunchBackground.colorset/Contents.json',
              ).readAsStringSync(),
            ) as Map<String, dynamic>)['colors']
            as List;
    Map<String, dynamic> components(bool dark) =>
        (colors.singleWhere((c) => (c['appearances'] != null) == dark)['color']
                as Map<String, dynamic>)['components']
            as Map<String, dynamic>;
    expect(components(false)['red'], '0xFC');
    expect(components(true)['red'], '0x0E');
    expect(components(true)['blue'], '0x12');
  });

  test('Android 8+ gets an adaptive icon on cobalt, with a themed layer', () {
    const res = 'android/app/src/main/res';
    final icon = File('$res/mipmap-anydpi-v26/ic_launcher.xml')
        .readAsStringSync();
    expect(icon, contains('<adaptive-icon'));
    expect(icon, contains('@color/ic_launcher_background'));
    expect(icon, contains('@drawable/ic_launcher_foreground'));
    expect(icon, contains('@drawable/ic_launcher_monochrome'));
    expect(
      File('$res/values/colors.xml').readAsStringSync(),
      contains('<color name="ic_launcher_background">#2D5BE3</color>'),
    );
  });

  test('the adaptive layers stay inside the safe circle', () {
    for (final name in ['foreground', 'monochrome']) {
      final xml = File(
        'android/app/src/main/res/drawable/ic_launcher_$name.xml',
      ).readAsStringSync();
      double value(String key) => double.parse(
        RegExp('android:$key="([^"]+)"').firstMatch(xml)!.group(1)!,
      );
      final path = RegExp('android:pathData="([^"]+)"')
          .firstMatch(xml)!
          .group(1)!;
      final points = RegExp(r'([\d.]+) ([\d.]+)').allMatches(path);
      expect(points.length, greaterThan(20), reason: name);
      for (final point in points) {
        final dx =
            double.parse(point.group(1)!) * value('scaleX') +
            value('translateX') -
            54;
        final dy =
            double.parse(point.group(2)!) * value('scaleY') +
            value('translateY') -
            54;
        // Android guarantees the middle 66 of 108 dp.
        expect(dx * dx + dy * dy, lessThanOrEqualTo(33 * 33), reason: name);
      }
    }
  });

  test('the status bar icon is the small cut of the mark', () {
    final small = RegExp(r' d="([^"]+)"')
        .firstMatch(
          File('docs/design/logo/melfi/symbol/melfi-symbol-small-color.svg')
              .readAsStringSync(),
        )!
        .group(1)!;
    expect(
      File('android/app/src/main/res/drawable/ic_stat_melfi.xml')
          .readAsStringSync(),
      contains('android:pathData="$small"'),
    );
  });

  test('Android launcher icons exist at every density', () {
    const sizes = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    final source = File('docs/design/logo/melfi/icons/app-icon.svg')
        .readAsStringSync();
    expect(source, contains('fill="#2D5BE3"'));
    sizes.forEach((density, size) {
      final path = 'android/app/src/main/res/mipmap-$density/ic_launcher.png';
      expect(png(path).$1, size, reason: density);
    });
  });
}
