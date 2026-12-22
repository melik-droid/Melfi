import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/recurrence.dart';

import '../support/l10n.dart';

DateTime d(int y, int m, int day) => DateTime(y, m, day);

Schedule monthly(int day, {DateTime? start}) => Schedule(
  frequency: Frequency.monthly,
  dayOfMonth: day,
  startDate: start ?? d(2027, 1, 1),
);

RecurringRule rule({
  String frequency = 'monthly',
  int? dayOfMonth = 15,
  DateTime? start,
  DateTime? through,
  String endKind = 'never',
  DateTime? endDate,
  int? endCount,
  DateTime? pausedAt,
}) => RecurringRule(
  id: 'r',
  createdAt: d(2027, 1, 1),
  updatedAt: d(2027, 1, 1),
  kind: 'expense',
  name: 'Kira',
  amountKurus: 900000,
  isVariable: false,
  frequency: frequency,
  dayOfMonth: dayOfMonth,
  startDate: start ?? d(2027, 1, 1),
  generatedThrough: through,
  endKind: endKind,
  endDate: endDate,
  endCount: endCount,
  autoPost: true,
  remind: false,
  pausedAt: pausedAt,
  categoryId: 'c',
  accountId: 'a',
);

List<DateTime> take(Schedule s, DateTime from, int n) =>
    occurrencesFrom(s, from).take(n).toList();

