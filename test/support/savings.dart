import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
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
