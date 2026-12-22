import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/db/providers.dart';
import '../../data/db/seed.dart';
import '../../data/repos/accounts_repo.dart';
import '../../data/repos/cards_repo.dart';
import '../../data/repos/statements_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../domain/card_cycle.dart';
import '../../domain/card_due.dart';
import '../../domain/wallet_math.dart';

class AccountView {
  const AccountView(this.account, this.balanceKurus);

  final Account account;
  final int balanceKurus;

  bool get isCash => account.kind == 'cash';

  /// How much of the overdraft (KMH) is in use.
  int get overdraftUsedKurus => balanceKurus < 0 ? -balanceKurus : 0;

  /// [overdraftUsedKurus] over the limit, 0–1; 0 without a limit.
  double get overdraftShare {
    final limit = account.overdraftLimitKurus ?? 0;
    if (limit <= 0) return 0;
    return (overdraftUsedKurus / limit).clamp(0, 1).toDouble();
  }
}

class CardView {
  const CardView({
    required this.card,
    required this.debtKurus,
    required this.nextCut,
    required this.due,
    required this.art,
  });

  final CardRow card;
  final int debtKurus;

  /// The next statement cut, today included.
  final DateTime nextCut;

  /// The period since the last cut: due date, statement and warnings.
  final CardDue due;

  /// Which line pattern the face draws: the stored one, or for a card from
  /// before patterns could be picked, the one its id gives.
  final int art;

  int get leftKurus => card.limitKurus - debtKurus;
  bool get overLimit => leftKurus < 0;
  bool get overpaid => debtKurus < 0;
  double get usedShare => (debtKurus / card.limitKurus).clamp(0, 1).toDouble();
}

class Wallet {
  const Wallet({
    required this.accounts,
    required this.cards,
    required this.sort,
    required this.defaultPayment,
    this.warnDays = 5,
    this.order,
  });

  final List<AccountView> accounts;
  final List<CardView> cards;
  final CardSort sort;
  final PaymentRef defaultPayment;

  /// The warning threshold in days; 0 when warnings are off.
  final int warnDays;

  /// The stored hand order as it is, for an undo; null when none is stored.
  final String? order;

  /// Cards asking for their statement amount or warning, soonest due first.
  List<CardView> get warnings {
    final found = [
      for (final (i, c) in cards.indexed)
        if (c.due.status == DueStatus.ask || c.due.warns) (i, c),
    ];
    found.sort(
      (a, b) =>
          _then(a.$2.due.daysLeft.compareTo(b.$2.due.daysLeft), a.$1 - b.$1),
    );
    return [for (final f in found) f.$2];
  }

  /// Whether a card's payment is near or late.
  bool get hasUrgent => cards.any((c) => c.due.warns);

  int get totalBalance => accounts.fold(0, (s, a) => s + a.balanceKurus);
  int get totalDebt =>
      cards.fold(0, (s, c) => s + (c.debtKurus > 0 ? c.debtKurus : 0));
  int get totalLeft =>
      cards.fold(0, (s, c) => s + (c.leftKurus > 0 ? c.leftKurus : 0));
}

int _art(String id) => id.codeUnits.fold(0, (a, b) => a + b) % 3;

int _byCreation(DateTime a, String aId, DateTime b, String bId) {
  final c = a.compareTo(b);
  return c != 0 ? c : aId.compareTo(bId);
}

