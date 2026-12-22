import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';

import '../generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  // Every upgrade is checked against the current schema: the app never stops
  // at an older one, and the later steps run whatever the target.

  test('v1 upgrades to v2 keeping cards and what points at them', () async {
    final schema = await verifier.schemaAt(1);
    final raw = schema.rawDatabase;
    raw.execute(
      "INSERT INTO cards (id, name, bank_name, last4, theme, limit_kurus, "
      "opening_debt_kurus, opening_at, statement_day, due_day, sort_order, "
      "created_at, updated_at) VALUES ('c1', 'Max', 'İş', '1234', 3, 500000, "
      "1000, 1764000000, 10, 20, 0, 1764000000, 1764000000)",
    );
    raw.execute(
      "INSERT INTO card_statements (id, card_id, cut_date, amount_kurus, "
      "created_at, updated_at) VALUES ('s1', 'c1', '2026-11-10', 4200, "
      "1764000000, 1764000000)",
    );
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 4);

    final card = await db.select(db.cards).getSingle();
    expect(card.id, 'c1');
    expect(card.theme, 3);
    expect(card.pattern, isNull);
    expect(await db.select(db.cardStatements).get(), hasLength(1));
    final broken = await db.customSelect('PRAGMA foreign_key_check').get();
    expect(broken, isEmpty);
  });

  test('v2 takes more colours and a pattern, within bounds', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 4);
    Future<void> card(String id, int theme, int? pattern) => db.customStatement(
      "INSERT INTO cards (id, name, bank_name, theme, pattern, limit_kurus, "
      "opening_debt_kurus, opening_at, statement_day, due_day, created_at, "
      "updated_at) VALUES (?, 'K', 'B', ?, ?, 100, 0, 0, 1, 1, 0, 0)",
      [id, theme, pattern],
    );
    await card('a', 20, 9);
    await card('b', 63, null);
    await expectLater(card('c', 64, null), throwsA(anything));
    await expectLater(card('d', 0, 64), throwsA(anything));
    await expectLater(card('e', -1, null), throwsA(anything));
  });

  test(
    'upgrade from v2 to v3 keeps data and adds empty savings tables',
    () async {
      final schema = await verifier.schemaAt(2);
      final raw = schema.rawDatabase;
      raw.execute(
        "INSERT INTO accounts (id, name, kind, opening_balance_kurus, "
        "opening_at, sort_order, created_at, updated_at) VALUES ('a1', "
        "'Garanti', 'bank', 4230000, 1764000000, 0, 1764000000, 1764000000)",
      );
      raw.execute(
        "INSERT INTO movements (id, kind, amount_kurus, date, account_id, "
        "status, created_at, updated_at) VALUES ('m1', 'income', 5000, "
        "'2026-11-10', 'a1', 'posted', 1764000000, 1764000000)",
      );
      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 4);

      expect((await db.select(db.accounts).getSingle()).id, 'a1');
      expect((await db.select(db.movements).getSingle()).id, 'm1');
      expect(await db.select(db.savingsGoals).get(), isEmpty);
      expect(await db.select(db.wishItems).get(), isEmpty);
      expect(await db.select(db.setAsides).get(), isEmpty);
    },
  );

  /// One account and one movement, in columns every version since 1 has.
  void oldRecords(dynamic raw) {
    raw.execute(
      "INSERT INTO accounts (id, name, kind, opening_balance_kurus, "
      "opening_at, sort_order, created_at, updated_at) VALUES ('a1', "
      "'Garanti', 'bank', 4230000, 1764000000, 0, 1764000000, 1764000000)",
    );
    raw.execute(
      "INSERT INTO movements (id, kind, amount_kurus, date, account_id, "
      "status, created_at, updated_at) VALUES ('m1', 'income', 5000, "
      "'2026-11-10', 'a1', 'posted', 1764000000, 1764000000)",
    );
  }

  for (final from in [1, 2, 3]) {
    test(
      'upgrade from v$from to v4 keeps records and marks none as generated',
      () async {
        final schema = await verifier.schemaAt(from);
        oldRecords(schema.rawDatabase);
        final db = AppDatabase(schema.newConnection());
        addTearDown(db.close);
        await verifier.migrateAndValidate(db, 4);

        expect((await db.select(db.accounts).getSingle()).id, 'a1');
        final movement = await db.select(db.movements).getSingle();
        expect(movement.id, 'm1');
        expect(movement.generated, isFalse);
        expect(await db.select(db.syncEntries).get(), isEmpty);
        expect(await db.select(db.syncState).get(), isEmpty);
        expect(await db.select(db.autoBackups).get(), isEmpty);
      },
    );
  }
}
