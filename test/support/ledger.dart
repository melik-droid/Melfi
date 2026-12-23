import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:melfi/features/savings/savings_model.dart';

import 'savings.dart';

import 'package:melfi/app/prefs.dart';
import 'package:melfi/core/format/text.dart';
import 'package:melfi/data/db/converters.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/platform/notification_gateway.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/statements_repo.dart';
import 'package:melfi/features/debts/debts_model.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/user_edits.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import 'edits.dart';
import 'notices.dart';

import 'wallet.dart';

/// "Today" for ledger tests.
final ledgerToday = DateTime(2026, 11, 30);
final _t0 = DateTime(2026, 11, 1, 9);
const _day = DateOnlyConverter();

Movement mv(
  String id, {
  String kind = 'expense',
  int amount = 10000,
  DateTime? date,
  String? note,
  String? category,
  String? account,
  String? card,
  String? toAccount,
  String? debt,
  String? purchase,
  int? installmentNo,
  String status = 'posted',
  DateTime? created,
  DateTime? deletedAt,
}) => Movement(
  id: id,
  createdAt: created ?? _t0,
  updatedAt: _t0,
  deletedAt: deletedAt,
  kind: kind,
  amountKurus: amount,
  date: date ?? ledgerToday,
  note: note,
  categoryId: category,
  accountId: account,
  cardId: card,
  toAccountId: toAccount,
  personalDebtId: debt,
  purchaseId: purchase,
  installmentNo: installmentNo,
  status: status,
  generated: false,
);

Category catRow(
  String id, {
  required String name,
  String kind = 'expense',
  String icon = 'tag',
  int? color,
  List<String> keywords = const [],
  bool fallback = false,
  int order = 0,
  int? limit,
  DateTime? created,
  DateTime? deletedAt,
}) => Category(
  id: id,
  createdAt: created ?? _t0,
  updatedAt: _t0,
  deletedAt: deletedAt,
  name: name,
  nameKey: trLower(name),
  kind: kind,
  icon: icon,
  color: color,
  keywords: keywords,
  monthlyLimitKurus: limit,
  isFallback: fallback,
  sortOrder: order,
);

InstallmentPurchase purchaseRow(
  String id, {
  String card = 'max',
  String category = 'diger',
  String? note,
  int total = 6000,
  int count = 6,
  DateTime? date,
  DateTime? created,
  DateTime? deletedAt,
}) => InstallmentPurchase(
  id: id,
  createdAt: created ?? _t0,
  updatedAt: _t0,
  deletedAt: deletedAt,
  cardId: card,
  categoryId: category,
  note: note,
  totalKurus: total,
  installmentCount: count,
  purchaseDate: date ?? ledgerToday,
);

final List<Category> sampleCategories = [
  catRow(
    'market',
    name: 'Market',
    icon: 'shopping-cart',
    keywords: const ['migros', 'bim', 'a101', 'şok', 'market'],
    order: 0,
  ),
  catRow(
    'yemek',
    name: 'Yemek',
    icon: 'utensils',
    keywords: const ['kahve', 'yemek', 'restoran', 'döner'],
    order: 1,
  ),
  catRow(
    'ulasim',
    name: 'Ulaşım',
    icon: 'car',
    keywords: const ['shell', 'opet', 'taksi', 'metro', 'benzin'],
    order: 2,
  ),
  catRow('diger', name: 'Diğer', icon: 'ellipsis', fallback: true, order: 3),
  catRow('maas', name: 'Maaş', kind: 'income', icon: 'briefcase', order: 0),
  catRow('ekis', name: 'Ek iş', kind: 'income', icon: 'laptop', order: 1),
  catRow(
    'diger-gelir',
    name: 'Diğer',
    kind: 'income',
    icon: 'ellipsis',
    fallback: true,
    order: 2,
  ),
];

final Map<String, String> _defaultNames = {
  cashAccountId: 'Nakit',
  'is': 'Maaş hesabı',
  'max': 'Maximum',
};

Wallet defaultLedgerWallet() => testWallet(
  accounts: [
    cashAcc(),
    acc('is', name: 'Maaş hesabı', bank: 'İş Bankası'),
  ],
  cards: [
    cardRow(
      'max',
      name: 'Maximum',
      bank: 'İş Bankası',
      cut: 25,
      due: 5,
      last4: '4821',
    ),
  ],
  settings: const {defaultPaymentKey: 'card:max'},
);

Map<String, String> _walletNames(Wallet w) => {
  for (final a in w.accounts) a.account.id: a.account.name,
  for (final c in w.cards) c.card.id: c.card.name,
};

