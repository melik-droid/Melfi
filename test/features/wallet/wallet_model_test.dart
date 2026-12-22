import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

final today = DateTime(2026, 11, 30);
final t0 = DateTime(2026, 11, 1, 9);

Account acc(
  String id, {
  String kind = 'bank',
  int balance = 0,
  int? limit,
  DateTime? created,
  DateTime? archived,
}) => Account(
  id: id,
  createdAt: created ?? t0,
  updatedAt: t0,
  name: id,
  kind: kind,
  openingBalanceKurus: balance,
  openingAt: t0,
  overdraftLimitKurus: limit,
  archivedAt: archived,
  sortOrder: 0,
);

CardRow card(
  String id, {
  int debt = 0,
  int limit = 6000000,
  int order = 0,
  DateTime? created,
  DateTime? archived,
  int? pattern,
}) => CardRow(
  id: id,
  pattern: pattern,
  createdAt: created ?? t0,
  updatedAt: t0,
  name: id,
  bankName: 'Banka',
  theme: 0,
  limitKurus: limit,
  openingDebtKurus: debt,
  openingAt: t0,
  statementDay: 25,
  dueDay: 5,
  archivedAt: archived,
  sortOrder: order,
);

Wallet build({
  List<Account>? accounts,
  List<CardRow> cards = const [],
  Map<String, String> settings = const {},
  List<CardStatement> statements = const [],
}) => buildWallet(
  accounts: accounts ?? [acc(cashAccountId, kind: 'cash')],
  cards: cards,
  moves: const [],
  purchases: const [],
  statements: statements,
  settings: settings,
  today: today,
);

CardStatement statement(String cardId, int amount, DateTime cut) =>
    CardStatement(
      id: 's-$cardId',
      createdAt: t0,
      updatedAt: t0,
      cardId: cardId,
      cutDate: cut,
      amountKurus: amount,
    );

