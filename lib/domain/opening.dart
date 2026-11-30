import '../core/format/dates.dart';

/// Whether a record changes a balance or debt that was set at [openingAt]
/// (spec 8.2). The opening covers everything up to that moment, so a record
/// counts when its [date] is later than the opening day, or is the opening day
/// itself and the record was entered at or after the opening.
bool countsAfterOpening({
  required DateTime date,
  required DateTime createdAt,
  required DateTime openingAt,
}) {
  final day = dateOnly(date);
  final openingDay = dateOnly(openingAt);
  if (day.isAfter(openingDay)) return true;
  if (day.isBefore(openingDay)) return false;
  return !createdAt.isBefore(openingAt);
}
