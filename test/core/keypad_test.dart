import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/format/keypad.dart';

void main() {
  test('digits replace a lone zero and stop at seven whole digits', () {
    expect(pressKey('', '0'), '0');
    expect(pressKey('0', '5'), '5');
    expect(pressKey('0', '0'), '0');
    expect(pressKey('12', '3'), '123');
    expect(pressKey('1234567', '8'), '1234567');
  });

  test('one comma, at most two decimals', () {
    expect(pressKey('', ','), '0,');
    expect(pressKey('12', ','), '12,');
    expect(pressKey('12,', ','), '12,');
    expect(pressKey('12,3', '4'), '12,34');
    expect(pressKey('12,34', '5'), '12,34');
    expect(pressKey('1234567,8', '9'), '1234567,89');
  });

  test('delete takes the last character', () {
    expect(pressKey('12,', 'del'), '12');
    expect(pressKey('12', 'del'), '1');
    expect(pressKey('', 'del'), '');
  });

  test('typed text becomes kuruş', () {
    expect(typedKurus(''), 0);
    expect(typedKurus('0,'), 0);
    expect(typedKurus('12'), 1200);
    expect(typedKurus('12,5'), 1250);
    expect(typedKurus('12,05'), 1205);
    expect(typedKurus('1234567,89'), 123456789);
  });

  test('typed text is shown with grouping and the comma', () {
    expect(typedText(''), '₺0');
    expect(typedText('1234,5'), '₺1.234,5');
    expect(typedText('12,'), '₺12,');
    expect(typedText('1234567'), '₺1.234.567');
  });

  test('typedFrom gives back what to type for an amount', () {
    expect(typedFrom(123450), '1234,50');
    expect(typedFrom(500000), '5000');
    expect(typedFrom(5), '0,05');
    expect(typedKurus(typedFrom(123450)), 123450);
  });
}
