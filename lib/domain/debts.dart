import '../core/format/dates.dart';
import '../data/db/database.dart';

/// How far a loan has been paid (spec 8.8). No interest is counted.
class LoanState {
  const LoanState({
    required this.paid,
    required this.leftCount,
    required this.leftKurus,
  });

  final int paid;
  final int leftCount;
  final int leftKurus;

  bool get closed => leftCount == 0;
}

/// Installments paid are those entered with the loan plus the ones written
/// since and still there.
LoanState loanState(Loan loan, Iterable<Movement> moves) {
  var written = 0;
  for (final m in moves) {
    if (m.loanId == loan.id && m.deletedAt == null && m.status == 'posted') {
      written++;
    }
  }
  final paid = (loan.paidAtStart + written).clamp(0, loan.totalCount);
  final left = loan.totalCount - paid;
  return LoanState(
    paid: paid,
    leftCount: left,
    leftKurus: left * loan.installmentKurus,
  );
}

/// What is still owed on a personal debt; never below zero.
int debtLeft(PersonalDebt debt, Iterable<Movement> moves) {
  var left = debt.totalKurus - debt.paidAtStartKurus;
  for (final m in moves) {
    if (m.personalDebtId != debt.id || m.kind != 'debt_payment') continue;
    if (m.deletedAt != null || m.status != 'posted') continue;
    left -= m.amountKurus;
  }
  return left > 0 ? left : 0;
}

/// Whether the month of [today] already has its installment for a loan paid on
/// [day]: one of the [written] dates falls in it, the rule has already moved
/// past today ([through], after the day was changed), or the day is being moved
/// away from an [oldDay] that has passed.
bool monthSettled(
  DateTime today, {
  required int day,
  int? oldDay,
  DateTime? through,
  required Iterable<DateTime> written,
}) {
  if (written.any((d) => d.year == today.year && d.month == today.month)) {
    return true;
  }
  if (through != null && through.isAfter(dateOnly(today))) return true;
  return oldDay != null &&
      oldDay != day &&
      !clampDay(today.year, today.month, oldDay).isAfter(dateOnly(today));
}

/// The date from which a loan saved on [today] writes installments. When today
/// is the payment [day], [todayCounted] says the user already counted it.
DateTime installmentFrom(
  DateTime today, {
  required int day,
  required bool settled,
  required bool todayCounted,
}) {
  final now = dateOnly(today);
  if (settled) return DateTime(now.year, now.month + 1);
  if (todayCounted && clampDay(now.year, now.month, day) == now) {
    return DateTime(now.year, now.month, now.day + 1);
  }
  return now;
}