void main() {
  final cash = PaymentRef(PaymentKind.account, cashAccountId);

  test('accounts: banks by creation, then cash', () {
    final w = build(
      accounts: [
        acc(cashAccountId, kind: 'cash'),
        acc('b', created: DateTime(2026, 11, 3)),
        acc('a', created: DateTime(2026, 11, 2)),
      ],
    );
    expect(w.accounts.map((a) => a.account.id), ['a', 'b', cashAccountId]);
    expect(w.accounts.last.isCash, isTrue);
  });

  test('overdraft use and share', () {
    final w = build(
      accounts: [
        acc(cashAccountId, kind: 'cash'),
        acc('a', balance: -250000, limit: 1000000),
        acc('b', balance: -2000000, limit: 1000000),
        acc('c', balance: 5000),
      ],
    );
    final a = w.accounts.firstWhere((v) => v.account.id == 'a');
    expect(a.overdraftUsedKurus, 250000);
    expect(a.overdraftShare, 0.25);
    expect(w.accounts.firstWhere((v) => v.account.id == 'b').overdraftShare, 1);
    final c = w.accounts.firstWhere((v) => v.account.id == 'c');
    expect(c.overdraftUsedKurus, 0);
    expect(c.overdraftShare, 0);
    expect(w.totalBalance, -250000 - 2000000 + 5000);
  });

  test('archived rows are left out', () {
    final w = build(
      accounts: [
        acc(cashAccountId, kind: 'cash'),
        acc('a', archived: t0),
      ],
      cards: [card('x', archived: t0)],
    );
    expect(w.accounts, hasLength(1));
    expect(w.cards, isEmpty);
  });

  test('card order: manual, by debt, by remaining limit', () {
    final cards = [
      card('a', debt: 100, limit: 1000, order: 2),
      card('b', debt: 500, limit: 5000, order: 0),
      card('c', debt: 300, limit: 400, order: 1),
    ];
    List<String> ids(String? sort) => build(
      cards: cards,
      settings: {cardSortKey: ?sort},
    ).cards.map((c) => c.card.id).toList();
    expect(ids(null), ['b', 'c', 'a']);
    expect(ids('manual'), ['b', 'c', 'a']);
    expect(ids('nonsense'), ['b', 'c', 'a']);
    expect(ids('debt'), ['b', 'c', 'a']);
    expect(ids('left'), ['b', 'a', 'c']);
    expect(build(settings: {cardSortKey: 'debt'}).sort, CardSort.debt);
  });

  test('hand order: the stored ids first, then the cards it does not name', () {
    final cards = [
      card('a', order: 0),
      card('b', order: 1),
      card('c', order: 2),
    ];
    List<String> ids(String? order, [List<CardRow>? of]) => build(
      cards: of ?? cards,
      settings: {cardOrderKey: ?order},
    ).cards.map((c) => c.card.id).toList();

    expect(ids(null), ['a', 'b', 'c']);
    expect(ids(''), ['a', 'b', 'c']);
    expect(ids('c,a'), ['c', 'a', 'b']);
    // A deleted card's id stays in the order and is passed over.
    expect(ids('gone,c,a'), ['c', 'a', 'b']);
    // Cards added after the reorder come last, among themselves as before.
    expect(ids('c,a', [...cards, card('0', order: 3)]), ['c', 'a', 'b', '0']);

    expect(build().order, isNull);
    expect(build(settings: {cardOrderKey: 'c,a'}).order, 'c,a');
  });

  test('equal debt or limit falls back to the hand order', () {
    final cards = [card('a', order: 0), card('b', order: 1)];
    for (final sort in ['debt', 'left']) {
      final w = build(
        cards: cards,
        settings: {cardSortKey: sort, cardOrderKey: 'b,a'},
      );
      expect(w.cards.map((c) => c.card.id), ['b', 'a'], reason: sort);
    }
  });

  test('totals clamp per card and shares stay within 0–1', () {
    final w = build(
      cards: [
        card('a', debt: -2000, limit: 6000000),
        card('b', debt: 9000000, limit: 6000000),
      ],
    );
    expect(w.totalDebt, 9000000);
    expect(w.totalLeft, 6000000 + 2000);
    final a = w.cards.firstWhere((c) => c.card.id == 'a');
    final b = w.cards.firstWhere((c) => c.card.id == 'b');
    expect(a.overpaid, isTrue);
    expect(a.usedShare, 0);
    expect(b.overLimit, isTrue);
    expect(b.leftKurus, -3000000);
    expect(b.usedShare, 1);
  });

  test('card dates', () {
    final v = build(cards: [card('a')]).cards.single;
    expect(v.nextCut, DateTime(2026, 12, 25));
    expect(v.due.due, DateTime(2026, 12, 5));
  });

  test('warn days: 0, 3, 5 or 7, otherwise 5', () {
    expect(build().warnDays, 5);
    for (final days in [0, 3, 5, 7]) {
      expect(build(settings: {dueWarnDaysKey: '$days'}).warnDays, days);
    }
    for (final junk in ['4', '-1', 'x', '']) {
      expect(parseWarnDays(junk), 5);
    }
  });

  test('warnings: asking or warning cards, soonest due first', () {
    final cut = DateTime(2026, 11, 25);
    final cards = [
      // Asks; due in 5 days.
      card('ask', debt: 100, order: 0),
      // Statement left, due in 5 days.
      card('soon', debt: 100, order: 1),
      // No debt, nothing to say.
      card('none', order: 2),
      // Paid statement.
      card('paid', debt: 100, order: 3),
    ];
    final statements = [statement('soon', 100, cut), statement('paid', 0, cut)];
    final w = build(cards: cards, statements: statements);
    expect(w.warnings.map((c) => c.card.id), ['ask', 'soon']);
    expect(w.hasUrgent, isTrue);

    // Off: the statement question stays, the yellow warning goes.
    final off = build(
      cards: cards,
      statements: statements,
      settings: {dueWarnDaysKey: '0'},
    );
    expect(off.warnings.map((c) => c.card.id), ['ask']);
    expect(off.hasUrgent, isFalse);
  });

  test('art follows the id, not the position', () {
    final w1 = build(cards: [card('a', order: 0), card('bb', order: 1)]);
    final w2 = build(cards: [card('a', order: 1), card('bb', order: 0)]);
    int art(Wallet w, String id) =>
        w.cards.firstWhere((c) => c.card.id == id).art;
    expect(art(w1, 'a'), art(w2, 'a'));
    expect(art(w1, 'a'), 'a'.codeUnitAt(0) % 3);
  });

  test('a stored pattern wins over the id\'s', () {
    final w = build(cards: [card('a', pattern: 7), card('bb')]);
    expect(w.cards.firstWhere((c) => c.card.id == 'a').art, 7);
    expect(w.cards.firstWhere((c) => c.card.id == 'bb').art, (98 * 2) % 3);
  });

  test('default payment resolves to cash when missing or gone', () {
    final cards = [card('x'), card('gone', archived: t0)];
    Wallet w(String? s) =>
        build(cards: cards, settings: {defaultPaymentKey: ?s});
    expect(w(null).defaultPayment, cash);
    expect(w('junk').defaultPayment, cash);
    expect(w('card:gone').defaultPayment, cash);
    expect(w('card:nope').defaultPayment, cash);
    expect(w('account:x').defaultPayment, cash);
    expect(w('card:x').defaultPayment, const PaymentRef(PaymentKind.card, 'x'));
  });
}
