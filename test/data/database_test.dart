import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/format/text.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';

import '../support/db.dart';

Matcher fails(String constraint) =>
    throwsA(predicate((e) => '$e'.contains('$constraint constraint failed')));

/// The real first-launch setup, with the app dying right after it and before
/// Drift saves the schema version.
class _DiesBeforeVersionIsSaved extends AppDatabase {
  _DiesBeforeVersionIsSaved(super.executor);

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: super.migration.onCreate,
    beforeOpen: (_) async => throw StateError('killed'),
  );
}

void main() {
  late AppDatabase db;
  final day = DateTime(2026, 3, 29);

  setUp(() => db = testDb());
  tearDown(() => db.close());

  /// A second account, a card, a personal debt, a purchase and a rule.
  Future<void> fixtures() async {
    await db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: const Value('bank'),
            name: 'İş Bankası',
            kind: 'bank',
            openingBalanceKurus: 0,
            openingAt: day,
          ),
        );
    await db
        .into(db.cards)
        .insert(
          CardsCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: const Value('card'),
            name: 'Maximum',
            bankName: 'İş Bankası',
            theme: 0,
            limitKurus: 100000,
            openingDebtKurus: 0,
            openingAt: day,
            statementDay: 25,
            dueDay: 5,
          ),
        );
    await db
        .into(db.personalDebts)
        .insert(
          PersonalDebtsCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: const Value('debt'),
            personName: 'Kardeşim',
            totalKurus: 300000,
          ),
        );
    await db
        .into(db.installmentPurchases)
        .insert(
          InstallmentPurchasesCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: const Value('purchase'),
            cardId: 'card',
            categoryId: seedId('cat-exp-0'),
            totalKurus: 60000,
            installmentCount: 6,
            purchaseDate: day,
          ),
        );
    await db
        .into(db.recurringRules)
        .insert(
          RecurringRulesCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: const Value('rule'),
            kind: 'expense',
            name: 'Kira',
            amountKurus: 900000,
            isVariable: false,
            frequency: 'monthly',
            startDate: day,
            endKind: 'never',
            autoPost: true,
            remind: false,
            accountId: const Value('bank'),
            categoryId: seedId('cat-exp-9'),
          ),
        );
  }

  Future<void> move(
    String kind, {
    int amount = 100,
    String? account,
    String? card,
    String? to,
    String? debt,
    String? purchase,
    int? installment,
    String? rule,
    DateTime? ruleDate,
    String? id,
  }) => db
      .into(db.movements)
      .insert(
        MovementsCompanion.insert(
          createdAt: db.now(),
          updatedAt: db.now(),
          id: Value.absentIfNull(id),
          kind: kind,
          amountKurus: amount,
          date: day,
          accountId: Value(account),
          cardId: Value(card),
          toAccountId: Value(to),
          personalDebtId: Value(debt),
          purchaseId: Value(purchase),
          installmentNo: Value(installment),
          ruleId: Value(rule),
          ruleDate: Value(ruleDate),
        ),
      );

  test('opens its own database file', () {
    expect(AppDatabase.dbName, 'melfi2');
    expect(db.schemaVersion, 2);
  });

  test('seeds cash and categories', () async {
    final account = await db.select(db.accounts).getSingle();
    expect(account.id, cashAccountId);
    expect(account.name, 'Nakit');
    expect(account.kind, 'cash');
    expect(account.openingBalanceKurus, 0);

    final categories = await (db.select(
      db.categories,
    )..orderBy([(c) => OrderingTerm(expression: c.sortOrder)])).get();
    final expense = categories.where((c) => c.kind == 'expense').toList();
    final income = categories.where((c) => c.kind == 'income').toList();
    expect(expense.map((c) => c.name), [
      'Market',
      'Yemek',
      'Ulaşım',
      'Fatura',
      'Giyim',
      'Sağlık',
      'Elektronik',
      'Eğlence',
      'Abonelik',
      'Kira',
      'Diğer',
    ]);
    expect(income.map((c) => c.name), ['Maaş', 'Ek iş', 'Hediye', 'Diğer']);
    expect(expense.where((c) => c.isFallback).single.name, 'Diğer');
    expect(income.where((c) => c.isFallback).single.name, 'Diğer');
    expect(expense.first.id, seedId('cat-exp-0'));
    expect(expense.first.icon, 'shopping-cart');
    expect(expense.first.keywords, ['migros', 'bim', 'a101', 'şok', 'market']);
    expect(expense.first.nameKey, 'market');
    expect(income.first.keywords, isEmpty);
  });

  test('seeds English names for an English device', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final en = AppDatabase(NativeDatabase.memory(), DateTime.now, 'en');
    addTearDown(en.close);
    expect((await en.select(en.accounts).getSingle()).name, 'Cash');
    final categories = await en.select(en.categories).get();
    final expense = categories.where((c) => c.kind == 'expense').toList();
    expect(expense.first.name, 'Groceries');
    expect(expense.first.id, seedId('cat-exp-0'));
    expect(expense.first.nameKey, 'groceries');
    expect(expense.where((c) => c.isFallback).single.name, 'Other');
    expect(categories.where((c) => c.kind == 'income').map((c) => c.name), [
      'Salary',
      'Side income',
      'Gift',
      'Other',
    ]);
    expect(categories.where((c) => c.isFallback), hasLength(2));
  });

  group('localizeSeed', () {
    Future<Map<String, String>> names() async => {
      for (final c in await db.select(db.categories).get()) c.id: c.name,
    };

    test('turns untouched starter rows English and back', () async {
      await localizeSeed(db, 'en');
      expect((await db.select(db.accounts).getSingle()).name, 'Cash');
      var all = await db.select(db.categories).get();
      final groceries = all.firstWhere((c) => c.id == seedId('cat-exp-0'));
      expect(groceries.name, 'Groceries');
      expect(groceries.nameKey, 'groceries');
      expect(groceries.keywords, contains('walmart'));
      expect(all.where((c) => c.name == 'Other'), hasLength(2));

      await localizeSeed(db, 'tr');
      expect((await db.select(db.accounts).getSingle()).name, 'Nakit');
      all = await db.select(db.categories).get();
      final market = all.firstWhere((c) => c.id == seedId('cat-exp-0'));
      expect(market.name, 'Market');
      expect(market.keywords, contains('migros'));
    });

    test('leaves what the user renamed or edited', () async {
      await (db.update(db.categories)
            ..where((c) => c.id.equals(seedId('cat-exp-1'))))
          .write(const CategoriesCompanion(name: Value('Lokanta')));
      await (db.update(db.categories)
            ..where((c) => c.id.equals(seedId('cat-exp-0'))))
          .write(const CategoriesCompanion(keywords: Value(['carrefour'])));
      await (db.update(db.accounts)..where((a) => a.id.equals(cashAccountId)))
          .write(const AccountsCompanion(name: Value('Cüzdanım')));
      await localizeSeed(db, 'en');
      final byId = await names();
      expect(byId[seedId('cat-exp-1')], 'Lokanta');
      expect(byId[seedId('cat-exp-0')], 'Groceries');
      expect(
        (await db.select(db.categories).get())
            .firstWhere((c) => c.id == seedId('cat-exp-0'))
            .keywords,
        ['carrefour'],
      );
      expect((await db.select(db.accounts).getSingle()).name, 'Cüzdanım');
    });

    test('skips a name another category already has', () async {
      final now = db.now();
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              name: 'Dining',
              nameKey: 'dining',
              kind: 'expense',
              icon: 'utensils',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await localizeSeed(db, 'en');
      expect((await names())[seedId('cat-exp-1')], 'Yemek');
    });

    test('does nothing for a language it has no rows for, or twice', () async {
      await localizeSeed(db, 'de');
      expect((await names())[seedId('cat-exp-0')], 'Market');
      await localizeSeed(db, 'en');
      await localizeSeed(db, 'en');
      expect((await names())[seedId('cat-exp-0')], 'Groceries');
    });
  });

  test('every seeded icon is in the icon list', () async {
    final listed = File('tool/lucide/icons.txt').readAsLinesSync().toSet();
    for (final c in await db.select(db.categories).get()) {
      expect(listed, contains(c.icon), reason: c.name);
    }
  });

  test('does not seed twice', () async {
    final dir = Directory.systemTemp.createTempSync('melfi');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    for (var run = 0; run < 2; run++) {
      final onDisk = AppDatabase(NativeDatabase(file));
      expect(await onDisk.select(onDisk.accounts).get(), hasLength(1));
      expect(await onDisk.select(onDisk.categories).get(), hasLength(15));
      await onDisk.close();
    }
  });

  test('a first launch killed before the version is saved recovers', () async {
    final dir = Directory.systemTemp.createTempSync('melfi');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    final dying = _DiesBeforeVersionIsSaved(NativeDatabase(file));
    await expectLater(dying.readSettings(), throwsA(isA<StateError>()));
    await dying.close();

    final next = AppDatabase(NativeDatabase(file));
    addTearDown(next.close);
    expect(await next.select(next.accounts).get(), hasLength(1));
    expect(await next.select(next.categories).get(), hasLength(15));
  });

  test('a first launch that fails halfway leaves nothing behind', () async {
    final dir = Directory.systemTemp.createTempSync('melfi');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    // A planted table that refuses the fourth category stops the seeding.
    final failing = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) => raw.execute(
          'CREATE TABLE categories (id TEXT PRIMARY KEY, name TEXT, '
          'name_key TEXT, kind TEXT, icon TEXT, color INTEGER, '
          "keywords TEXT DEFAULT '[]', monthly_limit_kurus INTEGER, "
          'is_fallback INTEGER, sort_order INTEGER CHECK (sort_order < 3), '
          'created_at INTEGER, updated_at INTEGER, deleted_at INTEGER)',
        ),
      ),
    );
    await expectLater(failing.readSettings(), fails('CHECK'));
    await failing.close();

    final leftovers = <Object?>[];
    final next = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          leftovers.addAll(
            raw
                .select(
                  "SELECT name FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'",
                )
                .map((row) => row['name']),
          );
          raw.execute('DROP TABLE categories');
        },
      ),
    );
    addTearDown(next.close);
    expect(await next.select(next.categories).get(), hasLength(15));
    expect(leftovers, ['categories'], reason: 'only the planted table');
  });

  test('rejects wrong movement shapes', () async {
    await fixtures();
    await expectLater(
      move('expense', amount: 0, account: 'bank'),
      fails('CHECK'),
    );
    await expectLater(
      move('expense', account: 'bank', card: 'card'),
      fails('CHECK'),
    );
    await expectLater(move('expense'), fails('CHECK'));
    await expectLater(move('income', card: 'card'), fails('CHECK'));
    await expectLater(
      move('transfer', account: 'bank', to: 'bank'),
      fails('CHECK'),
    );
    await expectLater(move('card_payment', card: 'card'), fails('CHECK'));
    await expectLater(move('debt_payment', account: 'bank'), fails('CHECK'));
    await expectLater(
      move('expense', card: 'card', installment: 1),
      fails('CHECK'),
    );
    await expectLater(move('refund', account: 'bank'), fails('CHECK'));
    await expectLater(move('expense', account: 'nope'), fails('FOREIGN KEY'));
  });

  test('accepts each valid movement shape', () async {
    await fixtures();
    await move('expense', account: 'bank');
    await move('expense', card: 'card');
    await move('expense', card: 'card', purchase: 'purchase', installment: 1);
    await move('income', account: 'bank');
    await move('transfer', account: 'bank', to: cashAccountId);
    await move('card_payment', account: 'bank', card: 'card');
    await move('debt_payment', account: 'bank', debt: 'debt');
    expect(await db.select(db.movements).get(), hasLength(7));
  });

  test('category names are unique per kind in Turkish case', () async {
    Future<void> category(String id, String kind, String name) => db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: Value(id),
            name: name,
            nameKey: trLower(name),
            kind: kind,
            icon: 'ellipsis',
            sortOrder: const Value(99),
          ),
        );
    await category('a', 'expense', 'Işık');
    await expectLater(category('b', 'expense', 'IŞIK'), fails('UNIQUE'));
    await category('c', 'income', 'Işık');
    await (db.update(db.categories)..where((c) => c.id.equals('a'))).write(
      CategoriesCompanion(deletedAt: Value(DateTime.now())),
    );
    await category('d', 'expense', 'ışık');
  });

  test('a rule date is generated once, even after deletion', () async {
    await fixtures();
    await move(
      'expense',
      id: 'm1',
      account: 'bank',
      rule: 'rule',
      ruleDate: day,
    );
    await expectLater(
      move('expense', account: 'bank', rule: 'rule', ruleDate: day),
      fails('UNIQUE'),
    );
    await (db.update(db.movements)..where((m) => m.id.equals('m1'))).write(
      MovementsCompanion(deletedAt: Value(DateTime.now())),
    );
    await expectLater(
      move('expense', account: 'bank', rule: 'rule', ruleDate: day),
      fails('UNIQUE'),
    );
    await expectLater(
      move('expense', account: 'bank', rule: 'rule'),
      fails('CHECK'),
    );
  });

  test('one statement per card and cut date', () async {
    await fixtures();
    Future<void> statement(int amount) => db
        .into(db.cardStatements)
        .insert(
          CardStatementsCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            cardId: 'card',
            cutDate: day,
            amountKurus: amount,
          ),
        );
    await statement(100);
    await expectLater(statement(200), fails('UNIQUE'));
  });

  test('card days and installment counts are bounded', () async {
    await fixtures();
    await expectLater(
      db.customStatement("UPDATE cards SET statement_day = 32"),
      fails('CHECK'),
    );
    await expectLater(
      db.customStatement("UPDATE cards SET due_day = 0"),
      fails('CHECK'),
    );
    await expectLater(
      db.customStatement('UPDATE installment_purchases SET count = 37'),
      fails('CHECK'),
    );
  });

  test('dates round-trip as text', () async {
    await fixtures();
    await move('expense', account: 'bank');
    expect((await db.select(db.movements).getSingle()).date, day);
    final raw = await db.customSelect('SELECT date FROM movements').getSingle();
    expect(raw.read<String>('date'), '2026-03-29');
  });

  test('new rows get an id and timestamps', () async {
    await fixtures();
    await move('expense', account: 'bank');
    final row = await db.select(db.movements).getSingle();
    expect(row.id, hasLength(36));
    expect(row.status, 'posted');
    expect(row.deletedAt, isNull);
    expect(
      row.createdAt.difference(DateTime.now()).inMinutes.abs(),
      lessThan(2),
    );
  });

  test('settings write and overwrite', () async {
    expect(await db.readSettings(), isEmpty);
    await db.setSetting('theme_mode', 'dark');
    await db.setSetting('theme_mode', 'light');
    expect(await db.readSettings(), {'theme_mode': 'light'});
  });

  final uuidV5 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('seed ids are fixed UUID v5', () async {
    expect(cashAccountId, matches(uuidV5));
    expect(cashAccountId, seedId('cash'));
    expect((await db.select(db.accounts).getSingle()).id, cashAccountId);
    for (final c in await db.select(db.categories).get()) {
      expect(c.id, matches(uuidV5), reason: c.name);
    }
  });

  test('installments are card expenses only', () async {
    await fixtures();
    await expectLater(
      move('expense', account: 'bank', purchase: 'purchase', installment: 1),
      fails('CHECK'),
    );
    await expectLater(
      move('income', account: 'bank', purchase: 'purchase', installment: 1),
      fails('CHECK'),
    );
    await expectLater(
      move('expense', card: 'card', purchase: 'purchase', installment: 37),
      fails('CHECK'),
    );
  });

  test('recurring payment shape', () async {
    await fixtures();
    var n = 0;
    Future<void> rule(String kind, {String? account, String? card}) => db
        .into(db.recurringRules)
        .insert(
          RecurringRulesCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: Value('r${n++}'),
            kind: kind,
            name: 'Kural',
            amountKurus: 100,
            isVariable: false,
            frequency: 'monthly',
            startDate: day,
            endKind: 'never',
            autoPost: true,
            remind: false,
            accountId: Value(account),
            cardId: Value(card),
            categoryId: seedId('cat-exp-0'),
          ),
        );
    await expectLater(
      rule('expense', account: 'bank', card: 'card'),
      fails('CHECK'),
    );
    await expectLater(rule('expense'), fails('CHECK'));
    await expectLater(rule('income', card: 'card'), fails('CHECK'));
    await expectLater(
      rule('income', account: 'bank', card: 'card'),
      fails('CHECK'),
    );
    await rule('expense', card: 'card');
    await rule('expense', account: 'bank');
    await rule('income', account: 'bank');
  });

  test('a loan is paid from exactly one place', () async {
    await fixtures();
    var n = 0;
    Future<void> loan({String? account, String? card}) => db
        .into(db.loans)
        .insert(
          LoansCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: Value('l${n++}'),
            name: 'Konut',
            installmentKurus: 100,
            totalCount: 12,
            paidAtStart: 0,
            paymentDay: 5,
            accountId: Value(account),
            cardId: Value(card),
          ),
        );
    await expectLater(loan(account: 'bank', card: 'card'), fails('CHECK'));
    await expectLater(loan(), fails('CHECK'));
    await loan(account: 'bank');
    await loan(card: 'card');
  });

  test('one cash account that cannot be archived', () async {
    await expectLater(
      db
          .into(db.accounts)
          .insert(
            AccountsCompanion.insert(
              createdAt: db.now(),
              updatedAt: db.now(),
              name: 'Cüzdan',
              kind: 'cash',
              openingBalanceKurus: 0,
              openingAt: day,
            ),
          ),
      fails('UNIQUE'),
    );
    await expectLater(
      db.customStatement(
        "UPDATE accounts SET archived_at = 1 WHERE kind = 'cash'",
      ),
      fails('CHECK'),
    );
  });

  test('card limit and last four', () async {
    var n = 0;
    Future<void> card({int limit = 100, String? last4}) => db
        .into(db.cards)
        .insert(
          CardsCompanion.insert(
            createdAt: db.now(),
            updatedAt: db.now(),
            id: Value('c${n++}'),
            name: 'Kart',
            bankName: 'Banka',
            last4: Value(last4),
            theme: 0,
            limitKurus: limit,
            openingDebtKurus: 0,
            openingAt: day,
            statementDay: 1,
            dueDay: 10,
          ),
        );
    await expectLater(card(limit: 0), fails('CHECK'));
    await expectLater(card(last4: '12a4'), fails('CHECK'));
    await expectLater(card(last4: '123'), fails('CHECK'));
    await card();
    await card(last4: '0356');
  });

  test('setSetting bumps updatedAt', () async {
    var t = DateTime(2026, 11, 30, 10, 0, 0, 700);
    final timed = testDb(clock: () => t);
    addTearDown(timed.close);
    await timed.setSetting('theme_mode', 'dark');
    t = t.add(const Duration(seconds: 5));
    await timed.setSetting('theme_mode', 'light');
    final row = await timed.select(timed.settings).getSingle();
    expect(row.updatedAt, DateTime(2026, 11, 30, 10, 0, 5));
  });

  test('seed writes one timestamp', () async {
    final timed = testDb(clock: () => DateTime(2026, 11, 30, 10, 0, 0, 700));
    addTearDown(timed.close);
    final at = DateTime(2026, 11, 30, 10);
    final cash = await timed.select(timed.accounts).getSingle();
    expect(cash.createdAt, at);
    expect(cash.updatedAt, at);
    final categories = await timed.select(timed.categories).get();
    expect(categories, hasLength(15));
    for (final c in categories) {
      expect(c.createdAt, at, reason: c.name);
      expect(c.updatedAt, at, reason: c.name);
    }
  });

  test('now() is whole seconds', () {
    final timed = testDb(clock: () => DateTime(2026, 11, 30, 10, 0, 0, 700));
    addTearDown(timed.close);
    expect(timed.now(), DateTime(2026, 11, 30, 10));
  });
}