void main() {
  test('weekly falls on the chosen weekday', () {
    final s = Schedule(
      frequency: Frequency.weekly,
      weekday: DateTime.friday,
      startDate: d(2026, 12, 1),
    );
    expect(take(s, d(2026, 12, 1), 3), [
      d(2026, 12, 4),
      d(2026, 12, 11),
      d(2026, 12, 18),
    ]);
    // The day itself counts, and nothing precedes the start.
    expect(take(s, d(2026, 12, 4), 1), [d(2026, 12, 4)]);
    expect(take(s, d(2026, 1, 1), 1), [d(2026, 12, 4)]);
  });

  test('day 31 clamps to short months without drifting', () {
    expect(take(monthly(31), d(2027, 1, 1), 4), [
      d(2027, 1, 31),
      d(2027, 2, 28),
      d(2027, 3, 31),
      d(2027, 4, 30),
    ]);
  });

  test('day 0 is the last day of each month', () {
    expect(take(monthly(0, start: d(2028, 1, 1)), d(2028, 1, 1), 3), [
      d(2028, 1, 31),
      d(2028, 2, 29),
      d(2028, 3, 31),
    ]);
  });

  test('yearly 29 February clamps outside leap years', () {
    final s = Schedule(
      frequency: Frequency.yearly,
      anchorMonth: 2,
      dayOfMonth: 29,
      startDate: d(2027, 1, 1),
    );
    expect(take(s, d(2027, 1, 1), 2), [d(2027, 2, 28), d(2028, 2, 29)]);
  });

  test('quarterly repeats from its anchor month', () {
    final s = Schedule(
      frequency: Frequency.quarterly,
      anchorMonth: 2,
      dayOfMonth: 5,
      startDate: d(2027, 1, 1),
    );
    expect(take(s, d(2027, 1, 1), 5), [
      d(2027, 2, 5),
      d(2027, 5, 5),
      d(2027, 8, 5),
      d(2027, 11, 5),
      d(2028, 2, 5),
    ]);
  });

  test('custom counts from its start date', () {
    Schedule custom(IntervalUnit unit, int n, DateTime start) => Schedule(
      frequency: Frequency.custom,
      intervalUnit: unit,
      intervalCount: n,
      startDate: start,
    );
    expect(
      take(custom(IntervalUnit.day, 10, d(2027, 1, 25)), d(2027, 1, 26), 2),
      [d(2027, 2, 4), d(2027, 2, 14)],
    );
    expect(
      take(custom(IntervalUnit.week, 2, d(2027, 3, 26)), d(2027, 1, 1), 3),
      [d(2027, 3, 26), d(2027, 4, 9), d(2027, 4, 23)],
    );
    expect(
      take(custom(IntervalUnit.month, 1, d(2027, 1, 31)), d(2027, 1, 1), 3),
      [d(2027, 1, 31), d(2027, 2, 28), d(2027, 3, 31)],
    );
  });

  group('due dates', () {
    final today = d(2027, 4, 15);

    test('every missed date up to today', () {
      expect(dueDates(rule(), today: today, written: 0), [
        d(2027, 1, 15),
        d(2027, 2, 15),
        d(2027, 3, 15),
        d(2027, 4, 15),
      ]);
    });

    test('only after what was generated', () {
      expect(
        dueDates(rule(through: d(2027, 3, 15)), today: today, written: 3),
        [d(2027, 4, 15)],
      );
    });

    test('stops at the end date', () {
      expect(
        dueDates(
          rule(endKind: 'until', endDate: d(2027, 2, 28)),
          today: today,
          written: 0,
        ),
        [d(2027, 1, 15), d(2027, 2, 15)],
      );
    });

    test('stops at the remaining count', () {
      final counted = rule(
        through: d(2027, 2, 15),
        endKind: 'count',
        endCount: 3,
      );
      expect(dueDates(counted, today: today, written: 2), [d(2027, 3, 15)]);
      expect(dueDates(counted, today: today, written: 3), isEmpty);
    });

    test('a paused rule has none, but still shows what comes next', () {
      final paused = rule(pausedAt: d(2027, 2, 1));
      expect(dueDates(paused, today: today, written: 0), isEmpty);
      expect(nextDates(paused, today: today, written: 0, count: 1), [
        d(2027, 4, 15),
      ]);
    });

    test('next dates skip what today already wrote', () {
      expect(
        nextDates(rule(through: today), today: today, written: 4, count: 2),
        [d(2027, 5, 15), d(2027, 6, 15)],
      );
    });
  });

  group('falls on', () {
    final date = d(2027, 4, 15);
    bool falls(
      RecurringRule r, {
      DateTime? on,
      List<RuleDate> others = const [],
    }) => fallsOn(r, on ?? date, others: others);

    test('a date on the schedule', () {
      expect(falls(rule()), isTrue);
    });

    test('not from the day the rule was deleted', () {
      RecurringRule deleted(DateTime at) =>
          rule().copyWith(deletedAt: Value(at));
      expect(falls(deleted(d(2027, 4, 1))), isFalse);
      // The day counts, whatever the hour.
      expect(falls(deleted(DateTime(2027, 4, 15, 23, 59))), isFalse);
      expect(falls(deleted(d(2027, 4, 16))), isTrue);
    });

    test('not from the day the rule was paused', () {
      expect(falls(rule(pausedAt: d(2027, 4, 1))), isFalse);
      // The day counts, whatever the hour.
      expect(falls(rule(pausedAt: DateTime(2027, 4, 15, 23, 59))), isFalse);
      expect(falls(rule(pausedAt: d(2027, 4, 16))), isTrue);
    });

    test('weekly, only on its weekday', () {
      final r = rule(
        frequency: 'weekly',
        dayOfMonth: null,
      ).copyWith(weekday: const Value(DateTime.thursday));
      expect(falls(r), isTrue);
      expect(falls(r, on: d(2027, 4, 16)), isFalse);
      // A week's record does not fill the month.
      expect(falls(r, others: [(date: d(2027, 4, 8), live: true)]), isTrue);
    });

    test('monthly, day 31 and the last day in February', () {
      for (final day in [31, 0]) {
        final r = rule(dayOfMonth: day);
        expect(falls(r, on: d(2027, 2, 28)), isTrue, reason: '$day');
        expect(falls(r, on: d(2027, 2, 27)), isFalse, reason: '$day');
        expect(falls(r, on: d(2028, 2, 29)), isTrue, reason: '$day');
        expect(falls(r, on: d(2028, 2, 28)), isFalse, reason: '$day');
      }
    });

    test('quarterly, only in its months', () {
      final r = rule(frequency: 'quarterly')
          .copyWith(anchorMonth: const Value(1));
      expect(falls(r), isTrue);
      expect(falls(r, on: d(2027, 5, 15)), isFalse);
    });

    test('yearly, only in its month', () {
      final r = rule(frequency: 'yearly').copyWith(anchorMonth: const Value(4));
      expect(falls(r), isTrue);
      expect(falls(r, on: d(2027, 5, 15)), isFalse);
    });

    test('custom, only whole intervals from the start', () {
      final r =
          rule(
            frequency: 'custom',
            dayOfMonth: null,
            start: d(2027, 4, 5),
          ).copyWith(
            intervalCount: const Value(10),
            intervalUnit: const Value('day'),
          );
      expect(falls(r), isTrue);
      expect(falls(r, on: d(2027, 4, 14)), isFalse);
      expect(falls(r, others: [(date: d(2027, 4, 5), live: true)]), isTrue);
    });

    test('not before the start', () {
      expect(falls(rule(start: d(2027, 4, 16))), isFalse);
      expect(falls(rule(start: date)), isTrue);
    });

    test('not after the end date', () {
      expect(falls(rule(endKind: 'until', endDate: date)), isTrue);
      expect(falls(rule(endKind: 'until', endDate: d(2027, 4, 14))), isFalse);
    });

    test('not once others used up the count', () {
      final r = rule(endKind: 'count', endCount: 2);
      final one = (date: d(2027, 2, 15), live: true);
      // A deleted record still counts.
      final two = (date: d(2027, 3, 15), live: false);
      expect(falls(r, others: [one]), isTrue);
      expect(falls(r, others: [one, two]), isFalse);
      // A loan says itself how many count.
      expect(fallsOn(r, date, others: [one, two], counted: 1), isTrue);
    });

    test('not when the month has another live record', () {
      for (final frequency in ['monthly', 'quarterly', 'yearly']) {
        final r = rule(frequency: frequency)
            .copyWith(anchorMonth: const Value(4));
        final first = d(2027, 4, 1);
        expect(
          falls(r, others: [(date: first, live: true)]),
          isFalse,
          reason: frequency,
        );
        expect(
          falls(r, others: [(date: first, live: false)]),
          isTrue,
          reason: frequency,
        );
        expect(
          falls(r, others: [(date: d(2026, 4, 15), live: true)]),
          isTrue,
          reason: frequency,
        );
      }
    });
  });

  group('missed date', () {
    final today = DateTime(2026, 12, 22); // Tuesday
    DateTime? missed(
      Frequency frequency, {
      int? weekday,
      int? day,
      int? month,
      List<RuleDate> written = const [],
    }) => missedDate(
      Schedule(
        frequency: frequency,
        weekday: weekday,
        dayOfMonth: day,
        anchorMonth: month,
        intervalCount: 1,
        intervalUnit: IntervalUnit.month,
        startDate: today,
      ),
      today: today,
      written: written,
    );

    test('is the day that passed this month', () {
      expect(missed(Frequency.monthly, day: 13), DateTime(2026, 12, 13));
      expect(
        missed(Frequency.yearly, day: 13, month: 12),
        DateTime(2026, 12, 13),
      );
    });

    test('is the last of several weeks', () {
      expect(missed(Frequency.weekly, weekday: 1), DateTime(2026, 12, 21));
    });

    test('is none for today, a day to come or another month', () {
      expect(missed(Frequency.monthly, day: 22), isNull);
      expect(missed(Frequency.monthly, day: 25), isNull);
      expect(missed(Frequency.yearly, day: 13, month: 11), isNull);
      expect(missed(Frequency.custom), isNull);
    });

    test('is none once the month has a live record', () {
      final first = DateTime(2026, 12);
      expect(
        missed(
          Frequency.monthly,
          day: 13,
          written: [(date: first, live: true)],
        ),
        isNull,
      );
      expect(
        missed(
          Frequency.monthly,
          day: 13,
          written: [(date: first, live: false)],
        ),
        DateTime(2026, 12, 13),
      );
      expect(
        missed(
          Frequency.weekly,
          weekday: 1,
          written: [(date: DateTime(2026, 12, 14), live: true)],
        ),
        DateTime(2026, 12, 21),
      );
    });

    test('is none for a date once written, even if deleted since', () {
      expect(
        missed(
          Frequency.monthly,
          day: 13,
          written: [(date: DateTime(2026, 12, 13), live: false)],
        ),
        isNull,
      );
    });
  });

  test('descriptions use Turkish suffixes', () {
    const suffixes = [
      'i', 'si', 'ü', 'ü', 'i', 'sı', 'si', 'i', 'u', 'u', //
      'i', 'si', 'ü', 'ü', 'i', 'sı', 'si', 'i', 'u', 'si',
      'i', 'si', 'ü', 'ü', 'i', 'sı', 'si', 'i', 'u', 'u', 'i',
    ];
    for (var day = 1; day <= 31; day++) {
      expect(
        describeSchedule(l10nTr, monthly(day)),
        'Her ayın $day’${suffixes[day - 1]}',
      );
    }
    expect(describeSchedule(l10nTr, monthly(0)), 'Her ayın son günü');
    String of(
      Frequency f, {
      int? weekday,
      int? day,
      int? month,
      int? n,
      IntervalUnit? unit,
    }) => describeSchedule(
      l10nTr,
      Schedule(
        frequency: f,
        weekday: weekday,
        dayOfMonth: day,
        anchorMonth: month,
        intervalCount: n,
        intervalUnit: unit,
        startDate: d(2027, 1, 1),
      ),
    );
    expect(of(Frequency.weekly, weekday: 5), 'Her hafta Cuma');
    expect(of(Frequency.quarterly, month: 2, day: 5), '3 ayda bir, ayın 5’i');
    expect(
      of(Frequency.quarterly, month: 2, day: 0),
      '3 ayda bir, ayın son günü',
    );
    expect(of(Frequency.yearly, month: 3, day: 15), 'Her yıl 15 Mart');
    expect(of(Frequency.yearly, month: 3, day: 0), 'Her yıl Mart sonu');
    expect(of(Frequency.custom, n: 10, unit: IntervalUnit.day), '10 günde bir');
    expect(
      of(Frequency.custom, n: 2, unit: IntervalUnit.week),
      '2 haftada bir',
    );
    expect(of(Frequency.custom, n: 3, unit: IntervalUnit.month), '3 ayda bir');
  });

  test('monthly averages', () {
    int avg(Frequency f, {int? n, IntervalUnit? unit}) => monthlyKurus(
      120000,
      Schedule(
        frequency: f,
        intervalCount: n,
        intervalUnit: unit,
        startDate: d(2027, 1, 1),
      ),
    );
    expect(avg(Frequency.weekly), 520000);
    expect(avg(Frequency.monthly), 120000);
    expect(avg(Frequency.quarterly), 40000);
    expect(avg(Frequency.yearly), 10000);
    expect(avg(Frequency.custom, n: 10, unit: IntervalUnit.day), 360000);
    expect(avg(Frequency.custom, n: 2, unit: IntervalUnit.week), 260000);
    expect(avg(Frequency.custom, n: 3, unit: IntervalUnit.month), 40000);
  });

  test('a yearly total is not a rounded month times twelve', () {
    final yearly = Schedule(
      frequency: Frequency.yearly,
      startDate: d(2027, 1, 1),
    );
    expect(yearlyKurus(100000, yearly), 100000);
    expect(yearlyKurus(100000, monthly(1)), 1200000);
    expect(
      yearlyKurus(
        100,
        Schedule(frequency: Frequency.weekly, startDate: d(2027, 1, 1)),
      ),
      5200,
    );
  });
}
