import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/format/dates.dart';
import 'package:melfi/l10n/l10n.dart';

import '../support/l10n.dart';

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
    expect(l10nTr.monthName(1), 'Ocak');
    expect(l10nTr.monthName(12), 'Aralık');
    expect(l10nTr.monthTitle(2026, 11), 'Kasım 2026');
  });

  test('short dates add the year only when it differs', () {
    expect(l10nTr.shortDate(DateTime(2026, 11, 5), today: today), '5 Kas');
    expect(l10nTr.shortDate(DateTime(2025, 8, 5), today: today), '5 Ağu 2025');
  });

  test('relative days', () {
    expect(
      l10nTr.relativeDay(DateTime(2026, 11, 30, 23), today: today),
      'Bugün',
    );
    expect(l10nTr.relativeDay(DateTime(2026, 11, 29), today: today), 'Dün');
    expect(l10nTr.relativeDay(DateTime(2026, 11, 28), today: today), '28 Kas');
    expect(
      l10nTr.relativeDay(DateTime(2026, 10, 31), today: DateTime(2026, 11, 1)),
      'Dün',
    );
  });

  test('day distance', () {
    expect(l10nTr.dayDistance(DateTime(2026, 12, 5), today), '5 gün sonra');
    expect(
      l10nTr.dayDistance(
        DateTime(2026, 11, 30),
        DateTime(2026, 11, 30, 23, 59),
      ),
      'bugün',
    );
    expect(l10nTr.dayDistance(DateTime(2026, 12, 1), today), 'yarın');
    expect(l10nTr.dayDistance(DateTime(2026, 11, 28), today), '2 gün önce');
  });

  test('day distance counts calendar days across a DST change', () {
    expect(
      l10nTr.dayDistance(DateTime(2026, 3, 9), DateTime(2026, 3, 8)),
      'yarın',
    );
    expect(
      l10nTr.dayDistance(DateTime(2026, 11, 2), DateTime(2026, 10, 31)),
      '2 gün sonra',
    );
  });

  test('long dates', () {
    expect(l10nTr.longDate(DateTime(2026, 11, 30)), '30 Kasım 2026');
    expect(l10nTr.longDate(DateTime(2026, 8, 1, 22)), '1 Ağustos 2026');
  });

  test('day group labels', () {
    expect(
      l10nTr.dayGroupLabel(DateTime(2026, 11, 30), today: today),
      'Bugün · 30 Kasım',
    );
    expect(
      l10nTr.dayGroupLabel(DateTime(2026, 11, 29), today: today),
      'Dün · 29 Kasım',
    );
    expect(
      l10nTr.dayGroupLabel(DateTime(2026, 11, 25), today: today),
      '25 Kasım',
    );
    expect(
      l10nTr.dayGroupLabel(DateTime(2025, 11, 25), today: today),
      '25 Kasım 2025',
    );
    expect(
      l10nTr.dayGroupLabel(DateTime(2026, 12, 1), today: DateTime(2026, 12, 1)),
      'Bugün · 1 Aralık',
    );
    expect(
      l10nTr.dayGroupLabel(DateTime(2026, 2, 28), today: DateTime(2026, 3, 1)),
      'Dün · 28 Şubat',
    );
  });

  test('short month names', () {
    expect(l10nTr.monthAbbr(8), 'Ağu');
    expect(l10nTr.monthAbbr(1), 'Oca');
  });

  test('month genitives and datives', () {
    expect(
      [for (var m = 1; m <= 12; m++) trMonthGenitive(m)],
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
      [for (var m = 1; m <= 12; m++) trMonthDative(m)],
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
      expect(trDayDative(key), value, reason: '$key');
    }
  });

  group('in English', () {
    test('month names and titles', () {
      expect(l10nEn.monthName(1), 'January');
      expect(l10nEn.monthAbbr(8), 'Aug');
      expect(l10nEn.monthTitle(2026, 11), 'November 2026');
    });

    test('short and long dates', () {
      expect(l10nEn.shortDate(DateTime(2026, 11, 5), today: today), 'Nov 5');
      expect(
        l10nEn.shortDate(DateTime(2025, 8, 5), today: today),
        'Aug 5, 2025',
      );
      expect(l10nEn.longDate(DateTime(2026, 11, 30)), 'November 30, 2026');
    });

    test('relative days', () {
      expect(l10nEn.relativeDay(today, today: today), 'Today');
      expect(
        l10nEn.relativeDay(DateTime(2026, 11, 29), today: today),
        'Yesterday',
      );
    });

    test('day distance', () {
      expect(l10nEn.dayDistance(DateTime(2026, 12, 5), today), 'in 5 days');
      expect(l10nEn.dayDistance(DateTime(2026, 12, 1), today), 'tomorrow');
      expect(l10nEn.dayDistance(DateTime(2026, 11, 28), today), '2 days ago');
    });
  });
}
