import 'dart:math' as math;

import '../core/format/dates.dart';
import '../data/db/database.dart';
import '../l10n/l10n.dart';
import 'year_month.dart';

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

/// A date a rule has written; not [live] once its record was deleted.
typedef RuleDate = ({DateTime date, bool live});

/// Whether a month holds one record of [f] at most.
bool _onceAMonth(Frequency f) => switch (f) {
  Frequency.monthly || Frequency.quarterly || Frequency.yearly => true,
  Frequency.weekly || Frequency.custom => false,
};

bool _monthFilled(DateTime day, Iterable<RuleDate> written) =>
    written.any((w) => w.live && YearMonth.of(day).contains(w.date));

/// The last date of [s] that passed this month without a record, or null. The
/// start date does not matter: the date may lie before the rule itself. A
/// custom schedule has none, since its start date is picked by hand.
DateTime? missedDate(
  Schedule s, {
  required DateTime today,
  required Iterable<RuleDate> written,
}) {
  if (s.frequency == Frequency.custom) return null;
  if (_onceAMonth(s.frequency) && _monthFilled(today, written)) return null;
  final first = YearMonth.of(today).first;
  final date = occurrencesFrom(
    Schedule(
      frequency: s.frequency,
      weekday: s.weekday,
      dayOfMonth: s.dayOfMonth,
      anchorMonth: s.anchorMonth,
      startDate: first,
    ),
    first,
  ).takeWhile((d) => d.isBefore(dateOnly(today))).lastOrNull;
  // A date is written once, even if its record was deleted since.
  return written.any((w) => w.date == date) ? null : date;
}

/// Whether [r] still writes a record on [date], given its [others]. A pause
/// or a deletion stops it from that day on: what fell before it was due.
///
/// [counted] is how many records count against the end, when that is not all of
/// [others]: a loan owes a skipped installment again, though it still fills its
/// month.
bool fallsOn(
  RecurringRule r,
  DateTime date, {
  required Iterable<RuleDate> others,
  int? counted,
}) {
  final day = dateOnly(date);
  bool stopped(DateTime? at) =>
      at != null && !dateOnly(at.toLocal()).isAfter(day);
  if (stopped(r.pausedAt) || stopped(r.deletedAt)) return false;
  // Not the dates its count still allows: the count is judged from [others].
  final schedule = Schedule.of(r);
  if (occurrencesFrom(schedule, day).first != day) return false;
  final until = r.endDate;
  if (r.endKind == 'until' && until != null && day.isAfter(until)) return false;
  if (r.endKind == 'count' && (counted ?? others.length) >= (r.endCount ?? 0)) {
    return false;
  }
  return !monthFilled(schedule.frequency, day, others);
}

/// The status a record of [r] begins with.
String statusOf(RecurringRule r) =>
    r.autoPost && !r.isVariable ? 'posted' : 'pending';

/// Whether a rule with [frequency] writes once a month at most and one of
/// [others], live, already lies in the month of [date].
bool monthFilled(
  Frequency frequency,
  DateTime date,
  Iterable<RuleDate> others,
) => _onceAMonth(frequency) && _monthFilled(date, others);

/// Up to when a rule counts as generated once it is saved with [frequency] on
/// [today]: a month that has its record is done, whatever the new day is.
DateTime editedThrough(
  DateTime? through, {
  required Frequency frequency,
  required DateTime today,
  required Iterable<RuleDate> written,
}) {
  if (_onceAMonth(frequency) && _monthFilled(today, written)) {
    return YearMonth.of(today).last;
  }
  final day = dateOnly(today);
  final yesterday = DateTime(day.year, day.month, day.day - 1);
  if (through == null || through.isBefore(yesterday)) return yesterday;
  return through.isAfter(day) ? day : through;
}

/// The schedule in words, such as `Her ayın 12’si` or `Monthly on the 12th`.
String describeSchedule(AppLocalizations l10n, Schedule s) {
  final day = s.dayOfMonth ?? 0;
  return switch (s.frequency) {
    Frequency.weekly => l10n.scheduleWeekly(l10n.weekdayName('${s.weekday!}')),
    Frequency.monthly =>
      day == 0
          ? l10n.scheduleMonthlyLast
          : l10n.scheduleMonthly(l10n.scheduleDay(day)),
    Frequency.quarterly =>
      day == 0
          ? l10n.scheduleQuarterlyLast
          : l10n.scheduleQuarterly(l10n.scheduleDay(day)),
    Frequency.yearly =>
      day == 0
          ? l10n.scheduleYearlyEnd(l10n.monthName(s.anchorMonth!))
          : l10n.scheduleYearly('$day', l10n.monthName(s.anchorMonth!)),
    Frequency.custom => switch (s.intervalUnit!) {
      IntervalUnit.day => l10n.scheduleEveryDays(s.intervalCount!),
      IntervalUnit.week => l10n.scheduleEveryWeeks(s.intervalCount!),
      IntervalUnit.month => l10n.scheduleEveryMonths(s.intervalCount!),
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