/// The wallet as the screens show it.
Wallet buildWallet({
  required List<Account> accounts,
  required List<CardRow> cards,
  required List<Movement> moves,
  required List<InstallmentPurchase> purchases,
  required Map<String, String> settings,
  List<CardStatement> statements = const [],
  required DateTime today,
}) {
  final liveAccounts = [
    for (final a in accounts)
      if (a.deletedAt == null && a.archivedAt == null) a,
  ];
  final banks = liveAccounts.where((a) => a.kind != 'cash').toList()
    ..sort((a, b) => _byCreation(a.createdAt, a.id, b.createdAt, b.id));
  final accountViews = [
    for (final a in [...banks, ...liveAccounts.where((a) => a.kind == 'cash')])
      AccountView(a, accountBalance(a, moves, today: today)),
  ];

  final sort = parseCardSort(settings[cardSortKey]);
  final warnDays = parseWarnDays(settings[dueWarnDaysKey]);
  CardView view(CardRow c) {
    final debt = cardDebt(c, moves, purchases, today: today);
    return CardView(
      card: c,
      debtKurus: debt,
      nextCut: nextCutOnOrAfter(c.statementDay, today),
      due: cardDue(
        c,
        moves: moves,
        statements: statements,
        debtKurus: debt,
        warnDays: warnDays,
        today: today,
      ),
      art: c.pattern ?? _art(c.id),
    );
  }

  final cardViews = [
    for (final c in cards)
      if (c.deletedAt == null && c.archivedAt == null) view(c),
  ];
  // By the stored order; the cards it does not name come after it, by the
  // position they had before it.
  final order = parseCardOrder(settings[cardOrderKey]);
  final places = {for (final (i, id) in order.indexed) id: i};
  int place(CardView v) => places[v.card.id] ?? order.length;
  int manual(CardView a, CardView b) => _then(
    place(a).compareTo(place(b)),
    _then(
      a.card.sortOrder.compareTo(b.card.sortOrder),
      _byCreation(a.card.createdAt, a.card.id, b.card.createdAt, b.card.id),
    ),
  );

  cardViews.sort(
    (a, b) => switch (sort) {
      CardSort.manual => manual(a, b),
      CardSort.debt => _then(b.debtKurus.compareTo(a.debtKurus), manual(a, b)),
      CardSort.left => _then(b.leftKurus.compareTo(a.leftKurus), manual(a, b)),
    },
  );

  final cash = PaymentRef(PaymentKind.account, cashAccountId);
  final stored = PaymentRef.parse(settings[defaultPaymentKey]);
  final exists = switch (stored?.kind) {
    PaymentKind.account => accountViews.any((a) => a.account.id == stored!.id),
    PaymentKind.card => cardViews.any((c) => c.card.id == stored!.id),
    null => false,
  };

  return Wallet(
    accounts: accountViews,
    cards: cardViews,
    sort: sort,
    defaultPayment: exists ? stored! : cash,
    warnDays: warnDays,
    order: settings[cardOrderKey],
  );
}

int _then(int first, int second) => first != 0 ? first : second;

final _accountsStream = StreamProvider<List<Account>>(
  (ref) => ref.watch(accountsRepoProvider).watchActive(),
);

final _cardsStream = StreamProvider<List<CardRow>>(
  (ref) => ref.watch(cardsRepoProvider).watchActive(),
);

final _movesStream = StreamProvider<List<Movement>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.movements,
  )..where((m) => m.deletedAt.isNull() & m.status.equals('posted'))).watch();
});

final _purchasesStream = StreamProvider<List<InstallmentPurchase>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.installmentPurchases,
  )..where((p) => p.deletedAt.isNull())).watch();
});

final _settingsStream = StreamProvider<Map<String, String>>((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .select(db.settings)
      .watch()
      .map((rows) => {for (final r in rows) r.key: r.value});
});

final _statementsStream = StreamProvider<List<CardStatement>>(
  (ref) => ref.watch(statementsRepoProvider).watchAll(),
);

/// Accounts, cards, balances and debts, kept up to date.
final walletProvider = Provider<AsyncValue<Wallet>>((ref) {
  final parts = (
    ref.watch(_accountsStream),
    ref.watch(_cardsStream),
    ref.watch(_movesStream),
    ref.watch(_purchasesStream),
    ref.watch(_settingsStream),
    ref.watch(_statementsStream),
  );
  for (final AsyncValue<Object?> p in [
    parts.$1,
    parts.$2,
    parts.$3,
    parts.$4,
    parts.$5,
    parts.$6,
  ]) {
    if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
  }
  final (a, c, m, p, s, t) = (
    parts.$1.value,
    parts.$2.value,
    parts.$3.value,
    parts.$4.value,
    parts.$5.value,
    parts.$6.value,
  );
  if (a == null ||
      c == null ||
      m == null ||
      p == null ||
      s == null ||
      t == null) {
    return const AsyncLoading();
  }
  return AsyncData(
    buildWallet(
      accounts: a,
      cards: c,
      moves: m,
      purchases: p,
      settings: s,
      statements: t,
      today: ref.watch(todayProvider),
    ),
  );
});
