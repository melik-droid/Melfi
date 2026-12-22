import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/savings.dart';

var _n = 0;

SetAside _row({
  String? goal,
  String? item,
  required String account,
  required int amount,
}) {
  final at = DateTime(2026, 11, 1).add(Duration(minutes: _n++));
  return SetAside(
    id: 's$_n',
    createdAt: at,
    updatedAt: at,
    goalId: goal,
    wishItemId: item,
    accountId: account,
    amountKurus: amount,
    date: DateTime(2026, 11, 1),
  );
}

void main() {
  test('savedFor counts takebacks', () {
    final rows = [
      _row(item: 'w', account: 'g', amount: 2000),
      _row(item: 'w', account: 'g', amount: 2500),
      _row(item: 'w', account: 'g', amount: -1500),
      _row(goal: 'w', account: 'g', amount: 9999),
    ];
    expect(savedFor(const ItemRef('w'), rows), 3000);
    expect(savedFor(const GoalRef('w'), rows), 9999);
  });

  test('heldIn sums one account', () {
    final rows = [
      _row(item: 'w', account: 'g', amount: 4500),
      _row(item: 'w', account: 'e', amount: 1500),
    ];
    expect(heldIn(const ItemRef('w'), 'e', rows), 1500);
  });

  test('reservedByAccount skips inactive targets', () {
    final rows = [
      _row(goal: 'tatil', account: 'e', amount: 12000),
      _row(item: 'saat', account: 'e', amount: 7500),
      _row(item: 'mont', account: 'g', amount: 3400),
    ];
    expect(reservedByAccount(rows, {'tatil', 'mont'}), {'e': 12000, 'g': 3400});
  });

  test('money taken back twice shows as zero', () {
    final rows = [
      _row(item: 'w', account: 'g', amount: 500),
      _row(item: 'w', account: 'g', amount: -500),
      _row(item: 'w', account: 'g', amount: -500),
    ];
    expect(heldIn(const ItemRef('w'), 'g', rows), 0);
    expect(savedFor(const ItemRef('w'), rows), 0);
    // Nor does it eat what the same item holds in another account.
    expect(
      savedFor(const ItemRef('w'), [
        ...rows,
        _row(item: 'w', account: 'e', amount: 300),
      ]),
      300,
    );
    expect(reservedByAccount(rows, {'w'})['g'] ?? 0, 0);
    // The shortfall of one goal does not eat what another holds there.
    rows.add(_row(goal: 'tatil', account: 'g', amount: 300));
    expect(reservedByAccount(rows, {'w', 'tatil'}), containsPair('g', 300));
  });

  test('mostHeldAccount picks the larger holding', () {
    final rows = [
      _row(item: 'w', account: 'garanti', amount: 2000),
      _row(item: 'w', account: 'enpara', amount: 1500),
      _row(item: 'w', account: 'garanti', amount: 2500),
    ];
    expect(mostHeldAccount(const ItemRef('w'), rows), 'garanti');
  });

  test('mostHeldAccount breaks ties by the first row', () {
    final rows = [
      _row(item: 'w', account: 'b', amount: 1000),
      _row(item: 'w', account: 'a', amount: 1000),
    ];
    expect(mostHeldAccount(const ItemRef('w'), rows), 'b');
  });

  test('mostHeldAccount is null when nothing is held', () {
    final rows = [
      _row(item: 'w', account: 'g', amount: 1000),
      _row(item: 'w', account: 'g', amount: -1000),
    ];
    expect(mostHeldAccount(const ItemRef('w'), rows), isNull);
    expect(mostHeldAccount(const ItemRef('x'), rows), isNull);
  });
}
