const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

/// [d] at local midnight.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// The date for [day] in the given month, clamped to the month's length.
/// [month] may fall outside 1–12 and rolls the year over.
DateTime clampDay(int year, int month, int day) {
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day.clamp(1, lastDay));
}

/// Turkish month name for [month] 1–12.
String monthName(int month) => _months[month - 1];

/// `Kas`, `Ağu`: the first three letters of [monthName].
String monthShort(int month) => monthName(month).substring(0, 3);

String monthTitle(int year, int month) => '${monthName(month)} $year';

/// `30 Kasım 2026`.
String longDate(DateTime d) => '${d.day} ${monthName(d.month)} ${d.year}';

/// A heading for a day's movements: `Bugün · 30 Kasım`, `Dün · 29 Kasım`,
/// `25 Kasım`, or `25 Kasım 2025` in another year.
String dayGroupLabel(DateTime d, {required DateTime today}) {
  final day = dateOnly(d);
  final text = '${d.day} ${monthName(d.month)}';
  if (day == dateOnly(today)) return 'Bugün · $text';
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return 'Dün · $text';
  }
  return d.year == today.year ? text : '$text ${d.year}';
}

/// `5 Kas`, or `5 Ağu 2025` when the year differs from [today].
String shortDate(DateTime d, {required DateTime today}) {
  final text = '${d.day} ${monthShort(d.month)}';
  return d.year == today.year ? text : '$text ${d.year}';
}

/// `Bugün`, `Dün`, otherwise [shortDate].
String relativeDay(DateTime d, {required DateTime today}) {
  final day = dateOnly(d);
  if (day == dateOnly(today)) return 'Bugün';
  if (day == DateTime(today.year, today.month, today.day - 1)) return 'Dün';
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
    0 => 'bugün',
    1 => 'yarın',
    > 1 => '$days gün sonra',
    _ => '${-days} gün önce',
  };
}
