import 'dart:math' as math;

import '../core/format/dates.dart';
import '../data/db/database.dart';

enum Frequency { weekly, monthly, quarterly, yearly, custom }

enum IntervalUnit { day, week, month }

/// When a recurring record falls (spec 8.6).
class Schedule {
  const Schedule({
    required this.frequency,
    this.weekday,
    this.dayOfMonth,
    this.anchorMonth,
    this.intervalCount,
    this.intervalUnit,
    required this.startDate,
  });

  factory Schedule.of(RecurringRule r) => Schedule(
    frequency: Frequency.values.byName(r.frequency),
    weekday: r.weekday,
    dayOfMonth: r.dayOfMonth,
    anchorMonth: r.anchorMonth,
    intervalCount: r.intervalCount,
    intervalUnit: r.intervalUnit == null
        ? null
        : IntervalUnit.values.byName(r.intervalUnit!),
    startDate: r.startDate,
  );

  final Frequency frequency;

  /// 1 = Monday.
  final int? weekday;

  /// 1–31, or 0 for the last day of the month.
  final int? dayOfMonth;

  /// The month of a yearly record, or any month of a quarterly one.
  final int? anchorMonth;

  final int? intervalCount;
  final IntervalUnit? intervalUnit;

  /// Nothing falls before this day.
  final DateTime startDate;
}

/// Every date of [s] on or after [from], in order and without end.
Iterable<DateTime> occurrencesFrom(Schedule s, DateTime from) sync* {
  final start = dateOnly(s.startDate);
  final first = dateOnly(from).isBefore(start) ? start : dateOnly(from);
  switch (s.frequency) {
    case Frequency.weekly:
      var day = DateTime(
        first.year,
        first.month,
        first.day + (s.weekday! - first.weekday) % 7,
      );
      while (true) {
        yield day;
        day = DateTime(day.year, day.month, day.day + 7);
      }
    case Frequency.monthly || Frequency.quarterly || Frequency.yearly:
      final every = switch (s.frequency) {
        Frequency.monthly => 1,
        Frequency.quarterly => 3,
        _ => 12,
      };
      final anchor = s.anchorMonth ?? 1;
      for (var offset = 0; ; offset++) {
        final month = DateTime(first.year, first.month + offset);
        if ((month.month - anchor) % every != 0) continue;
        // Day 0 clamps like "later than any month".
        final wanted = s.dayOfMonth == 0 ? 31 : s.dayOfMonth!;
        final day = clampDay(month.year, month.month, wanted);
        if (!day.isBefore(first)) yield day;
      }
    case Frequency.custom:
      final n = s.intervalCount!;
      // Each date comes from the start, so a short month never shifts the rest.
      for (var k = 0; ; k++) {
        final day = switch (s.intervalUnit!) {
          IntervalUnit.day => DateTime(
            start.year,
            start.month,
            start.day + k * n,
          ),
          IntervalUnit.week => DateTime(
            start.year,
            start.month,
            start.day + k * n * 7,
          ),
          IntervalUnit.month => clampDay(
            start.year,
            start.month + k * n,
            start.day,
          ),
        };
        if (!day.isBefore(first)) yield day;
      }
  }
}

DateTime _dayAfter(DateTime d) => DateTime(d.year, d.month, d.day + 1);

/// The dates of [r] from [from] that its end still allows, when [written]
/// records already carry its id.
Iterable<DateTime> _allowed(RecurringRule r, DateTime from, int written) {
  var dates = occurrencesFrom(Schedule.of(r), from);
  final until = r.endDate;
  if (r.endKind == 'until' && until != null) {
    dates = dates.takeWhile((d) => !d.isAfter(until));
  }
  if (r.endKind == 'count') {
    dates = dates.take(math.max(0, (r.endCount ?? 0) - written));
  }
  return dates;
}

/// The dates that have arrived and are not generated yet. A paused rule has
/// none.
List<DateTime> dueDates(
  RecurringRule r, {
  required DateTime today,
  required int written,
}) {
  if (r.pausedAt != null) return const [];
  final through = r.generatedThrough;
  final from = through == null ? r.startDate : _dayAfter(through);
  if (from.isAfter(today)) return const [];
  return _allowed(
    r,
    from,
    written,
  ).takeWhile((d) => !d.isAfter(today)).toList();
}

/// The next [count] dates still to come, paused or not.
List<DateTime> nextDates(
  RecurringRule r, {
  required DateTime today,
  required int written,
  int count = 4,
}) {
  final through = r.generatedThrough;
  var from = dateOnly(today);
  if (through != null && !through.isBefore(from)) from = _dayAfter(through);
  return _allowed(r, from, written).take(count).toList();
}

const _weekdays = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

/// `12’si`, `3’ü`, `10’u`: the day with its Turkish possessive ending.
String _possessive(int n) {
  const ones = ['', 'i', 'si', 'ü', 'ü', 'i', 'sı', 'si', 'i', 'u'];
  final suffix = n % 10 != 0 ? ones[n % 10] : (n == 20 ? 'si' : 'u');
  return '$n’$suffix';
}

/// The schedule in words, such as `Her ayın 12’si`.
String describeSchedule(Schedule s) {
  final day = s.dayOfMonth ?? 0;
  final dayText = day == 0 ? 'son günü' : _possessive(day);
  return switch (s.frequency) {
    Frequency.weekly => 'Her hafta ${_weekdays[s.weekday! - 1]}',
    Frequency.monthly => 'Her ayın $dayText',
    Frequency.quarterly => '3 ayda bir, ayın $dayText',
    Frequency.yearly =>
      day == 0
          ? 'Her yıl ${monthName(s.anchorMonth!)} sonu'
          : 'Her yıl $day ${monthName(s.anchorMonth!)}',
    Frequency.custom => switch (s.intervalUnit!) {
      IntervalUnit.day => '${s.intervalCount} günde bir',
      IntervalUnit.week => '${s.intervalCount} haftada bir',
      IntervalUnit.month => '${s.intervalCount} ayda bir',
    },
  };
}

/// How often a record on this schedule falls in a year.
double _perYear(Schedule s) {
  final n = s.intervalCount ?? 1;
  return switch (s.frequency) {
    Frequency.weekly => 52,
    Frequency.monthly => 12,
    Frequency.quarterly => 4,
    Frequency.yearly => 1,
    Frequency.custom => switch (s.intervalUnit!) {
      IntervalUnit.day => 360 / n,
      IntervalUnit.week => 52 / n,
      IntervalUnit.month => 12 / n,
    },
  };
}

/// What [amountKurus] on this schedule costs in an average month.
int monthlyKurus(int amountKurus, Schedule s) =>
    (amountKurus * _perYear(s) / 12).round();

/// What it costs in a year, rounded once.
int yearlyKurus(int amountKurus, Schedule s) =>
    (amountKurus * _perYear(s)).round();
