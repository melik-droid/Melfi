import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/db/providers.dart';
import '../../data/db/seed.dart';
import '../../data/repos/accounts_repo.dart';
import '../../data/repos/cards_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../domain/card_cycle.dart';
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

  /// The payment due date after the last cut.
  final DateTime due;

  /// Which of the three line patterns the face draws.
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
  });

  final List<AccountView> accounts;
  final List<CardView> cards;
  final CardSort sort;
  final PaymentRef defaultPayment;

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
  final cardViews = [
    for (final c in cards)
      if (c.deletedAt == null && c.archivedAt == null)
        CardView(
          card: c,
          debtKurus: cardDebt(c, moves, purchases, today: today),
          nextCut: nextCutOnOrAfter(c.statementDay, today),
          due: dueAfter(lastCut(c.statementDay, today), c.dueDay),
          art: _art(c.id),
        ),
  ];
  int manual(CardView a, CardView b) {
    final c = a.card.sortOrder.compareTo(b.card.sortOrder);
    return c != 0
        ? c
        : _byCreation(a.card.createdAt, a.card.id, b.card.createdAt, b.card.id);
  }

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

/// Accounts, cards, balances and debts, kept up to date.
final walletProvider = Provider<AsyncValue<Wallet>>((ref) {
  final parts = (
    ref.watch(_accountsStream),
    ref.watch(_cardsStream),
    ref.watch(_movesStream),
    ref.watch(_purchasesStream),
    ref.watch(_settingsStream),
  );
  for (final AsyncValue<Object?> p in [
    parts.$1,
    parts.$2,
    parts.$3,
    parts.$4,
    parts.$5,
  ]) {
    if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
  }
  final (a, c, m, p, s) = (
    parts.$1.value,
    parts.$2.value,
    parts.$3.value,
    parts.$4.value,
    parts.$5.value,
  );
  if (a == null || c == null || m == null || p == null || s == null) {
    return const AsyncLoading();
  }
  return AsyncData(
    buildWallet(
      accounts: a,
      cards: c,
      moves: m,
      purchases: p,
      settings: s,
      today: ref.watch(todayProvider),
    ),
  );
});
