import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/domain/savings.dart';
import 'package:melfi/features/savings/savings_model.dart';

final _at = DateTime(2026, 11, 1);
var _n = 0;

SavingsGoal testGoal(String id, String name, int target) => SavingsGoal(
  id: id,
  name: name,
  targetKurus: target,
  status: 'active',
  createdAt: _at,
  updatedAt: _at,
);

WishItem testItem(
  String id,
  String name,
  int price, {
  bool need = true,
  bool isGoal = false,
  String status = 'active',
  String? link,
  String? note,
}) => WishItem(
  id: id,
  name: name,
  priceKurus: price,
  need: need,
  isGoal: isGoal,
  status: status,
  link: link,
  note: note,
  closedAt: status == 'active' ? null : DateTime(2026, 11, 12),
  boughtKurus: status == 'bought' ? price : null,
  createdAt: _at,
  updatedAt: _at,
);

SetAside testRow(
  String account,
  int amount, {
  String? goal,
  String? item,
  DateTime? date,
  String? transferId,
}) {
  _n++;
  return SetAside(
    id: 'row$_n',
    goalId: goal,
    wishItemId: item,
    accountId: account,
    amountKurus: amount,
    date: date ?? _at,
    transferId: transferId,
    createdAt: _at.add(Duration(minutes: _n)),
    updatedAt: _at,
  );
}

/// The prototype's data: three goals, four wishes, two bought, one dropped.
/// Accounts are `a` and `b` (see testWallet) and cash.
SavingsData sampleSavings({Set<String>? live}) => buildSavings(
  goals: [
    testGoal('tatil', 'Tatil', 3000000),
    testGoal('acil', 'Acil durum', 5000000),
    testGoal('bisiklet', 'Yeni bisiklet', 1800000),
  ],
  items: [
    testItem(
      'camasir',
      'Çamaşır makinesi',
      1899900,
      isGoal: true,
      link: 'ornek-magaza.com/camasir',
      note: 'Sessiz model, 9 kg.',
    ),
    testItem('kulaklik', 'Kulaklık', 425000, need: false),
    testItem('mont', 'Kış montu', 340000, isGoal: true),
    testItem('kitaplik', 'Kitaplık', 210000, need: false),
    testItem('kahve', 'Kahve makinesi', 320000, status: 'bought'),
    testItem('ayakkabi', 'Koşu ayakkabısı', 275000, status: 'bought'),
    testItem('saat', 'Akıllı saat', 750000, need: false, status: 'dropped'),
  ],
  setAsides: [
    testRow('b', 1200000, goal: 'tatil'),
    testRow('b', 800000, goal: 'acil'),
    testRow('a', 450000, goal: 'bisiklet'),
    testRow('a', 200000, item: 'camasir'),
    testRow('b', 150000, item: 'camasir', transferId: 'm-transfer'),
    testRow('a', 250000, item: 'camasir'),
    testRow('a', 340000, item: 'mont'),
  ],
  liveAccountIds: live ?? {'a', 'b', cashAccountId},
);

final emptySavings = buildSavings(
  goals: const [],
  items: const [],
  setAsides: const [],
  liveAccountIds: const {},
);

/// Records what the sheets ask of the repository.
class FakeSavings implements SavingsRepo {
  final calls = <String>[];

  /// Thrown by the next removeRecord, when set.
  Object? removeError;
  var _n = 0;

  String _id(String prefix) => '$prefix${++_n}';

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Stream<List<SavingsGoal>> watchGoals() => const Stream.empty();
  @override
  Stream<List<WishItem>> watchItems() => const Stream.empty();
  @override
  Stream<List<SetAside>> watchSetAsides() => const Stream.empty();

  @override
  Future<String> addGoal({
    required String name,
    required int targetKurus,
  }) async {
    calls.add('addGoal $name|$targetKurus');
    return _id('g');
  }

  @override
  Future<void> updateGoal(
    String id, {
    required String name,
    required int targetKurus,
  }) async => calls.add('updateGoal $id|$name|$targetKurus');

  @override
  Future<void> deleteGoal(String id) async => calls.add('deleteGoal $id');
  @override
  Future<void> restoreGoal(String id) async => calls.add('restoreGoal $id');

  @override
  Future<String> addItem(WishDraft d) async {
    calls.add(
      'addItem ${d.name}|${d.priceKurus}|${d.need}|${d.link}|${d.note}|${d.isGoal}',
    );
    return _id('w');
  }

  @override
  Future<void> updateItem(String id, WishDraft d) async => calls.add(
    'updateItem $id|${d.name}|${d.priceKurus}|${d.need}|${d.isGoal}',
  );

  @override
  Future<void> deleteItem(String id) async => calls.add('deleteItem $id');
  @override
  Future<void> restoreItem(String id) async => calls.add('restoreItem $id');

  String _target(TargetRef t) => '${t is GoalRef ? 'goal' : 'item'}:${t.id}';

  @override
  Future<String> setAside(
    TargetRef t, {
    required String accountId,
    required int amountKurus,
    required DateTime date,
    String? moveToAccountId,
  }) async {
    calls.add(
      'setAside ${_target(t)}|$accountId|$amountKurus|$moveToAccountId',
    );
    return _id('s');
  }

  @override
  Future<String> takeBack(
    TargetRef t, {
    required String accountId,
    required int amountKurus,
    required DateTime date,
  }) async {
    calls.add('takeBack ${_target(t)}|$accountId|$amountKurus');
    return _id('s');
  }

  @override
  Future<void> removeRecord(String id) async {
    calls.add('removeRecord $id');
    final e = removeError;
    if (e != null) throw e;
  }

  @override
  Future<void> undoSetAside(String id) async => calls.add('undoSetAside $id');

  @override
  Future<void> restoreRecord(String id) async => calls.add('restoreRecord $id');

  @override
  Future<EntryRef> buy(String itemId, EntryDraft draft) async {
    calls.add(
      'buy $itemId|${draft.amountKurus}|${draft.note}|${draft.categoryId}|'
      '${draft.payment.kind.name}:${draft.payment.id}|${draft.installments}',
    );
    return const MoveRef('bought');
  }

  @override
  Future<void> undoBuy(String itemId, EntryRef added) async =>
      calls.add('undoBuy $itemId');

  @override
  Future<void> drop(String itemId) async => calls.add('drop $itemId');
  @override
  Future<void> undoDrop(String itemId) async => calls.add('undoDrop $itemId');
  @override
  Future<void> useGoal(String goalId) async => calls.add('useGoal $goalId');
  @override
  Future<void> undoUse(String goalId) async => calls.add('undoUse $goalId');
}
