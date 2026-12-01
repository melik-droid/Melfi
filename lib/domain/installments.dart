import '../core/format/dates.dart';
import 'card_cycle.dart';

/// [totalKurus] split into [count] equal parts; the leftover kuruş go on the
/// first part.
List<int> splitInstallments(int totalKurus, int count) {
  if (count < 1 || count > 36) {
    throw ArgumentError.value(count, 'count', 'must be 1–36');
  }
  if (totalKurus < count) {
    throw ArgumentError.value(totalKurus, 'totalKurus', 'is less than count');
  }
  final each = totalKurus ~/ count;
  return [each + totalKurus % count, for (var i = 1; i < count; i++) each];
}

/// The statement cut each installment falls on. The first is the next cut on
/// or after [purchaseDate]; each later one is counted from the first (not from
/// the one before), so a short month never moves the cuts after it.
List<DateTime> installmentCuts(
  int statementDay,
  DateTime purchaseDate,
  int count,
) {
  final first = nextCutOnOrAfter(statementDay, purchaseDate);
  return [
    for (var k = 0; k < count; k++)
      clampDay(first.year, first.month + k, statementDay),
  ];
}
