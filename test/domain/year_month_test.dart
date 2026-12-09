import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/domain/year_month.dart';

import '../support/l10n.dart';

void main() {
  test('the constructor normalises the month', () {
    expect(YearMonth(2026, 13), YearMonth(2027, 1));
    expect(YearMonth(2026, 0), YearMonth(2025, 12));
    expect(YearMonth(2026, 13).hashCode, YearMonth(2027, 1).hashCode);
  });

  test('adds months across years', () {
    expect(YearMonth(2026, 1) + -1, YearMonth(2025, 12));
    expect(YearMonth(2026, 11) + 3, YearMonth(2027, 2));
  });

  test('first, last and days', () {
    expect(YearMonth(2028, 2).first, DateTime(2028, 2));
    expect(YearMonth(2028, 2).last, DateTime(2028, 2, 29));
    expect(YearMonth(2028, 2).days, 29);
    expect(YearMonth(2026, 2).days, 28);
    expect(YearMonth(2026, 12).last, DateTime(2026, 12, 31));
  });

  test('of a date ignores the day and time', () {
    expect(YearMonth.of(DateTime(2026, 11, 30, 23)), YearMonth(2026, 11));
  });

  test('ordering', () {
    expect(YearMonth(2025, 12) < YearMonth(2026, 1), isTrue);
    expect(YearMonth(2026, 1) < YearMonth(2026, 1), isFalse);
    expect(YearMonth(2026, 1) <= YearMonth(2026, 1), isTrue);
    expect(YearMonth(2026, 2) > YearMonth(2026, 1), isTrue);
    expect(YearMonth(2026, 1) >= YearMonth(2026, 2), isFalse);
    expect(YearMonth(2026, 1).compareTo(YearMonth(2026, 2)), lessThan(0));
  });

  test('contains a date of the month', () {
    final m = YearMonth(2026, 11);
    expect(m.contains(DateTime(2026, 11, 30)), isTrue);
    expect(m.contains(DateTime(2026, 11, 1)), isTrue);
    expect(m.contains(DateTime(2026, 12, 1)), isFalse);
    expect(m.contains(DateTime(2025, 11, 5)), isFalse);
  });

  test('title', () {
    expect(YearMonth(2026, 11).title(l10nTr), 'Kasım 2026');
  });
}
