import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/format/text.dart';

void main() {
  test('lowercases the Turkish way', () {
    expect(trLower('IŞIK İNCE'), 'ışık ince');
    expect(trLower('MİGROS'), 'migros');
    expect(trLower('Market'), 'market');
  });
}
