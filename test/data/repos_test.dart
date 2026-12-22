import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/wallet_math.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late AccountsRepo accounts;
  late CardsRepo cards;
  var t = DateTime(2026, 11, 30, 10);

  setUp(() {
    t = DateTime(2026, 11, 30, 10);
    db = testDb(clock: () => t);
    accounts = AccountsRepo(db);
    cards = CardsRepo(db);
  });
  tearDown(() => db.close());

  void tick() => t = t.add(const Duration(seconds: 5));
  Future<Account> account(String id) =>
      (db.select(db.accounts)..where((a) => a.id.equals(id))).getSingle();
  Future<CardRow> card(String id) =>
      (db.select(db.cards)..where((c) => c.id.equals(id))).getSingle();

  Future<String> addCard(String name, {int debt = 0}) => cards.add(
    name: name,
    bankName: 'Banka',
    theme: 0,
    limitKurus: 1000000,
    debtKurus: debt,
    statementDay: 25,
    dueDay: 5,
  );

  test('add sets opening to now and createdAt equals updatedAt', () async {
    final id = await accounts.add(
      name: 'Maaş hesabı',
      bankName: 'İş Bankası',
      balanceKurus: 500000,
      overdraftLimitKurus: 1000000,
    );
    final a = await account(id);
    expect(a.kind, 'bank');
    expect(a.openingBalanceKurus, 500000);
    expect(a.overdraftLimitKurus, 1000000);
    expect(a.openingAt, t);
    expect(a.createdAt, t);
    expect(a.updatedAt, t);

    final c = await card(await addCard('Maximum', debt: 1230000));
    expect(c.openingDebtKurus, 1230000);
    expect(c.openingAt, t);
    expect(c.createdAt, c.updatedAt);
  });

  test('every update bumps updatedAt', () async {
    final a = await accounts.add(name: 'A', balanceKurus: 0);
    final c = await addCard('C');
    final actions = <String, Future<void> Function()>{
      'update': () => accounts.update(a, name: 'B'),
      'correctBalance': () => accounts.correctBalance(a, 100),
      'archive': () => accounts.archive(a),
      'restore': () async => accounts.restore(await account(a)),
      'remove': () => accounts.remove(a),
    };
    for (final MapEntry(:key, :value) in actions.entries) {
      tick();
      await value();
      expect((await account(a)).updatedAt, t, reason: key);
    }
    final cardActions = <String, Future<void> Function()>{
      'update': () => cards.update(
        c,
        name: 'D',
        bankName: 'Banka',
        theme: 1,
        limitKurus: 5,
        statementDay: 1,
        dueDay: 2,
      ),
      'correctDebt': () => cards.correctDebt(c, 100),
      'archive': () => cards.archive(c),
      'restore': () async => cards.restore(await card(c)),
      'remove': () => cards.remove(c),
    };
    for (final MapEntry(:key, :value) in cardActions.entries) {
      tick();
      await value();
      expect((await card(c)).updatedAt, t, reason: key);
    }
  });

  test('correctBalance resets the opening', () async {
    final id = await accounts.add(name: 'A', balanceKurus: 0);
    tick();
    await db
        .into(db.movements)
        .insert(
          MovementsCompanion.insert(
            kind: 'expense',
            amountKurus: 1000,
            date: DateTime(2026, 11, 30),
            accountId: Value(id),
            createdAt: db.now(),
            updatedAt: db.now(),
          ),
        );
    tick();
    await accounts.correctBalance(id, 50000);
    tick();
    await db
        .into(db.movements)
        .insert(
          MovementsCompanion.insert(
            kind: 'income',
            amountKurus: 300,
            date: DateTime(2026, 11, 30),
            accountId: Value(id),
            createdAt: db.now(),
            updatedAt: db.now(),
          ),
        );
    final moves = await db.select(db.movements).get();
    expect(accountBalance(await account(id), moves, today: t), 50300);
  });

  test('cash cannot be archived', () async {
    expect(() => accounts.archive(cashAccountId), throwsStateError);
  });

  test(
    'archiving the default falls back to cash and restore brings both back',
    () async {
      final c = await addCard('C');
      await setDefaultPayment(db, PaymentRef(PaymentKind.card, c));
      final snapshot = await card(c);
      final previous = await cards.archive(c);
      expect((await card(c)).archivedAt, isNotNull);
      expect(
        (await db.readSettings())[defaultPaymentKey],
        PaymentRef(PaymentKind.account, cashAccountId).encode(),
      );
      await cards.restore(snapshot, defaultPayment: previous);
      expect((await card(c)).archivedAt, isNull);
      expect((await db.readSettings())[defaultPaymentKey], 'card:$c');

      final a = await accounts.add(name: 'A', balanceKurus: 0);
      await setDefaultPayment(db, PaymentRef(PaymentKind.account, a));
      final aSnap = await account(a);
      final aPrev = await accounts.archive(a);
      expect(
        (await db.readSettings())[defaultPaymentKey],
        'account:$cashAccountId',
      );
      await accounts.restore(aSnap, defaultPayment: aPrev);
      expect((await db.readSettings())[defaultPaymentKey], 'account:$a');
    },
  );

  test('archiving something else keeps the default', () async {
    final c = await addCard('C');
    final d = await addCard('D');
    await setDefaultPayment(db, PaymentRef(PaymentKind.card, c));
    expect(await cards.archive(d), isNull);
    expect((await db.readSettings())[defaultPaymentKey], 'card:$c');
  });

  test('new cards go last', () async {
    final a = await addCard('A');
    final b = await addCard('B');
    expect((await card(b)).sortOrder, greaterThan((await card(a)).sortOrder));
  });

  test('reordering leaves the cards alone', () async {
    final a = await addCard('A');
    final b = await addCard('B');
    final before = [await card(a), await card(b)];
    await setCardSort(db, CardSort.debt);
    tick();
    await cards.reorder([b, a]);
    expect([await card(a), await card(b)], before);
    final settings = await db.readSettings();
    expect(settings[cardOrderKey], '$b,$a');
    expect(settings[cardSortKey], 'manual');
  });

  test('restoreOrder puts back the order and the sort kind', () async {
    final a = await addCard('A');
    final b = await addCard('B');

    // Nothing was stored before: the key goes again.
    await cards.reorder([b, a]);
    await cards.restoreOrder(null, CardSort.debt);
    var settings = await db.readSettings();
    expect(settings.containsKey(cardOrderKey), isFalse);
    expect(settings[cardSortKey], 'debt');

    // An order was stored before: it comes back.
    await cards.reorder([b, a]);
    await cards.reorder([a, b]);
    await cards.restoreOrder('$b,$a', CardSort.left);
    settings = await db.readSettings();
    expect(settings[cardOrderKey], '$b,$a');
    expect(settings[cardSortKey], 'left');
  });

  test('resetOrder follows creation order', () async {
    final a = await addCard('A');
    tick();
    final b = await addCard('B');
    await cards.reorder([b, a]);
    await setCardSort(db, CardSort.left);
    await cards.resetOrder();
    final settings = await db.readSettings();
    expect(settings[cardOrderKey], '$a,$b');
    expect(settings[cardSortKey], 'manual');
  });

  test('a wipe takes the card order with the records', () async {
    final a = await addCard('A');
    await cards.reorder([a]);
    await BackupRepo(db).wipe(language: 'tr');
    expect((await db.readSettings()).containsKey(cardOrderKey), isFalse);
  });

  test('watchActive hides archived and deleted rows', () async {
    final a = await accounts.add(name: 'A', balanceKurus: 0);
    final b = await accounts.add(name: 'B', balanceKurus: 0);
    await accounts.archive(a);
    await accounts.remove(b);
    final live = await accounts.watchActive().first;
    expect(live.map((x) => x.id), [cashAccountId]);
  });

  test('payment refs round-trip and reject junk', () {
    const ref = PaymentRef(PaymentKind.card, 'x-1');
    expect(PaymentRef.parse(ref.encode()), ref);
    for (final bad in [null, '', 'card', 'bank:x', 'card:']) {
      expect(PaymentRef.parse(bad), isNull, reason: '$bad');
    }
  });
}
