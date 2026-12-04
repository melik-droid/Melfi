import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/format/dates.dart';

void main() {
  final today = DateTime(2026, 11, 30);

  test('dateOnly drops the time', () {
    expect(dateOnly(DateTime(2026, 11, 30, 23, 59)), today);
  });

  test('clampDay clamps the day and rolls the month over', () {
    expect(clampDay(2026, 2, 31), DateTime(2026, 2, 28));
    expect(clampDay(2028, 2, 31), DateTime(2028, 2, 29));
    expect(clampDay(2026, 13, 31), DateTime(2027, 1, 31));
    expect(clampDay(2026, 0, 31), DateTime(2025, 12, 31));
  });

  test('month names', () {
    expect(monthName(1), 'Ocak');
    expect(monthName(12), 'Aralık');
    expect(monthTitle(2026, 11), 'Kasım 2026');
  });

  test('short dates add the year only when it differs', () {
    expect(shortDate(DateTime(2026, 11, 5), today: today), '5 Kas');
    expect(shortDate(DateTime(2025, 8, 5), today: today), '5 Ağu 2025');
  });

  test('relative days', () {
    expect(relativeDay(DateTime(2026, 11, 30, 23), today: today), 'Bugün');
    expect(relativeDay(DateTime(2026, 11, 29), today: today), 'Dün');
    expect(relativeDay(DateTime(2026, 11, 28), today: today), '28 Kas');
    expect(
      relativeDay(DateTime(2026, 10, 31), today: DateTime(2026, 11, 1)),
      'Dün',
    );
  });

  test('day distance', () {
    expect(dayDistance(DateTime(2026, 12, 5), today), '5 gün sonra');
    expect(
      dayDistance(DateTime(2026, 11, 30), DateTime(2026, 11, 30, 23, 59)),
      'bugün',
    );
    expect(dayDistance(DateTime(2026, 12, 1), today), 'yarın');
    expect(dayDistance(DateTime(2026, 11, 28), today), '2 gün önce');
  });

  test('day distance counts calendar days across a DST change', () {
    expect(dayDistance(DateTime(2026, 3, 9), DateTime(2026, 3, 8)), 'yarın');
    expect(
      dayDistance(DateTime(2026, 11, 2), DateTime(2026, 10, 31)),
      '2 gün sonra',
    );
  });

  test('long dates', () {
    expect(longDate(DateTime(2026, 11, 30)), '30 Kasım 2026');
    expect(longDate(DateTime(2026, 8, 1, 22)), '1 Ağustos 2026');
  });

  test('day group labels', () {
    expect(
      dayGroupLabel(DateTime(2026, 11, 30), today: today),
      'Bugün · 30 Kasım',
    );
    expect(
      dayGroupLabel(DateTime(2026, 11, 29), today: today),
      'Dün · 29 Kasım',
    );
    expect(dayGroupLabel(DateTime(2026, 11, 25), today: today), '25 Kasım');
    expect(
      dayGroupLabel(DateTime(2025, 11, 25), today: today),
      '25 Kasım 2025',
    );
    expect(
      dayGroupLabel(DateTime(2026, 12, 1), today: DateTime(2026, 12, 1)),
      'Bugün · 1 Aralık',
    );
    expect(
      dayGroupLabel(DateTime(2026, 2, 28), today: DateTime(2026, 3, 1)),
      'Dün · 28 Şubat',
    );
  });

  test('short month names', () {
    expect(monthShort(8), 'Ağu');
    expect(monthShort(1), 'Oca');
  });

  test('month genitives and datives', () {
    expect(
      [for (var m = 1; m <= 12; m++) monthGenitive(m)],
      [
        "Ocak'ın",
        "Şubat'ın",
        "Mart'ın",
        "Nisan'ın",
        "Mayıs'ın",
        "Haziran'ın",
        "Temmuz'un",
        "Ağustos'un",
        "Eylül'ün",
        "Ekim'in",
        "Kasım'ın",
        "Aralık'ın",
      ],
    );
    expect(
      [for (var m = 1; m <= 12; m++) monthDative(m)],
      [
        "Ocak'a",
        "Şubat'a",
        "Mart'a",
        "Nisan'a",
        "Mayıs'a",
        "Haziran'a",
        "Temmuz'a",
        "Ağustos'a",
        "Eylül'e",
        "Ekim'e",
        "Kasım'a",
        "Aralık'a",
      ],
    );
  });

  test('day datives follow the last spoken word', () {
    const expected = {
      1: "1'ine",
      2: "2'sine",
      3: "3'üne",
      4: "4'üne",
      5: "5'ine",
      6: "6'sına",
      7: "7'sine",
      8: "8'ine",
      9: "9'una",
      10: "10'una",
      16: "16'sına",
      20: "20'sine",
      28: "28'ine",
      30: "30'una",
      31: "31'ine",
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(dayDative(key), value, reason: '$key');
    }
  });
}
