import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

/// "Today" for wallet widget tests.
final walletToday = DateTime(2026, 11, 30);
final _t0 = DateTime(2026, 11, 1, 9);

Account acc(
  String id, {
  String? name,
  String kind = 'bank',
  String? bank = 'Banka',
  int balance = 0,
  int? limit,
  DateTime? created,
}) => Account(
  id: id,
  createdAt: created ?? _t0,
  updatedAt: _t0,
  name: name ?? id,
  kind: kind,
  bankName: kind == 'cash' ? null : bank,
  openingBalanceKurus: balance,
  openingAt: _t0,
  overdraftLimitKurus: limit,
  sortOrder: 0,
);

Account cashAcc({int balance = 0}) =>
    acc(cashAccountId, name: 'Nakit', kind: 'cash', balance: balance);

CardRow cardRow(
  String id, {
  String? name,
  String bank = 'İş Bankası',
  String? last4 = '4821',
  int theme = 0,
  int? pattern,
  int debt = 0,
  int limit = 6000000,
  int cut = 25,
  int due = 5,
  int order = 0,
  DateTime? created,
  DateTime? opened,
}) => CardRow(
  id: id,
  createdAt: created ?? _t0,
  updatedAt: _t0,
  name: name ?? id,
  bankName: bank,
  last4: last4,
  theme: theme,
  pattern: pattern,
  limitKurus: limit,
  openingDebtKurus: debt,
  openingAt: opened ?? _t0,
  statementDay: cut,
  dueDay: due,
  sortOrder: order,
);

Wallet testWallet({
  List<Account>? accounts,
  List<CardRow> cards = const [],
  Map<String, String> settings = const {},
  List<Movement> moves = const [],
  List<CardStatement> statements = const [],
  DateTime? today,
}) => buildWallet(
  accounts: accounts ?? [cashAcc()],
  cards: cards,
  moves: moves,
  purchases: const [],
  statements: statements,
  settings: settings,
  today: today ?? walletToday,
);

/// Records what the screens ask the accounts repository to do.
class FakeAccounts implements AccountsRepo {
  final calls = <String>[];

  /// Completes each call; tests may hold it to catch double submits.
  Future<void> Function()? delay;

  Future<void> _wait() async => delay?.call();

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Stream<List<Account>> watchActive() => const Stream.empty();

  @override
  Future<String> add({
    required String name,
    String? bankName,
    required int balanceKurus,
    int? overdraftLimitKurus,
  }) async {
    calls.add('add $name|$bankName|$balanceKurus|$overdraftLimitKurus');
    await _wait();
    return 'new';
  }

  @override
  Future<void> update(
    String id, {
    required String name,
    String? bankName,
    int? overdraftLimitKurus,
  }) async => calls.add('update $id $name|$bankName|$overdraftLimitKurus');

  @override
  Future<void> correctBalance(String id, int balanceKurus) async =>
      calls.add('correctBalance $id $balanceKurus');

  @override
  Future<String?> archive(String id) async {
    calls.add('archive $id');
    await _wait();
    return 'account:$id';
  }

  @override
  Future<void> restore(Account snapshot, {String? defaultPayment}) async =>
      calls.add('restore ${snapshot.id} $defaultPayment');

  @override
  Future<void> remove(String id) async => calls.add('remove $id');
}

/// Records what the screens ask the cards repository to do.
class FakeCards implements CardsRepo {
  final calls = <String>[];
  Future<void> Function()? delay;

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Stream<List<CardRow>> watchActive() => const Stream.empty();

  @override
  Future<String> add({
    required String name,
    required String bankName,
    String? last4,
    required int theme,
    int? pattern,
    required int limitKurus,
    required int debtKurus,
    required int statementDay,
    required int dueDay,
  }) async {
    lastPattern = pattern;
    calls.add(
      'add $name|$bankName|$last4|$theme|$limitKurus|$debtKurus|'
      '$statementDay|$dueDay',
    );
    await delay?.call();
    return 'new';
  }

  @override
  Future<void> update(
    String id, {
    required String name,
    required String bankName,
    String? last4,
    required int theme,
    int? pattern,
    required int limitKurus,
    required int statementDay,
    required int dueDay,
  }) async {
    lastPattern = pattern;
    calls.add(
      'update $id $name|$bankName|$last4|$theme|$limitKurus|'
      '$statementDay|$dueDay',
    );
  }

  /// The pattern the last add or update saved.
  int? lastPattern;

  @override
  Future<void> correctDebt(String id, int debtKurus) async =>
      calls.add('correctDebt $id $debtKurus');

  @override
  Future<String?> archive(String id) async {
    calls.add('archive $id');
    await delay?.call();
    return null;
  }

  @override
  Future<void> restore(CardRow snapshot, {String? defaultPayment}) async =>
      calls.add('restore ${snapshot.id} $defaultPayment');

  @override
  Future<void> remove(String id) async => calls.add('remove $id');

  /// Makes a reorder fail.
  bool failReorder = false;

  @override
  Future<void> reorder(List<String> ids) async {
    await delay?.call();
    if (failReorder) throw StateError('reorder failed');
    calls.add('reorder ${ids.join(',')}');
  }

  @override
  Future<void> restoreOrder(Map<String, int> sortOrders, CardSort sort) async {
    final orders = [
      for (final e
          in sortOrders.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key)))
        '${e.key}:${e.value}',
    ];
    calls.add('restoreOrder ${orders.join(',')} ${sort.name}');
  }

  @override
  Future<void> resetOrder() async => calls.add('resetOrder');
}

/// Records the wallet settings the screens change.
class FakeWalletSettings implements WalletSettings {
  final calls = <String>[];

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Future<void> saveSort(CardSort sort) async => calls.add('sort ${sort.name}');

  @override
  Future<void> saveDefault(PaymentRef ref) async =>
      calls.add('default ${ref.encode()}');

  @override
  Future<void> saveWarnDays(int days) async => calls.add('warnDays $days');
}
