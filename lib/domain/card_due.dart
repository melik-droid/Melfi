import '../core/format/dates.dart';
import '../data/db/database.dart';
import '../l10n/l10n.dart';
import 'card_cycle.dart';

/// Where a card's current statement period stands (spec 8.5).
enum DueStatus {
  /// No statement, and its due date passed before the card was added.
  untracked,

  /// No statement and no debt.
  none,

  /// The statement was cut and its amount is not entered yet.
  ask,

  /// Something is left, with time to spare.
  upcoming,

  /// Something is left and the due date is near.
  soon,

  /// The due date passed and it is not paid.
  late,

  paid,
}

/// The period that started at the last statement cut.
class CardDue {
  const CardDue({
    required this.cut,
    required this.due,
    required this.daysLeft,
    required this.paidKurus,
    required this.status,
    required this.near,
    this.statementKurus,
  });

  /// The last statement cut, today included.
  final DateTime cut;

  /// The payment due date after [cut].
  final DateTime due;

  /// Days from today to [due]; negative once it passed.
  final int daysLeft;

  /// The statement amount the user entered, if any.
  final int? statementKurus;

  /// Paid to the card since the cut, that day included.
  final int paidKurus;

  final DueStatus status;

  /// Within the warning threshold; false when warnings are off.
  final bool near;

  /// What is left of the statement, or null without one.
  int? get remainingKurus {
    final amount = statementKurus;
    if (amount == null) return null;
    final left = amount - paidKurus;
    return left > 0 ? left : 0;
  }

  /// Whether the card should draw attention.
  bool get warns =>
      status == DueStatus.late ||
      status == DueStatus.soon ||
      (status == DueStatus.ask && near);

  /// The short label for a warning, else null.
  String? chip(AppLocalizations l10n) {
    if (!warns) return null;
    if (status == DueStatus.late) return l10n.dueChipLate;
    return switch (daysLeft) {
      0 => l10n.today,
      1 => l10n.tomorrow,
      _ => l10n.dueChipDays(daysLeft),
    };
  }
}

/// Counted between UTC dates, so a night with a clock change is still one day.
int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// The state of [card]'s current period. [debtKurus] is its debt today;
/// [warnDays] is the warning threshold, 0 when warnings are off.
CardDue cardDue(
  CardRow card, {
  required Iterable<Movement> moves,
  required Iterable<CardStatement> statements,
  required int debtKurus,
  required int warnDays,
  required DateTime today,
}) {
  final day = dateOnly(today);
  final cut = lastCut(card.statementDay, day);
  final due = dueAfter(cut, card.dueDay);
  final daysLeft = _daysBetween(day, due);
  final statement = statements
      .where(
        (s) => s.cardId == card.id && s.deletedAt == null && s.cutDate == cut,
      )
      .firstOrNull
      ?.amountKurus;

  var paid = 0;
  for (final m in moves) {
    if (m.cardId != card.id || m.kind != 'card_payment') continue;
    if (m.deletedAt != null || m.status != 'posted') continue;
    if (m.date.isBefore(cut) || m.date.isAfter(day)) continue;
    paid += m.amountKurus;
  }

  final near = warnDays > 0 && daysLeft >= 0 && daysLeft <= warnDays;
  final DueStatus status;
  if (statement != null) {
    status = statement - paid <= 0
        ? DueStatus.paid
        : daysLeft < 0
        ? DueStatus.late
        : near
        ? DueStatus.soon
        : DueStatus.upcoming;
  } else if (debtKurus <= 0) {
    status = DueStatus.none;
  } else if (daysLeft >= 0) {
    status = DueStatus.ask;
  } else if (due.isBefore(dateOnly(card.createdAt))) {
    status = DueStatus.untracked;
  } else {
    status = paid > 0 ? DueStatus.paid : DueStatus.late;
  }

  return CardDue(
    cut: cut,
    due: due,
    daysLeft: daysLeft,
    statementKurus: statement,
    paidKurus: paid,
    status: status,
    near: near,
  );
}
