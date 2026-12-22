import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/wallet_math.dart';

final today = DateTime(2026, 11, 30);
final openedAt = DateTime(2026, 11, 1, 9);
final later = DateTime(2026, 11, 10, 9);

Account acc({int opening = 100000}) => Account(
  id: 'a',
  createdAt: openedAt,
  updatedAt: openedAt,
  name: 'Banka',
  kind: 'bank',
  openingBalanceKurus: opening,
  openingAt: openedAt,
  sortOrder: 0,
);

CardRow card({int opening = 0}) => CardRow(
  id: 'c',
  createdAt: openedAt,
  updatedAt: openedAt,
  name: 'Maximum',
  bankName: 'İş Bankası',
  theme: 0,
  limitKurus: 6000000,
  openingDebtKurus: opening,
  openingAt: openedAt,
  statementDay: 25,
  dueDay: 5,
  sortOrder: 0,
);

var _n = 0;
Movement mv(
  String kind,
  int amount, {
  String? account,
  String? card,
  String? to,
  String? purchase,
  DateTime? date,
  DateTime? createdAt,
  String status = 'posted',
  DateTime? deletedAt,
}) => Movement(
  id: 'm${_n++}',
  createdAt: createdAt ?? later,
  updatedAt: createdAt ?? later,
  deletedAt: deletedAt,
  kind: kind,
  amountKurus: amount,
  date: date ?? DateTime(2026, 11, 10),
  accountId: account,
  cardId: card,
  toAccountId: to,
  purchaseId: purchase,
  installmentNo: purchase == null ? null : 1,
  status: status,
  generated: false,
);

InstallmentPurchase purchase(
  int total, {
  DateTime? date,
  DateTime? createdAt,
}) => InstallmentPurchase(
  id: 'p',
  createdAt: createdAt ?? later,
  updatedAt: createdAt ?? later,
  cardId: 'c',
  categoryId: 'cat',
  totalKurus: total,
  installmentCount: 6,
  purchaseDate: date ?? DateTime(2026, 11, 10),
);

void main() {
  test('balance sums every kind', () {
    final moves = [
      mv('income', 50000, account: 'a'),
      mv('expense', 20000, account: 'a'),
      mv('card_payment', 10000, account: 'a', card: 'c'),
      mv('debt_payment', 5000, account: 'a'),
      mv('transfer', 3000, account: 'a', to: 'b'),
      mv('transfer', 2000, account: 'b', to: 'a'),
      mv('expense', 999, account: 'b'),
      mv('expense', 999, card: 'c'),
    ];
    expect(accountBalance(acc(), moves, today: today), 114000);
  });

  test('balance ignores old, pending, deleted and future rows', () {
    for (final m in [
      mv('expense', 1, account: 'a', date: DateTime(2026, 10, 31)),
      mv('expense', 1, account: 'a', status: 'pending'),
      mv('expense', 1, account: 'a', status: 'skipped'),
      mv('expense', 1, account: 'a', deletedAt: later),
      mv('expense', 1, account: 'a', date: DateTime(2026, 12, 1)),
      mv(
        'expense',
        1,
        account: 'a',
        date: DateTime(2026, 11, 1),
        createdAt: DateTime(2026, 11, 1, 8),
      ),
    ]) {
      expect(accountBalance(acc(), [m], today: today), 100000);
    }
  });

  test('negative balance is allowed', () {
    expect(
      accountBalance(acc(opening: 0), [
        mv('expense', 6000000, account: 'a'),
      ], today: today),
      -6000000,
    );
  });

  test('debt counts purchase totals, not installments', () {
    final moves = [
      mv('expense', 1000, card: 'c'),
      for (var i = 0; i < 6; i++)
        mv(
          'expense',
          1000,
          card: 'c',
          purchase: 'p',
          date: DateTime(2026, 11 + i, 25),
        ),
      mv('card_payment', 2000, account: 'a', card: 'c'),
      mv('expense', 999, card: 'other'),
    ];
    expect(cardDebt(card(), moves, [purchase(6000)], today: today), 5000);
  });

  test('overpaid debt goes negative', () {
    expect(
      cardDebt(
        card(opening: 1000),
        [mv('card_payment', 3000, account: 'a', card: 'c')],
        const [],
        today: today,
      ),
      -2000,
    );
  });

  test('purchase before opening does not count', () {
    expect(
      cardDebt(card(), const [], [
        purchase(6000, date: DateTime(2026, 10, 2)),
      ], today: today),
      0,
    );
  });

  test('deleted purchase does not count', () {
    final p = purchase(6000).copyWith(deletedAt: Value(later));
    expect(cardDebt(card(), const [], [p], today: today), 0);
  });
}
