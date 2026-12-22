import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/change_tracking.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/db/stored_rows.dart';
import 'package:melfi/data/db/tables.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/record_codec.dart';

import '../../support/db.dart';

void main() {
  late AppDatabase db;
  late RecordCodec codec;
  final now = DateTime(2026, 12, 1, 10);

  setUp(() {
    db = testDb(clock: () => now);
    codec = RecordCodec(db);
  });
  tearDown(() => db.close());

  Future<String> addCard({int? pattern}) => CardsRepo(db).add(
    name: 'Maximum',
    bankName: 'Banka',
    theme: 1,
    pattern: pattern,
    limitKurus: 1000000,
    debtKurus: 0,
    statementDay: 25,
    dueDay: 5,
  );

  test(
    'every synced table is in syncOrder, after what it references',
    () async {
      final installments = (
        db.movements.actualTableName,
        db.installmentPurchases.actualTableName,
      );
      for (final table in db.dataTables) {
        if (table is! SyncColumns) continue;
        final name = table.actualTableName;
        expect(syncOrder, contains(name));
        final keys = await db
            .customSelect('PRAGMA foreign_key_list("$name")')
            .get();
        for (final key in keys) {
          final target = key.read<String>('table');
          // Installments travel inside their purchase.
          if ((name, target) == installments) continue;
          expect(
            syncOrder.indexOf(target),
            lessThan(syncOrder.indexOf(name)),
            reason: '$name references $target',
          );
        }
      }
      expect(syncOrder, contains(db.settings.actualTableName));
    },
  );

  test(
    'a purchase carries its installments and they do not travel alone',
    () async {
      final card = await addCard();
      final category = await CategoriesRepo(db)
          .add(kind: 'expense', name: 'Kırtasiye', icon: 'pencil');
      final moves = MovesRepo(db);
      await moves.add(
        EntryDraft(
          kind: EntryKind.expense,
          amountKurus: 30000,
          date: DateTime(2026, 11, 28),
          categoryId: category,
          payment: PaymentRef(PaymentKind.card, card),
          installments: 3,
        ),
      );
      final single = (await moves.add(
        EntryDraft(
          kind: EntryKind.expense,
          amountKurus: 500,
          date: DateTime(2026, 11, 29),
          categoryId: category,
          payment: PaymentRef(PaymentKind.account, cashAccountId),
        ),
      )).id;

      final all = await codec.readAll();

      final purchase = all.singleWhere(
        (r) => r.kind == 'installment_purchases',
      );
      final rows = purchase.data['movements']! as List<Map<String, Object?>>;
      expect([for (final row in rows) row['installment_no']], [1, 2, 3]);
      expect(rows.map((r) => r['purchase_id']).toSet(), {purchase.id});
      expect(purchase.data['total_kurus'], 30000);
      expect(purchase.changedAt, now.millisecondsSinceEpoch);
      final alone = all.where((r) => r.kind == 'movements');
      expect([for (final r in alone) r.id], [single]);
      expect(alone.single.data['purchase_id'], isNull);

      expect(
        await codec.read('installment_purchases', purchase.id),
        purchase.data,
      );
      expect(await codec.read('movements', single), alone.single.data);
      expect(await codec.read('movements', 'none'), isNull);
      expect(await codec.read('installment_purchases', 'none'), isNull);

      final order = [for (final r in all) syncOrder.indexOf(r.kind)];
      expect(order, [...order]..sort());
    },
  );

  test('a soft deleted record is read too', () async {
    final card = await addCard();
    await (db.update(db.cards)..where((c) => c.id.equals(card))).write(
      CardsCompanion(deletedAt: Value(now)),
    );

    final record = (await codec.readAll()).singleWhere((r) => r.id == card);

    expect(record.data['deleted_at'], isNotNull);
  });

  test('settings of the device stay out', () async {
    await db.setSetting('theme', 'dark');
    for (final key in syncedSettings.skip(1)) {
      await db.setSetting(key, '1');
    }

    final settings = (await codec.readAll()).where((r) => r.kind == 'settings');

    expect({for (final r in settings) r.id}, syncedSettings.skip(1).toSet());
    final warn = settings.singleWhere((r) => r.id == 'budget_warn_percent');
    expect(warn.data['value'], '1');
    expect(warn.changedAt, now.millisecondsSinceEpoch);
    expect(await codec.read('settings', 'budget_warn_percent'), warn.data);
    // Gone, which is news for the other devices.
    expect(await codec.read('settings', syncedSettings.first), isEmpty);
    expect(await codec.read('settings', 'none'), isNull);
  });

  test('a record from an older schema gets defaults', () async {
    final card = await addCard(pattern: 3);
    final old = <String, Object?>{...(await codec.read('cards', card))!}
      ..remove('pattern');

    await writeStoredRow(db, db.cards, {...old, 'later': 1}, replace: true);

    expect((await codec.read('cards', card))!['pattern'], isNull);

    await writeStoredRow(db, db.movements, {
      'id': 'old',
      'created_at': 0,
      'updated_at': 0,
      'kind': 'income',
      'amount_kurus': 100,
      'date': '2026-11-01',
      'account_id': cashAccountId,
    }, replace: true);

    final movement = await (db.select(
      db.movements,
    )..where((m) => m.id.equals('old'))).getSingle();
    expect(movement.generated, isFalse);
    expect(movement.status, 'posted');
  });

  test('a value of the wrong type is refused', () async {
    final card = await addCard();
    final row = (await codec.read('cards', card))!;

    for (final wrong in [
      {...row, 'limit_kurus': 'many'},
      {...row, 'name': 5},
      {...row, 'theme': 1.5},
    ]) {
      await expectLater(
        writeStoredRow(db, db.cards, wrong, replace: true),
        throwsFormatException,
      );
    }
    expect(await codec.read('cards', card), row);
  });

  test('without replace a row that exists is refused', () async {
    final card = await addCard();
    final row = (await codec.read('cards', card))!;

    await expectLater(writeStoredRow(db, db.cards, row), throwsA(anything));
  });

  test('replacing never deletes another row', () async {
    final categories = CategoriesRepo(db);
    await categories.add(kind: 'expense', name: 'Kitap', icon: 'book');
    final other = await categories.add(
      kind: 'expense',
      name: 'Kırtasiye',
      icon: 'pencil',
    );
    Future<List<Map<String, Object?>>> rows() async => [
      for (final row
          in await db
              .customSelect('SELECT * FROM categories ORDER BY id')
              .get())
        row.data,
    ];
    final before = await rows();
    final taken = {
      ...(await codec.read('categories', other))!,
      'name': 'Kitap',
      'name_key': 'kitap',
    };

    await expectLater(
      writeStoredRow(db, db.categories, taken, replace: true),
      throwsA(anything),
    );

    expect(await rows(), before);
  });
}
