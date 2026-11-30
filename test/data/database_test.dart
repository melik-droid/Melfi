import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/format/text.dart';
import 'package:melfi/data/db/database.dart';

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
            id: const Value('debt'),
            personName: 'Kardeşim',
            totalKurus: 300000,
          ),
        );
    await db
        .into(db.installmentPurchases)
        .insert(
          InstallmentPurchasesCompanion.insert(
            id: const Value('purchase'),
            cardId: 'card',
            categoryId: 'seed-cat-exp-0',
            totalKurus: 60000,
            installmentCount: 6,
            purchaseDate: day,
          ),
        );
    await db
        .into(db.recurringRules)
        .insert(
          RecurringRulesCompanion.insert(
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
            categoryId: 'seed-cat-exp-9',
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
    expect(db.schemaVersion, 1);
  });

  test('seeds cash and categories', () async {
    final account = await db.select(db.accounts).getSingle();
    expect(account.id, 'seed-cash');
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
    expect(expense.first.id, 'seed-cat-exp-0');
    expect(expense.first.icon, 'shopping-cart');
    expect(expense.first.keywords, ['migros', 'bim', 'a101', 'şok', 'market']);
    expect(expense.first.nameKey, 'market');
    expect(income.first.keywords, isEmpty);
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
    await move('transfer', account: 'bank', to: 'seed-cash');
    await move('card_payment', account: 'bank', card: 'card');
    await move('debt_payment', account: 'bank', debt: 'debt');
    expect(await db.select(db.movements).get(), hasLength(7));
  });

  test('category names are unique per kind in Turkish case', () async {
    Future<void> category(String id, String kind, String name) => db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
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
}
