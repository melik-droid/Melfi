import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/format/money.dart';

void main() {
  test('formats lira with Turkish separators', () {
    expect(formatMoney(1355000), '₺13.550');
    expect(formatMoney(9999), '₺99,99');
    expect(formatMoney(14050), '₺140,50');
    expect(formatMoney(100000000), '₺1.000.000');
    expect(formatMoney(5), '₺0,05');
  });

  test('rounds to whole lira when kuruş are not shown', () {
    expect(formatMoney(14050, showKurus: false), '₺141');
    expect(formatMoney(-14050, showKurus: false), '−₺141');
    expect(formatMoney(-40, showKurus: false), '₺0');
  });

  test('signs', () {
    expect(formatMoney(-115000), '−₺1.150');
    expect(formatMoney(4200000, plusSign: true), '+₺42.000');
    expect(formatMoney(0, plusSign: true), '₺0');
  });

  test('hidden amounts keep the sign', () {
    expect(formatMoney(-45000, hidden: true), '−₺***');
    expect(formatMoney(45000, hidden: true, plusSign: true), '+₺***');
    expect(formatMoney(45000, hidden: true), '₺***');
  });

  test('parses typed amounts', () {
    expect(parseMoney('450'), 45000);
    expect(parseMoney('0,5'), 50);
    expect(parseMoney('₺1.234,5'), 123450);
    expect(parseMoney('1234,56'), 123456);
    expect(parseMoney(' -1150 '), -115000);
    expect(parseMoney('−1.150'), -115000);
    expect(parseMoney('−₺1.150'), -115000);
    expect(parseMoney('999999999999'), 99999999999900);
  });

  test('rejects anything else without throwing', () {
    for (final bad in [
      '',
      '  ',
      '-',
      '₺',
      '450.50',
      '1.2.3',
      '12,345',
      ',5',
      '5,',
      'abc',
      '1,2,3',
      '1 000',
      '--5',
      '9999999999999',
      '9' * 20,
    ]) {
      expect(parseMoney(bad), isNull, reason: '"$bad"');
    }
  });

  test('moneyInput writes a value the way it is typed', () {
    expect(moneyInput(-125050), '-1.250,50');
    expect(moneyInput(500000), '5.000');
    expect(moneyInput(0), '0');
    expect(moneyInput(5), '0,05');
    for (final x in [-125050, 0, 500000, 5, 123456789]) {
      expect(parseMoney(moneyInput(x)), x, reason: '$x');
    }
  });

  test('short amounts for the month grid', () {
    expect(shortAmount(0), '0');
    expect(shortAmount(85000), '850');
    expect(shortAmount(99950), '1 B');
    expect(shortAmount(100000), '1 B');
    expect(shortAmount(1240000), '12,4 B');
    expect(shortAmount(12500000), '125 B');
    expect(shortAmount(85000, hidden: true), '***');
  });

  group('English numerals', () {
    test('group with commas and use a point for cents', () {
      expect(formatMoney(125050, numerals: Numerals.en), '₺1,250.50');
      expect(formatMoney(500000, numerals: Numerals.en), '₺5,000');
      expect(groupThousands(1234567, Numerals.en), '1,234,567');
    });

    test('typed amounts are read and written the English way', () {
      expect(moneyInput(-125050, Numerals.en), '-1,250.50');
      expect(parseMoney('1,250.50', Numerals.en), 125050);
      expect(parseMoney('1.250,50', Numerals.en), isNull);
      for (final x in [-125050, 0, 500000, 5, 123456789]) {
        expect(parseMoney(moneyInput(x, Numerals.en), Numerals.en), x);
      }
    });

    test('short amounts say K', () {
      expect(shortAmount(1240000, numerals: Numerals.en), '12.4K');
      expect(shortAmount(85000, numerals: Numerals.en), '850');
    });

    test('anything but Turkish gets the English numerals', () {
      expect(Numerals.of('tr'), Numerals.tr);
      expect(Numerals.of('en'), Numerals.en);
      expect(Numerals.of('de'), Numerals.en);
    });
  });
}
