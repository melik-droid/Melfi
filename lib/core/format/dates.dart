import '../../l10n/l10n.dart';

/// [d] at local midnight.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// The date for [day] in the given month, clamped to the month's length.
/// [month] may fall outside 1–12 and rolls the year over.
DateTime clampDay(int year, int month, int day) {
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day.clamp(1, lastDay));
}

/// Dates written for the language of the interface.
extension DateText on AppLocalizations {
  /// The name of [month] 1–12: `Kasım`, `November`.
  String monthName(int month) => monthLong('$month');

  /// `Kas`, `Nov`: the short name of [month] 1–12.
  String monthAbbr(int month) => monthShort('$month');

  /// `Kasım 2026`, `November 2026`.
  String monthTitle(int year, int month) =>
      monthYear(monthName(month), '$year');

  /// `30 Kasım 2026`, `November 30, 2026`.
  String longDate(DateTime d) =>
      dateDayYear('${d.day}', monthName(d.month), '${d.year}');

  /// `30 Kasım`, `November 30`.
  String dayAndMonth(DateTime d) => dateDay('${d.day}', monthName(d.month));

  /// A heading for a day's movements: `Bugün · 30 Kasım`, `Dün · 29 Kasım`,
  /// `25 Kasım`, or `25 Kasım 2025` in another year.
  String dayGroupLabel(DateTime d, {required DateTime today}) {
    final day = dateOnly(d);
    if (day == dateOnly(today)) return dayGroupToday(dayAndMonth(d));
    if (day == DateTime(today.year, today.month, today.day - 1)) {
      return dayGroupYesterday(dayAndMonth(d));
    }
    return d.year == today.year ? dayAndMonth(d) : longDate(d);
  }

  /// `5 Kas`, or `5 Ağu 2025` when the year differs from [today].
  String shortDate(DateTime d, {required DateTime today}) {
    final text = dateDay('${d.day}', monthAbbr(d.month));
    return d.year == today.year
        ? text
        : dateDayYear('${d.day}', monthAbbr(d.month), '${d.year}');
  }

  /// `09.14`, `09:14`: the time of day.
  String timeOfDay(DateTime d) =>
      clockTime('${d.hour}'.padLeft(2, '0'), '${d.minute}'.padLeft(2, '0'));

  /// `Bugün`, `Dün`, otherwise [shortDate].
  String relativeDay(DateTime d, {required DateTime today}) {
    final day = dateOnly(d);
    if (day == dateOnly(today)) return this.today;
    if (day == DateTime(today.year, today.month, today.day - 1)) {
      return yesterday;
    }
    return shortDate(d, today: today);
  }

  /// `bugün`, `yarın`, `5 gün sonra`, `2 gün önce`. Days are counted between
  /// UTC dates, so a night with a clock change is still one day.
  String dayDistance(DateTime day, DateTime today) {
    final days = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    return switch (days) {
      0 => distanceToday,
      1 => distanceTomorrow,
      > 1 => distanceAhead(days),
      _ => distanceBehind(-days),
    };
  }
}
