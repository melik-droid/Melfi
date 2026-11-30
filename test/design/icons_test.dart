import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/design/icons.g.dart';

void main() {
  test('every listed icon is generated with the font codepoint', () {
    final names = File('tool/lucide/icons.txt')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty);
    final info = jsonDecode(
      File('tool/lucide/info.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final src = File('lib/design/icons.g.dart').readAsStringSync();
    expect(names.length, 30);
    for (final name in names) {
      final hex = (info[name]['encodedCode'] as String).substring(1);
      final camel = name
          .split('-')
          .indexed
          .map(
            (e) => e.$1 == 0 ? e.$2 : e.$2[0].toUpperCase() + e.$2.substring(1),
          )
          .join();
      expect(
        src,
        matches(
          RegExp(
            'IconData $camel =\\s*IconData\\(\\s*0x$hex,\\s*fontFamily: .Lucide.',
          ),
        ),
        reason: name,
      );
    }
    expect(Lu.house.fontFamily, 'Lucide');
  });
}
