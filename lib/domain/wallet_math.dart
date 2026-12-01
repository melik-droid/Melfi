import '../core/format/dates.dart';
import '../data/db/database.dart';
import 'opening.dart';

/// Whether [m] is a confirmed, live record that falls after the opening.
bool _counts(Movement m, DateTime openingAt, DateTime today) =>
    m.deletedAt == null &&
    m.status == 'posted' &&
    !m.date.isAfter(dateOnly(today)) &&
    countsAfterOpening(
      date: m.date,
      createdAt: m.createdAt,
      openingAt: openingAt,
    );

/// The account's balance now (spec 8.2).
int accountBalance(
  Account a,
  Iterable<Movement> moves, {
  required DateTime today,
}) {
  var balance = a.openingBalanceKurus;
  for (final m in moves) {
    if (m.accountId != a.id && m.toAccountId != a.id) continue;
    if (!_counts(m, a.openingAt, today)) continue;
    if (m.kind == 'income' || m.toAccountId == a.id) {
      balance += m.amountKurus;
    } else {
      // expense, card payment, debt payment, transfer out
      balance -= m.amountKurus;
    }
  }
  return balance;
}

/// The card's debt now (spec 8.4). Installment purchases count with their
/// full total on the purchase day; their monthly movements do not.
int cardDebt(
  CardRow c,
  Iterable<Movement> moves,
  Iterable<InstallmentPurchase> purchases, {
  required DateTime today,
}) {
  var debt = c.openingDebtKurus;
  for (final m in moves) {
    if (m.cardId != c.id || m.purchaseId != null) continue;
    if (!_counts(m, c.openingAt, today)) continue;
    if (m.kind == 'expense') debt += m.amountKurus;
    if (m.kind == 'card_payment') debt -= m.amountKurus;
  }
  for (final p in purchases) {
    if (p.cardId != c.id || p.deletedAt != null) continue;
    if (p.purchaseDate.isAfter(dateOnly(today))) continue;
    if (!countsAfterOpening(
      date: p.purchaseDate,
      createdAt: p.createdAt,
      openingAt: c.openingAt,
    )) {
      continue;
    }
    debt += p.totalKurus;
  }
  return debt;
}
