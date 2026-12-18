import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/features/savings/savings_model.dart';

import '../../support/l10n.dart';

final _at = DateTime(2026, 11, 1);
var _n = 0;

SavingsGoal goal(String id, int target, {String status = 'active'}) =>
    SavingsGoal(
      id: id,
      name: id,
      targetKurus: target,
      status: status,
      createdAt: _at,
      updatedAt: _at,
    );

WishItem item(
  String id,
  int price, {
  bool isGoal = true,
  String status = 'active',
  bool need = true,
}) => WishItem(
  id: id,
  name: id,
  priceKurus: price,
  need: need,
  isGoal: isGoal,
  status: status,
  createdAt: _at,
  updatedAt: _at,
);

SetAside row(String account, int amount, {String? goal, String? item}) {
  _n++;
  return SetAside(
    id: 'r$_n',
    goalId: goal,
    wishItemId: item,
    accountId: account,
    amountKurus: amount,
    date: _at,
    createdAt: _at.add(Duration(minutes: _n)),
    updatedAt: _at,
  );
}

void main() {
  final goals = [
    goal('tatil', 3000000),
    goal('acil', 5000000),
    goal('bisiklet', 1800000),
    goal('eski', 100000, status: 'used'),
  ];
  final items = [
    item('camasir', 1899900),
    item('kulaklik', 425000, isGoal: false, need: false),
    item('mont', 340000),
    item('saat', 750000, status: 'dropped', isGoal: false),
    item('kahve', 320000, status: 'bought', isGoal: false),
  ];
  final rows = [
    row('enpara', 1200000, goal: 'tatil'),
    row('enpara', 800000, goal: 'acil'),
    row('garanti', 450000, goal: 'bisiklet'),
    row('garanti', 200000, item: 'camasir'),
    row('enpara', 150000, item: 'camasir'),
    row('garanti', 250000, item: 'camasir'),
    row('garanti', 340000, item: 'mont'),
    row('garanti', 50000, goal: 'eski'),
  ];

  SavingsData build({Set<String> live = const {'garanti', 'enpara'}}) =>
      buildSavings(
        goals: goals,
        items: items,
        setAsides: rows,
        liveAccountIds: live,
      );

  test('buildSavings totals goals and items', () {
    final s = build();
    expect(s.totalKurus, 3390000);
    expect(s.goals.map((g) => g.goal.id), ['tatil', 'acil', 'bisiklet']);
    expect(s.items.map((i) => i.item.id), ['camasir', 'kulaklik', 'mont']);
    expect(s.reservedByAccount, {'enpara': 2150000, 'garanti': 1240000});
    final mont = s.items.singleWhere((i) => i.item.id == 'mont');
    expect(mont.done, isTrue);
    final washer = s.items.first;
    expect(washer.savedKurus, 600000);
    expect(washer.done, isFalse);
    expect(s.goals.first.leftKurus, 1800000);
    expect(s.goals.first.share, closeTo(0.4, 1e-9));
  });

  test('dropped total sums dropped prices', () {
    final s = build();
    expect(s.dropped.map((i) => i.id), ['saat']);
    expect(s.bought.map((i) => i.id), ['kahve']);
    expect(s.droppedKurus, 750000);
  });

  test('rows of archived or deleted accounts are left out', () {
    final s = build(live: {'garanti'});
    expect(s.reservedByAccount, {'garanti': 1240000});
    expect(s.totalKurus, 1240000);
    expect(s.setAsides.every((r) => r.accountId == 'garanti'), isTrue);
  });

  group('reserveLine', () {
    const prefs = AppPrefs();
    test('shows free', () {
      expect(
        reserveLine(
          l10nTr,
          prefs,
          balanceKurus: 4230000,
          reservedKurus: 1240000,
        ),
        '₺12.400 ayrıldı · ₺29.900 serbest',
      );
    });
    test('shows short', () {
      expect(
        reserveLine(
          l10nTr,
          prefs,
          balanceKurus: 2000000,
          reservedKurus: 2150000,
        ),
        '₺21.500 ayrıldı · ₺1.500 eksik',
      );
    });
    test('is null at 0', () {
      expect(
        reserveLine(l10nTr, prefs, balanceKurus: 100, reservedKurus: 0),
        isNull,
      );
    });
  });

  test('English counts use singular for one', () {
    expect(l10nEn.savingsCounts(1, 1), '1 goal · 1 wish');
    expect(l10nEn.savingsCounts(3, 4), '3 goals · 4 wishes');
    expect(
      l10nEn.savingsWishSummary(1, 0, '₺0'),
      '1 need · 0 wants · Dropped ₺0',
    );
    expect(l10nTr.savingsCounts(3, 4), '3 hedef · 4 istek');
  });
}
