import 'package:drift/drift.dart' show Value;
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/card_due.dart';
import 'package:melfi/domain/debts.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/debts/debts_model.dart';
import 'package:melfi/features/recurring/recurring_model.dart';
import 'package:melfi/features/summary/summary_doc.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import 'debts.dart';
import 'ledger.dart';
import 'recurring.dart';
import 'wallet.dart';

/// The names a person would not want to hand to someone else.
class SummaryNames {
  const SummaryNames({
    this.account = 'Maaş hesabı',
    this.card = 'Maximum',
    this.secondCard = 'Axess',
    this.bank = 'Ziraat',
    this.oldAccount = 'Eski hesap',
    this.oldCard = 'Eski kart',
    this.loan = 'Araba kredisi',
    this.person = 'Ali',
    this.salary = 'Maaş',
    this.market = 'Migros',
    this.tv = 'Televizyon',
    this.coffee = 'Kahve',
    this.netflix = 'Netflix',
    this.power = 'Elektrik',
    this.cash = 'Nakit',
  });

  /// Every name replaced by a marker no other text holds.
  static const marked = SummaryNames(
    account: 'S-hesap',
    card: 'S-kart',
    secondCard: 'S-kart2',
    bank: 'S-banka',
    oldAccount: 'S-arsivhesap',
    oldCard: 'S-eskikart',
    loan: 'S-kredi',
    person: 'S-kisi',
    salary: 'S-satici-maas',
    market: 'S-satici-market',
    tv: 'S-satici-tv',
    coffee: 'S-satici-kahve',
    netflix: 'S-satici-netflix',
    power: 'S-satici-elektrik',
  );

  final String account, card, secondCard, bank, oldAccount, oldCard, loan;
  final String person, salary, market, tv, coffee, netflix, power;

  /// The cash account's name, which the user may change.
  final String cash;

  List<String> get shops => [
    salary,
    market,
    tv,
    coffee,
    netflix,
    power,
    person,
  ];

  List<String> get wallet => [
    account,
    card,
    secondCard,
    bank,
    oldAccount,
    oldCard,
    loan,
  ];
}

CardView _card(
  CardRow row, {
  required int debt,
  int? statement,
  int paid = 0,
}) => CardView(
  card: row,
  debtKurus: debt,
  nextCut: DateTime(2026, 12, 25),
  due: CardDue(
    cut: DateTime(2026, 11, 25),
    due: DateTime(2026, 12, 5),
    daysLeft: 5,
    paidKurus: paid,
    status: DueStatus.upcoming,
    near: true,
    statementKurus: statement,
  ),
  art: 0,
);

/// November's records: ₺42.000 in, ₺6.400,50 out.
List<Movement> summaryMoves(SummaryNames n) => [
  mv(
    'salary',
    kind: 'income',
    amount: 4200000,
    date: DateTime(2026, 11, 1),
    note: n.salary,
    category: 'maas',
    account: 'is',
  ),
  mv(
    'market',
    amount: 150050,
    date: DateTime(2026, 11, 3),
    note: n.market,
    category: 'market',
    card: 'max',
  ),
  mv(
    'transfer',
    kind: 'transfer',
    amount: 50000,
    date: DateTime(2026, 11, 10),
    account: 'is',
    toAccount: cashAccountId,
  ),
  mv(
    'card-pay',
    kind: 'card_payment',
    amount: 200000,
    date: DateTime(2026, 11, 15),
    account: 'is',
    card: 'max',
  ),
  mv(
    'debt-pay',
    kind: 'debt_payment',
    amount: 25000,
    date: DateTime(2026, 11, 16),
    account: 'is',
    debt: 'ali',
  ),
  mv(
    'coffee',
    amount: 45000,
    date: DateTime(2026, 11, 20),
    note: n.coffee,
    category: 'yemek',
    account: cashAccountId,
  ),
  mv(
    'tv-2',
    amount: 100000,
    date: DateTime(2026, 11, 25),
    note: n.tv,
    category: 'diger',
    card: 'max',
    purchase: 'tv',
    installmentNo: 2,
    created: DateTime(2026, 11, 10),
  ),
  loanMove(
    'araba',
    DateTime(2026, 11, 25),
  ).copyWith(note: Value(n.loan), accountId: const Value('is')),
  mv(
    'waiting',
    amount: 99900,
    date: DateTime(2026, 11, 2),
    category: 'market',
    status: 'pending',
  ),
  mv(
    'oct-in',
    kind: 'income',
    amount: 4000000,
    date: DateTime(2026, 10, 5),
    category: 'maas',
    account: 'is',
  ),
  mv(
    'oct-out',
    amount: 100000,
    date: DateTime(2026, 10, 10),
    category: 'market',
    card: 'max',
  ),
];