/// In-memory movements repository for tests.
class FakeMoves implements MovesRepo {
  FakeMoves({
    List<Movement> moves = const [],
    List<InstallmentPurchase> purchases = const [],
    Map<String, String>? names,
    Map<YearMonth, MonthTotals>? totals,
  }) : _moves = [...moves],
       _purchases = [...purchases],
       _names = {...(names ?? _defaultNames)},
       _totals = totals == null ? null : {...totals};

  final calls = <String>[];
  Future<void> Function()? delay;

  List<Movement> _moves;
  List<InstallmentPurchase> _purchases;
  Map<String, String> _names;
  Map<YearMonth, MonthTotals>? _totals;
  final _changes = StreamController<void>.broadcast();

  void setMoves(List<Movement> next) {
    _moves = [...next];
    _changes.add(null);
  }

  void setPurchases(List<InstallmentPurchase> next) {
    _purchases = [...next];
    _changes.add(null);
  }

  void setNames(Map<String, String> next) {
    _names = {...next};
    _changes.add(null);
  }

  void setTotals(Map<YearMonth, MonthTotals>? next) {
    _totals = next == null ? null : {...next};
    _changes.add(null);
  }

  Stream<T> _stream<T>(T Function() read) {
    late final StreamController<T> out;
    StreamSubscription<void>? sub;
    out = StreamController<T>(
      onListen: () {
        out.add(read());
        sub = _changes.stream.listen((_) => out.add(read()));
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Future<EntryRef> add(Draft d) async {
    calls.add('add ${_draftText(d)}');
    await delay?.call();
    return _refFor(d);
  }

  @override
  Future<ReplacedEntry> replace(EntryRef old, Draft d) async {
    calls.add('replace $old ${_draftText(d)}');
    await delay?.call();
    final next = _refFor(d);
    return ReplacedEntry(
      old: old,
      current: next.runtimeType == old.runtimeType ? old : next,
    );
  }

  @override
  Future<void> remove(EntryRef r) async {
    calls.add('remove $r');
    await delay?.call();
  }

  @override
  Future<void> restore(EntryRef r) async {
    calls.add('restore $r');
    await delay?.call();
  }

  @override
  Future<void> undoReplace(ReplacedEntry edit) async {
    calls.add('undoReplace ${edit.current} ${edit.old}');
    await delay?.call();
  }

  @override
  Stream<List<Movement>> watchMonth(YearMonth m) => _stream(
    () => [
      for (final r in _moves)
        if (r.deletedAt == null && r.status == 'posted' && m.contains(r.date))
          r,
    ],
  );

  @override
  Stream<List<Movement>> watchAll() => _stream(
    () => [
      for (final r in _moves)
        if (r.deletedAt == null && r.status == 'posted') r,
    ],
  );

  @override
  Stream<Movement?> watchMove(String id) => _stream(() {
    for (final r in _moves) {
      if (r.id == id && r.deletedAt == null) return r;
    }
    return null;
  });

  @override
  Stream<List<Movement>> watchInstallments() => _stream(
    () => [
      for (final r in _moves)
        if (r.deletedAt == null && r.purchaseId != null) r,
    ],
  );

  @override
  Stream<List<InstallmentPurchase>> watchPurchases() => _stream(
    () => [
      for (final p in _purchases)
        if (p.deletedAt == null) p,
    ],
  );

  @override
  Stream<Map<String, String>> watchNames() =>
      _stream(() => Map<String, String>.unmodifiable(_names));

  @override
  Stream<Map<YearMonth, MonthTotals>> watchMonthTotals(DateTime today) =>
      _stream(() {
        if (_totals != null) {
          return Map<YearMonth, MonthTotals>.unmodifiable(_totals!);
        }
        final byMonth = <YearMonth, List<Movement>>{};
        for (final m in _moves) {
          if ((m.kind == 'income' || m.kind == 'expense') &&
              isShown(m, today)) {
            (byMonth[YearMonth.of(m.date)] ??= []).add(m);
          }
        }
        return {for (final e in byMonth.entries) e.key: totalsOf(e.value)};
      });

  EntryRef _refFor(Draft d) => d is EntryDraft && d.installments > 1
      ? const PurchaseRef('new')
      : const MoveRef('new');

  String _draftText(Draft d) => switch (d) {
    EntryDraft() =>
      '${d.kind.name} ${d.amountKurus} ${_day.toSql(d.date)} '
          '${_noteText(d.note)} ${d.categoryId} ${d.payment.encode()} '
          '${d.installments}',
    TransferDraft() =>
      'transfer ${d.fromId}→${d.toId} ${d.amountKurus} ${_day.toSql(d.date)}',
    CardPaymentDraft() =>
      'cardPayment ${d.accountId}→${d.cardId} ${d.amountKurus} '
          '${_day.toSql(d.date)}',
    DebtPaymentDraft() =>
      'debtPayment ${d.accountId}→${d.debtId} ${d.amountKurus} '
          '${_day.toSql(d.date)}',
  };

  String _noteText(String? note) {
    final trimmed = note?.trim();
    return trimmed == null || trimmed.isEmpty ? '-' : trimmed;
  }
}

/// In-memory categories repository for tests.
class FakeCategories implements CategoriesRepo {
  FakeCategories({
    List<Category>? categories,
    Set<String> duplicates = const {},
  }) : _categories = [...(categories ?? sampleCategories)],
       duplicates = {...duplicates};

  final calls = <String>[];
  Future<void> Function()? delay;
  final Set<String> duplicates;

  List<Category> _categories;
  final _changes = StreamController<void>.broadcast();

  void setCategories(List<Category> next) {
    _categories = [...next];
    _changes.add(null);
  }

  bool _isDuplicate(String name) {
    final key = trLower(name.trim());
    return duplicates.any((d) => trLower(d) == key);
  }

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Stream<List<Category>> watchAll() {
    List<Category> read() {
      final live = [
        for (final c in _categories)
          if (c.deletedAt == null) c,
      ];
      live.sort((a, b) {
        final byKind = a.kind.compareTo(b.kind);
        return byKind != 0 ? byKind : compareCategories(a, b);
      });
      return live;
    }

    late final StreamController<List<Category>> out;
    StreamSubscription<void>? sub;
    out = StreamController<List<Category>>(
      onListen: () {
        out.add(read());
        sub = _changes.stream.listen((_) => out.add(read()));
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<String> add({
    required String kind,
    required String name,
    required String icon,
    int? color,
    List<String> keywords = const [],
    int? monthlyLimitKurus,
  }) async {
    await delay?.call();
    if (_isDuplicate(name)) throw const DuplicateCategoryName();
    calls.add(
      'add $kind|$name|$icon|$color|${keywords.join(',')}'
      '${_limitSuffix(monthlyLimitKurus)}',
    );
    return 'new';
  }

  @override
  Future<void> update(
    String id, {
    required String name,
    required String icon,
    int? color,
    required List<String> keywords,
    required int? monthlyLimitKurus,
  }) async {
    await delay?.call();
    if (_isDuplicate(name)) throw const DuplicateCategoryName();
    calls.add(
      'update $id|$name|$icon|$color|${keywords.join(',')}'
      '${_limitSuffix(monthlyLimitKurus)}',
    );
  }

  /// A limit shows in the log only when there is one.
  String _limitSuffix(int? kurus) => kurus == null ? '' : '|$kurus';

  @override
  Future<void> setLimit(String id, int? kurus) async {
    calls.add('setLimit $id $kurus');
    await delay?.call();
    setCategories([
      for (final c in _categories)
        c.id == id ? c.copyWith(monthlyLimitKurus: Value(kurus)) : c,
    ]);
  }

  @override
  Future<void> restore(Category snapshot) async {
    calls.add('restore ${snapshot.id}');
    await delay?.call();
    setCategories([
      for (final c in _categories) c.id == snapshot.id ? snapshot : c,
    ]);
  }

  @override
  Future<CategoryRemoval> delete(String id) async {
    calls.add('delete $id');
    await delay?.call();
    final cat = _categories.firstWhere(
      (c) => c.id == id,
      orElse: () => catRow(id, name: id),
    );
    return CategoryRemoval(
      category: cat,
      movementIds: const [],
      purchaseIds: const [],
      ruleIds: const [],
    );
  }

  @override
  Future<void> undoDelete(CategoryRemoval r) async {
    calls.add('undoDelete ${r.category.id}');
    await delay?.call();
  }
}

/// In-memory recurring rules with a call log.
class FakeRecurring implements RecurringRepo {
  FakeRecurring({
    List<RecurringRule> rules = const [],
    List<Movement> pending = const [],
    this.written = const {},
    this.dates = const {},
  }) : _rules = [...rules],
       _pending = [...pending];

  final calls = <String>[];
  final drafts = <RuleDraft>[];
  Future<void> Function()? delay;
  final List<RecurringRule> _rules;
  final List<Movement> _pending;
  final Map<String, int> written;
  final Map<String, List<RuleDate>> dates;

  /// The passed date handed over with each of [drafts].
  final backfills = <DateTime?>[];

  Future<void> _log(String call) async {
    calls.add(call);
    await delay?.call();
  }

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Stream<List<RecurringRule>> watchRules() => Stream.value(_rules);

  @override
  Stream<Map<String, int>> watchWritten() => Stream.value(written);

  @override
  Stream<Map<String, List<RuleDate>>> watchDates() => Stream.value(dates);

  @override
  Stream<List<Movement>> watchPending() => Stream.value(_pending);

  @override
  Future<String> add(RuleDraft d, {DateTime? backfill}) async {
    drafts.add(d);
    backfills.add(backfill);
    await _log('add ${d.name}');
    return 'new';
  }

  @override
  Future<void> writeOverdue(String ruleId) => _log('writeOverdue $ruleId');

  @override
  Future<List<String>> update(
    String id,
    RuleDraft d, {
    DateTime? backfill,
  }) async {
    drafts.add(d);
    backfills.add(backfill);
    await _log('update $id');
    return const [];
  }

  @override
  Future<void> restore(
    RecurringRule snapshot, {
    List<String> remove = const [],
  }) => _log('restore ${snapshot.id}');

  @override
  Future<void> pause(String id) => _log('pause $id');

  @override
  Future<List<String>> resume(String id) async {
    await _log('resume $id');
    return const [];
  }

  @override
  Future<RuleRemoval> delete(String id) async {
    await _log('delete $id');
    return RuleRemoval(ruleId: id, pendingIds: const []);
  }

  @override
  Future<void> undoDelete(RuleRemoval r) => _log('undoDelete ${r.ruleId}');

  @override
  Future<void> undoAdd(String id) => _log('undoAdd $id');

  @override
  Future<int> generate(DateTime today) async => 0;

  @override
  Future<List<String>> generateRule(String ruleId, DateTime today) async =>
      const [];

  @override
  Future<void> approve(String movementId, int amountKurus) =>
      _log('approve $movementId $amountKurus');

  @override
  Future<void> skip(String movementId) => _log('skip $movementId');

  @override
  Future<void> reopen(String movementId, int amountKurus) =>
      _log('reopen $movementId $amountKurus');
}

/// Records the statements the screens save.
class FakeStatements implements StatementsRepo {
  FakeStatements({this.previous});

  final calls = <String>[];
  Future<void> Function()? delay;

  /// What [save] says there was before.
  final CardStatement? previous;

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Stream<List<CardStatement>> watchAll() => const Stream.empty();

  @override
  Future<CardStatement?> save(
    String cardId,
    DateTime cut,
    int amountKurus,
  ) async {
    calls.add('save $cardId ${_day.toSql(cut)} $amountKurus');
    await delay?.call();
    return previous;
  }

  @override
  Future<void> undoSave(
    String cardId,
    DateTime cut,
    CardStatement? previous,
  ) async =>
      calls.add('undoSave $cardId ${_day.toSql(cut)} ${previous?.amountKurus}');
}

/// Provider overrides for widget and provider tests that touch the ledger.
List<Override> ledgerOverrides({
  Clock? clock,
  DateTime? now,
  AppPrefs prefs = const AppPrefs(),
  Wallet? wallet,
  FakeMoves? moves,
  FakeCategories? categories,
  FakeRecurring? recurring,
  FakeStatements? statements,
  DebtsView debts = const DebtsView(loans: [], debts: []),
  FakeNotices? notices,
  SavingsData? savings,
  Override? savingsOverride,
}) {
  final w = wallet ?? defaultLedgerWallet();
  final m = moves ?? FakeMoves(names: _walletNames(w));
  final c = categories ?? FakeCategories();
  return [
    clockProvider.overrideWithValue(
      clock ?? () => now ?? DateTime(2026, 11, 30, 10),
    ),
    initialPrefsProvider.overrideWithValue(prefs),
    walletProvider.overrideWithValue(AsyncData(w)),
    reservedProvider.overrideWithValue(const {}),
    savingsOverride ??
        savingsProvider.overrideWithValue(AsyncData(savings ?? emptySavings)),
    userEditsProvider.overrideWithValue(PlainEdits()),
    movesRepoProvider.overrideWithValue(m),
    categoriesRepoProvider.overrideWithValue(c),
    recurringRepoProvider.overrideWithValue(recurring ?? FakeRecurring()),
    statementsRepoProvider.overrideWithValue(statements ?? FakeStatements()),
    debtsProvider.overrideWithValue(AsyncData(debts)),
    notificationGatewayProvider.overrideWithValue(notices ?? FakeNotices()),
  ];
}
