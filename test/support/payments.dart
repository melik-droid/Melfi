import 'package:melfi/data/db/database.dart';
import 'package:melfi/features/debts/debts_model.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import 'debts.dart';
import 'wallet.dart';

Movement cardPayment(
  int amount,
  DateTime date, {
  String cardId = 'max',
  String account = 'is',
}) => Movement(
  id: 'pay-$amount-${date.month}-${date.day}',
  createdAt: date,
  updatedAt: date,
  kind: 'card_payment',
  amountKurus: amount,
  date: date,
  accountId: account,
  cardId: cardId,
  status: 'posted',
  generated: false,
);

CardStatement statementRow(
  int amount, {
  String cardId = 'max',
  DateTime? cut,
}) => CardStatement(
  id: 's-$cardId',
  createdAt: DateTime(2026, 11, 25),
  updatedAt: DateTime(2026, 11, 25),
  cardId: cardId,
  cutDate: cut ?? DateTime(2026, 11, 25),
  amountKurus: amount,
);

/// Maximum (cut 25, due 5) owing [debt] before a payment of [paid] on 26 Nov,
/// with a statement of [statement]; Maaş hesabı holds ₺10.000 before it.
Wallet paymentWallet({
  int debt = 100000,
  int paid = 30000,
  int? statement = 80000,
  DateTime? today,
  Map<String, String> settings = const {},
}) => testWallet(
  accounts: [
    cashAcc(),
    acc('is', name: 'Maaş hesabı', balance: 1000000),
  ],
  cards: [cardRow('max', name: 'Maximum', debt: debt)],
  moves: [if (paid > 0) cardPayment(paid, DateTime(2026, 11, 26))],
  statements: [if (statement != null) statementRow(statement)],
  settings: settings,
  today: today,
);

/// Ali is owed ₺3.000, of which ₺1.500 is left after a payment of ₺500.
DebtsView aliDebts() => DebtsView(
  loans: const [],
  debts: [
    DebtView(
      debtRow('ali', person: 'Ali', total: 300000, paid: 100000),
      150000,
    ),
  ],
);