SummaryData summaryData({
  SummaryNames n = const SummaryNames(),
  YearMonth? month,
  List<Movement>? moves,
}) {
  final araba = loanRow('araba', name: n.loan, bank: n.bank);
  final arabaRule = loanRule('araba', name: n.loan);
  RuleView view(RecurringRule rule, DateTime next) =>
      RuleView(rule: rule, next: next, payment: n.card, payable: true);
  return SummaryData(
    month: month ?? YearMonth(2026, 11),
    today: DateTime(2026, 11, 30),
    moves: moves ?? summaryMoves(n),
    categories: [
      catRow('market', name: 'Market', order: 0, limit: 100000),
      catRow('yemek', name: 'Yemek', order: 1, limit: 100000),
      catRow('diger', name: 'Diğer', fallback: true, order: 2),
      catRow('maas', name: 'Maaş', kind: 'income'),
    ],
    names: {
      cashAccountId: n.cash,
      'is': n.account,
      'old': n.oldAccount,
      'max': n.card,
      'axess': n.secondCard,
      'oldcard': n.oldCard,
      'ali': n.person,
    },
    purchases: {
      'tv': InstallmentPurchase(
        id: 'tv',
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
        cardId: 'max',
        categoryId: 'diger',
        totalKurus: 600000,
        installmentCount: 6,
        purchaseDate: DateTime(2026, 10, 10),
      ),
    },
    wallet: Wallet(
      accounts: [
        AccountView(acc(cashAccountId, name: n.cash, kind: 'cash'), 45000),
        AccountView(
          acc('is', name: n.account, bank: n.bank, limit: 500000),
          -120000,
        ),
      ],
      cards: [
        _card(
          cardRow('max', name: n.card, bank: n.bank, limit: 2400000),
          debt: 600000,
          statement: 350000,
          paid: 200000,
        ),
        _card(
          cardRow('axess', name: n.secondCard, bank: n.bank, limit: 1000000),
          debt: 0,
        ),
      ],
      sort: CardSort.manual,
      defaultPayment: PaymentRef(PaymentKind.account, cashAccountId),
    ),
    debts: DebtsView(
      loans: [
        LoanView(
          loan: araba,
          rule: arabaRule,
          state: const LoanState(paid: 9, leftCount: 15, leftKurus: 5175000),
          writtenCount: 1,
          dates: const [],
          payment: n.account,
          payable: true,
          next: DateTime(2026, 12, 25),
        ),
        LoanView(
          loan: loanRow('bitti', name: 'Biten kredi'),
          rule: loanRule('bitti', name: 'Biten kredi'),
          state: const LoanState(paid: 24, leftCount: 0, leftKurus: 0),
          writtenCount: 0,
          dates: const [],
          payment: n.account,
          payable: true,
          next: null,
        ),
      ],
      debts: [
        DebtView(debtRow('ali', person: n.person), 150000),
        DebtView(debtRow('veli', person: 'Kapanan kişi'), 0),
      ],
    ),
    rules: [
      view(
        rec('netflix', name: n.netflix, amount: 22999, category: 'diger'),
        DateTime(2026, 12, 1),
      ),
      view(
        rec(
          'power',
          name: n.power,
          amount: 64000,
          day: 5,
          variable: true,
          category: 'diger',
        ),
        DateTime(2026, 12, 5),
      ),
      view(arabaRule, DateTime(2026, 12, 25)),
      view(
        rec('paused', name: 'Duran kural', pausedAt: DateTime(2026, 11, 2)),
        DateTime(2026, 12, 1),
      ),
    ],
  );
}
