import '../core/format/dates.dart';

/// The latest statement cut on or before [today]. Days past a month's end
/// fall on its last day.
DateTime lastCut(int statementDay, DateTime today) {
  final day = dateOnly(today);
  final cut = clampDay(day.year, day.month, statementDay);
  return cut.isAfter(day)
      ? clampDay(day.year, day.month - 1, statementDay)
      : cut;
}

/// The first statement cut on or after [day].
DateTime nextCutOnOrAfter(int statementDay, DateTime day) {
  final d = dateOnly(day);
  final cut = clampDay(d.year, d.month, statementDay);
  return cut.isBefore(d) ? clampDay(d.year, d.month + 1, statementDay) : cut;
}

/// The first payment due date strictly after [cut].
DateTime dueAfter(DateTime cut, int dueDay) {
  final due = clampDay(cut.year, cut.month, dueDay);
  return due.isAfter(cut) ? due : clampDay(cut.year, cut.month + 1, dueDay);
}
