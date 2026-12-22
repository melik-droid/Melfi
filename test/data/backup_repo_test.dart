import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/statements_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';

import '../support/db.dart';
import '../support/l10n.dart';

void main() {
  late AppDatabase db;
  late BackupRepo repo;
  var now = DateTime(2026, 12, 1, 10);

  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    db = testDb(clock: () => now);
    repo = BackupRepo(db);
  });
  tearDown(() => db.close());

  /// Every row of every table, in a stable order.
  Future<Map<String, List<String>>> dump() async => {
    for (final table in db.dataTables)
      table.actualTableName: [
        for (final row
            in await db
                .customSelect('SELECT * FROM "${table.actualTableName}"')
                .get())
          jsonEncode(row.data),
      ]..sort(),
  };

  /// At least one row in every table, one of them soft deleted.
  Future<void> fill() async {
    final cards = CardsRepo(db);
    final card = await cards.add(
      name: 'Maximum',
      bankName: 'Banka',
      last4: '4821',
      theme: 1,
      limitKurus: 1000000,
      debtKurus: 0,
      statementDay: 25,
      dueDay: 5,
    );
    final bank = await AccountsRepo(db).add(name: 'Banka', balanceKurus: 5000);
    final categories = CategoriesRepo(db);
    final category = await categories.add(
      kind: 'expense',
      name: 'Kırtasiye',
      icon: 'pencil',
      keywords: ['kalem', 'defter'],
      monthlyLimitKurus: 10000,
    );
    final moves = MovesRepo(db);
    await moves.add(
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 30000,
        date: DateTime(2026, 11, 28),
        note: 'taksitli; "şey"',
        categoryId: category,
        payment: PaymentRef(PaymentKind.card, card),
        installments: 3,
      ),
    );
    final gone = await moves.add(
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 100,
        date: DateTime(2026, 11, 29),
        categoryId: category,
        payment: PaymentRef(PaymentKind.account, bank),
      ),
    );
    await moves.remove(gone);
    await StatementsRepo(db).save(card, DateTime(2026, 11, 25), 5000);
    final debts = DebtsRepo(db);
    await debts.addLoan(
      LoanDraft(
        name: 'Araba',
        installmentKurus: 1000,
        totalCount: 12,
        paidCount: 2,
        paymentDay: 5,
        payment: PaymentRef(PaymentKind.account, bank),
      ),
    );
    await debts.addDebt(personName: 'Ali', totalKurus: 5000);
    await db.setSetting('theme_mode', 'dark');
    await db.setSetting(defaultPaymentKey, 'card:$card');
    await db.setSetting(cardSortKey, 'debt');
    await db.setSetting('budget_notices_sent', 'x');
    // Savings tables (schema 3); SavingsRepo writes these in the app.
    await db
        .into(db.savingsGoals)
        .insert(
          SavingsGoalsCompanion.insert(
            id: const Value('g1'),
            name: 'Tatil',
            targetKurus: 3000000,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.wishItems)
        .insert(
          WishItemsCompanion.insert(
            id: const Value('w1'),
            name: 'Kulaklık',
            priceKurus: 425000,
            need: false,
            isGoal: true,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.setAsides)
        .insert(
          SetAsidesCompanion.insert(
            goalId: const Value('g1'),
            accountId: bank,
            amountKurus: 120000,
            date: DateTime(2026, 11, 3),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<Map<String, dynamic>> exported() async =>
      jsonDecode(utf8.decode(await repo.export())) as Map<String, dynamic>;

  Uint8List bytes(Object? json) => utf8.encode(jsonEncode(json));

  Matcher problem(BackupProblem expected) => throwsA(
    isA<BackupException>().having((e) => e.problem, 'problem', expected),
  );

  test('the backup holds every table and every row', () async {
    await fill();
    final file = await exported();
    expect(file['app'], 'melfi');
    expect(file['format'], 1);
    expect(file['schema'], db.schemaVersion);
    expect(DateTime.parse(file['createdAt'] as String), now);
    final tables = file['tables'] as Map<String, dynamic>;
    expect(tables.keys.toSet(), {
      for (final t in db.dataTables) t.actualTableName,
    });
    final before = await dump();
    for (final MapEntry(:key, :value) in before.entries) {
      expect(value, isNotEmpty, reason: key);
      expect(tables[key], hasLength(value.length), reason: key);
    }
    expect(backupFileName(l10nTr, now), 'melfi-yedek-2026-12-01.json');
  });

  test('a backup leaves out what stays on the device', () async {
    await db
        .into(db.syncEntries)
        .insert(
          SyncEntriesCompanion.insert(
            kind: 'movements',
            recordId: 'm1',
            waiting: true,
            changedAt: 1,
          ),
        );
    await db
        .into(db.syncState)
        .insert(SyncStateCompanion.insert(key: 'cursor', value: '7'));
    await db
        .into(db.autoBackups)
        .insert(
          AutoBackupsCompanion.insert(
            createdAt: now,
            reason: 'restore',
            content: Uint8List.fromList([1, 2, 3]),
          ),
        );
    Future<List<Object>> local() async => [
      ...await db.select(db.syncEntries).get(),
      ...await db.select(db.syncState).get(),
      ...await db.select(db.autoBackups).get(),
    ];
    final before = await local();
    expect(before, hasLength(3));

    final file = await exported();
    final tables = file['tables'] as Map<String, dynamic>;
    for (final name in ['sync_entries', 'sync_state', 'auto_backups']) {
      expect(tables.keys, isNot(contains(name)));
    }
    await repo.restore(bytes(file));
    expect(await local(), before);
    await repo.wipe(language: 'tr');
    expect(await local(), before);
  });

  test("starting over writes the names in the app's language", () async {
    await fill();
    await repo.wipe(language: 'en');
    final cash = await (db.select(
      db.accounts,
    )..where((a) => a.id.equals(cashAccountId))).getSingle();
    expect(cash.name, 'Cash');
  });

  test('parse tells the day and the records', () async {
    await fill();
    final backup = repo.parse(await repo.export());
    expect(backup.createdAt, now);
    // Three installments; the deleted record does not count.
    expect(backup.movementCount, 3);
  });

  test('restores a schema 2 backup with empty savings tables', () async {
    final file = File('test/fixtures/backup_schema2.json').readAsBytesSync();
    final backup = repo.parse(file);
    expect(backup.movementCount, greaterThan(0));
    await repo.restore(file);
    final moves = await db.select(db.movements).get();
    expect(moves, isNotEmpty);
    expect(await db.select(db.savingsGoals).get(), isEmpty);
    expect(await db.select(db.wishItems).get(), isEmpty);
    expect(await db.select(db.setAsides).get(), isEmpty);
  });

  test('a schema 3 backup without the savings tables is broken', () async {
    final json = await exported();
    (json['tables'] as Map<String, dynamic>).remove('set_asides');
    expect(() => repo.parse(bytes(json)), problem(BackupProblem.broken));
  });

  test('restore brings every row back as it was', () async {
    await fill();
    final before = await dump();
    final file = await repo.export();
    await repo.wipe(language: 'tr');
    expect(await dump(), isNot(before));
    await repo.restore(file);
    expect(await dump(), before);
    final category = await (db.select(
      db.categories,
    )..where((c) => c.name.equals('Kırtasiye'))).getSingle();
    expect(category.keywords, ['kalem', 'defter']);
  });

  test('restore replaces what came after the backup', () async {
    final file = await repo.export();
    await fill();
    await repo.restore(file);
    expect(await db.select(db.movements).get(), isEmpty);
    expect(await db.select(db.cards).get(), isEmpty);
    expect(await db.select(db.accounts).get(), hasLength(1));
    expect(await db.readSettings(), isEmpty);
  });

  test('unknown tables and columns are ignored', () async {
    await fill();
    final before = await dump();
    final file = await exported();
    final tables = file['tables'] as Map<String, dynamic>;
    tables['sqlite_master'] = [
      {'name': 'x'},
    ];
    tables['future'] = <Object>[];
    (tables['accounts'] as List).cast<Map<String, dynamic>>().first['new"col'] =
        'x';
    await repo.wipe(language: 'tr');
    await repo.restore(bytes(file));
    expect(await dump(), before);
  });

  test('what a longer file left behind is ignored', () async {
    await fill();
    final before = await dump();
    final file = await repo.export();
    // Android may write over a file without cutting off the rest.
    for (final tail in <List<int>>[
      utf8.encode('"x"}]}}'),
      [0xA7, 0x7D, 0x7D],
      file,
    ]) {
      await repo.wipe(language: 'tr');
      await repo.restore(Uint8List.fromList([...file, ...tail]));
      expect(await dump(), before);
    }
  });

  test('a file that is no Melfi backup', () async {
    await fill();
    final before = await dump();
    for (final file in <Uint8List>[
      Uint8List.fromList([0, 159, 146, 150]),
      utf8.encode('Tarih;Tür'),
      utf8.encode(''),
      bytes([1, 2]),
      bytes({'tables': <String, Object>{}}),
      bytes({'app': 'other', 'format': 1}),
    ]) {
      await expectLater(repo.restore(file), problem(BackupProblem.notBackup));
    }
    expect(await dump(), before);
  });

  test('a schema 1 backup, before cards had a pattern, restores', () async {
    await fill();
    final file = await exported();
    final tables = file['tables'] as Map<String, dynamic>;
    for (final row in (tables['cards'] as List).cast<Map<String, dynamic>>()) {
      row.remove('pattern');
    }
    await repo.restore(bytes({...file, 'schema': 1}));
    final card = await db.select(db.cards).getSingle();
    expect(card.theme, 1);
    expect(card.pattern, isNull);
  });

  test('a schema 3 backup restores', () async {
    await fill();
    await db.customStatement('UPDATE movements SET "generated" = 1');
    final file = await exported();
    final tables = file['tables'] as Map<String, dynamic>;
    final rows = (tables['movements'] as List).cast<Map<String, dynamic>>();
    for (final row in rows) {
      row.remove('generated');
    }
    await repo.restore(bytes({...file, 'schema': 3}));
    final moves = await db.select(db.movements).get();
    expect(moves, hasLength(rows.length));
    expect(moves.map((m) => m.generated), everyElement(isFalse));
  });

  test('a backup from a newer version', () async {
    await fill();
    final before = await dump();
    final file = await exported();
    for (final change in [
      {'schema': db.schemaVersion + 1},
      {'format': 2},
    ]) {
      await expectLater(
        repo.restore(bytes({...file, ...change})),
        problem(BackupProblem.newer),
      );
    }
    expect(await dump(), before);
  });

  group('a broken backup changes nothing', () {
    /// A copy of the exported file after [damage].
    Future<Uint8List> damaged(
      void Function(Map<String, dynamic> tables) damage,
    ) async {
      final file = await exported();
      damage(file['tables'] as Map<String, dynamic>);
      return bytes(file);
    }

    List<Map<String, dynamic>> rows(Map<String, dynamic> tables, String name) =>
        (tables[name] as List).cast<Map<String, dynamic>>();

    final cases = <String, void Function(Map<String, dynamic>)>{
      'a missing table': (t) => t.remove('loans'),
      'a table that is no list': (t) => t['loans'] = 'x',
      'a row that is no map': (t) => t['loans'] = [1],
      'text for a number': (t) =>
          rows(t, 'movements').last['amount_kurus'] = 'abc',
      'a number for text': (t) => rows(t, 'cards').first['name'] = 5,
      'a nested value': (t) => rows(t, 'cards').first['name'] = {'a': 'b'},
      'a missing value': (t) => rows(t, 'cards').first.remove('name'),
      'a null where one is needed': (t) =>
          rows(t, 'cards').first['name'] = null,
      'a date that is none': (t) => rows(t, 'movements').last['date'] = 'yarın',
      'keywords that are no list': (t) =>
          rows(t, 'categories').last['keywords'] = '{',
      'a broken rule of the table': (t) =>
          rows(t, 'movements').last['amount_kurus'] = -1,
      'a record pointing nowhere': (t) =>
          rows(t, 'movements').last['card_id'] = 'nowhere',
      'the same id twice': (t) =>
          rows(t, 'cards').add({...rows(t, 'cards').first}),
      'no cash account': (t) =>
          rows(t, 'accounts').removeWhere((r) => r['id'] == cashAccountId),
      'no fallback for expenses': (t) => rows(
        t,
        'categories',
      ).firstWhere((r) => r['id'] == seedId('cat-exp-10'))['is_fallback'] = 0,
      'a deleted fallback for income': (t) => rows(
        t,
        'categories',
      ).firstWhere((r) => r['id'] == seedId('cat-inc-3'))['deleted_at'] = 1,
    };

    for (final MapEntry(key: name, value: damage) in cases.entries) {
      test(name, () async {
        await fill();
        final before = await dump();
        await expectLater(
          repo.restore(await damaged(damage)),
          problem(BackupProblem.broken),
        );
        expect(await dump(), before);
        // The database still takes new records afterwards.
        await db.setSetting('after', '1');
        expect((await db.readSettings())['after'], '1');
      });
    }

    test('a file cut short', () async {
      await fill();
      final before = await dump();
      final file = await repo.export();
      await expectLater(
        repo.restore(Uint8List.sublistView(file, 0, file.length ~/ 2)),
        problem(BackupProblem.broken),
      );
      expect(await dump(), before);
    });
  });

  test('wipe leaves a first launch, with the preferences', () async {
    await fill();
    now = DateTime(2026, 12, 2, 8);
    await repo.wipe(language: 'tr');
    for (final table in <TableInfo>[
      db.cards,
      db.movements,
      db.installmentPurchases,
      db.cardStatements,
      db.recurringRules,
      db.loans,
      db.personalDebts,
    ]) {
      expect(await db.select(table).get(), isEmpty);
    }
    final account = await db.select(db.accounts).getSingle();
    expect(account.id, cashAccountId);
    expect(account.openingBalanceKurus, 0);
    expect(account.openingAt, now);
    expect(await db.select(db.categories).get(), hasLength(15));
    expect(await db.readSettings(), {'theme_mode': 'dark'});
  });

  group('the mark of the first launch', () {
    Future<String?> mark() async => (await db.readSettings())[onboardingKey];

    setUp(() => db.setSetting('theme_mode', 'dark'));

    test('is in no file', () async {
      await db.setSetting(onboardingKey, 'pending');
      final tables = (await exported())['tables'] as Map<String, dynamic>;
      expect(
        [for (final row in tables['settings'] as List) (row as Map)['key']],
        ['theme_mode'],
      );
    });

    test('stays through a restore and a wipe while it is there', () async {
      final file = await repo.export();
      await db.setSetting(onboardingKey, 'pending');
      await repo.restore(file);
      expect(await mark(), 'pending');
      await repo.wipe(language: 'tr');
      expect(await mark(), 'pending');
    });

    test('does not come from a file or a wipe', () async {
      final file = await exported();
      final settings = (file['tables'] as Map)['settings'] as List;
      settings.add({...settings.first as Map, 'key': onboardingKey});
      await repo.restore(bytes(file));
      expect(await db.readSettings(), {'theme_mode': 'dark'});
      await repo.wipe(language: 'tr');
      expect(await mark(), isNull);
    });

    test('in a file does not get in the way of the one here', () async {
      await db.setSetting(onboardingKey, 'pending');
      final file = await exported();
      final settings = (file['tables'] as Map)['settings'] as List;
      settings.add({
        ...settings.first as Map,
        'key': onboardingKey,
        'value': 'other',
      });
      await repo.restore(bytes(file));
      expect(await mark(), 'pending');
    });
  });

  test('watchers hear of a wipe and a restore', () async {
    await fill();
    final file = await repo.export();
    final counts = <int>[];
    final sub = db
        .select(db.cards)
        .watch()
        .listen((rows) => counts.add(rows.length));
    await pumpEventQueue();
    await repo.wipe(language: 'tr');
    await pumpEventQueue();
    await repo.restore(file);
    await pumpEventQueue();
    await sub.cancel();
    expect(counts, [1, 0, 1]);
  });
}
