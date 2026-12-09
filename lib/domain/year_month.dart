import '../l10n/l10n.dart';

/// A calendar month. Any month number is accepted and rolls the year over.
class YearMonth implements Comparable<YearMonth> {
  factory YearMonth(int year, int month) {
    final index = year * 12 + month - 1;
    final m = index % 12; // Dart's % is never negative.
    return YearMonth._((index - m) ~/ 12, m + 1);
  }

  factory YearMonth.of(DateTime d) => YearMonth(d.year, d.month);

  const YearMonth._(this.year, this.month);

  final int year;

  /// 1–12.
  final int month;

  int get _index => year * 12 + month - 1;

  /// Midnight on the first day.
  DateTime get first => DateTime(year, month);

  /// Midnight on the last day.
  DateTime get last => DateTime(year, month + 1, 0);

  /// How many days the month has.
  int get days => last.day;

  /// `Kasım 2026`, `November 2026`.
  String title(AppLocalizations l10n) => l10n.monthTitle(year, month);

  bool contains(DateTime d) => d.year == year && d.month == month;

  YearMonth operator +(int months) => YearMonth(year, month + months);

  bool operator <(YearMonth o) => _index < o._index;
  bool operator <=(YearMonth o) => _index <= o._index;
  bool operator >(YearMonth o) => _index > o._index;
  bool operator >=(YearMonth o) => _index >= o._index;

  @override
  int compareTo(YearMonth other) => _index.compareTo(other._index);

  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => 'YearMonth($year, $month)';
}
