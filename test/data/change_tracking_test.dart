import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/change_tracking.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/db/tables.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/data/repos/statements_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/domain/savings.dart';

import '../support/db.dart';

typedef Noted = (String, String);

void main() {
  late AppDatabase db;
  late SyncStore store;
  late MovesRepo moves;
  late RecurringRepo rules;
  var now = DateTime(2026, 11, 30, 10);

  setUp(() {
    now = DateTime(2026, 11, 30, 10);
    db = testDb(clock: () => now);
    store = SyncStore(db);
    moves = MovesRepo(db);
    rules = RecurringRepo(db);
  });
  tearDown(() => db.close());

  final cash = PaymentRef(PaymentKind.account, cashAccountId);
  final category = seedId('cat-exp-0');

  Future<Set<Noted>> noted() async => {
    for (final e in await store.waiting()) (e.kind, e.recordId),
  };

  /// As after a sync that sent everything.
  Future<void> clear() => db.delete(db.syncEntries).go();

  EntryDraft expense({int amount = 5000, PaymentRef? on, int count = 1}) =>
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: amount,
        date: now,
        categoryId: category,
        payment: on ?? cash,
        installments: count,
      );

  RuleDraft rent({int day = 30, bool auto = true, int amount = 900000}) =>
      RuleDraft(
        kind: 'expense',
        name: 'Kira',
        amountKurus: amount,
        isVariable: false,
        schedule: Schedule(
          frequency: Frequency.monthly,
          dayOfMonth: day,
          startDate: now,
        ),
        autoPost: auto,
        payment: cash,
        categoryId: category,
      );

  Future<String> addCard() => CardsRepo(db).add(
    name: 'Maximum',
    bankName: 'İş Bankası',
    theme: 0,
    limitKurus: 5000000,
    debtKurus: 0,
    statementDay: 25,
    dueDay: 5,
  );

  Future<List<Movement>> ofRule(String id) =>
      (db.select(db.movements)..where((m) => m.ruleId.equals(id))).get();

  Future<Movement> move(String id) =>
      (db.select(db.movements)..where((m) => m.id.equals(id))).getSingle();

  Future<SyncEntry> entry(String id) => (db.select(
    db.syncEntries,
  )..where((e) => e.recordId.equals(id))).getSingle();

  test('nothing is noted without an account', () async {
    await moves.add(expense());
    await db.setSetting(dueWarnDaysKey, '3');
    expect(await noted(), isEmpty);
    await store.link('a');
    await store.unlink();
    await moves.add(expense());
    expect(await noted(), isEmpty);
  });

  test(
    'the count of changes never goes back, also after its entries went',
    () async {
      await store.link('a');
      final ref = await moves.add(expense());
      await moves.replace(ref, expense(amount: 6000));
      final other = await moves.add(expense());
      final counts = [
        for (final r in [ref, other]) (await entry(r.id)).version,
      ];
      expect(counts.last, greaterThan(counts.first));

      await clear();
      await moves.replace(ref, expense(amount: 7000));

      expect((await entry(ref.id)).version, greaterThan(counts.last));
    },
  );

  test('the first change of a known record has a count of its own', () async {
    final ref = await moves.add(expense());
    await store.link('a');
    // As the account's records are noted when they come in.
    await db
        .into(db.syncEntries)
        .insert(
          SyncEntriesCompanion.insert(
            kind: 'movements',
            recordId: ref.id,
            waiting: false,
            changedAt: 0,
          ),
        );
    final known = await entry(ref.id);
    await moves.replace(ref, expense(amount: 6000));
    expect((await entry(ref.id)).version, greaterThan(known.version));
  });

  test('every synced table has its triggers', () {
    final sql = changeTracking(db).join('\n');
    for (final table in db.allTables) {
      final synced = table is SyncColumns || table == db.settings;
      final on = 'ON main."${table.actualTableName}"';
      expect(sql.contains('AFTER INSERT $on'), synced, reason: on);
      expect(sql.contains('AFTER UPDATE $on'), synced, reason: on);
    }
  });

  group('each write path notes its record', () {
    late EntryRef entryRef;
    late String card, goal;

    setUp(() async {
      entryRef = await moves.add(expense());
      card = await addCard();
      goal = await SavingsRepo(db).addGoal(name: 'Tatil', targetKurus: 100000);
      await store.link('a');
    });

    final paths = <String, Future<Set<Noted>> Function()>{
      'movement add': () async => {
        ('movements', (await moves.add(expense())).id),
      },
      'movement edit': () async {
        await moves.replace(entryRef, expense(amount: 6000));
        return {('movements', entryRef.id)};
      },
      'movement remove': () async {
        await moves.remove(entryRef);
        return {('movements', entryRef.id)};
      },
      'movement restore': () async {
        await store.applying(() => moves.remove(entryRef));
        await moves.restore(entryRef);
        return {('movements', entryRef.id)};
      },
      'account': () async => {
        (
          'accounts',
          await AccountsRepo(db).add(name: 'Banka', balanceKurus: 1),
        ),
      },
      'card': () async => {('cards', await addCard())},
      'category': () async => {
        (
          'categories',
          await CategoriesRepo(db)
              .add(kind: 'expense', name: 'Kedi', icon: 'cat'),
        ),
      },
      'rule': () async => {('recurring_rules', await rules.add(rent(day: 5)))},
      'loan, with its rule': () async {
        final id = await DebtsRepo(db).addLoan(
          LoanDraft(
            name: 'Araba',
            installmentKurus: 100000,
            totalCount: 12,
            paidCount: 2,
            paymentDay: 5,
            payment: cash,
          ),
        );
        final rule = await (db.select(
          db.recurringRules,
        )..where((r) => r.loanId.equals(id))).getSingle();
        return {('loans', id), ('recurring_rules', rule.id)};
      },
      'debt': () async => {
        (
          'personal_debts',
          await DebtsRepo(db).addDebt(personName: 'Ali', totalKurus: 1000),
        ),
      },
      'statement': () async {
        await StatementsRepo(db).save(card, DateTime(2026, 11, 25), 1000);
        final row = await db.select(db.cardStatements).getSingle();
        return {('card_statements', row.id)};
      },
      'statement revived after an undo': () async {
        final statements = StatementsRepo(db);
        final cut = DateTime(2026, 11, 25);
        await store.applying(() async {
          await statements.save(card, cut, 1000);
          await statements.undoSave(card, cut, null);
        });
        await statements.save(card, cut, 1000);
        final row = await db.select(db.cardStatements).getSingle();
        return {('card_statements', row.id)};
      },
      'goal': () async => {
        (
          'savings_goals',
          await SavingsRepo(db).addGoal(name: 'Ev', targetKurus: 1000),
        ),
      },
      'wish item': () async => {
        (
          'wish_items',
          await SavingsRepo(db).addItem(
            const WishDraft(
              name: 'Kulaklık',
              priceKurus: 1000,
              need: false,
              isGoal: false,
            ),
          ),
        ),
      },
      'set-aside': () async => {
        (
          'set_asides',
          await SavingsRepo(db).setAside(
            GoalRef(goal),
            accountId: cashAccountId,
            amountKurus: 1000,
            date: now,
          ),
        ),
      },
      for (final key in syncedSettings)
        'setting $key': () async {
          await db.setSetting(key, '1');
          return {('settings', key)};
        },
      'setting changed': () async {
        await store.applying(() => db.setSetting(cardSortKey, 'debt'));
        await db.setSetting(cardSortKey, 'left');
        return {('settings', cardSortKey)};
      },
      'setting removed': () async {
        await store.applying(() => db.setSetting(cardOrderKey, 'x'));
        await (db.delete(
          db.settings,
        )..where((s) => s.key.equals(cardOrderKey))).go();
        return {('settings', cardOrderKey)};
      },
    };
    for (final MapEntry(key: name, value: run) in paths.entries) {
      test(name, () async {
        final expected = await run();
        expect(await noted(), expected);
      });
    }
  });

  test('a write that changes nothing but its time is not noted', () async {
    final id = await AccountsRepo(db).add(name: 'Banka', balanceKurus: 1);
    await db.setSetting(cardSortKey, 'debt');
    await store.link('a');
    now = now.add(const Duration(minutes: 1));
    await AccountsRepo(db).update(id, name: 'Banka');
    await db.setSetting(cardSortKey, 'debt');
    expect(await noted(), isEmpty);
  });

  test('a purchase is one record', () async {
    final on = PaymentRef(PaymentKind.card, await addCard());
    await store.link('a');
    final ref = await moves.add(expense(on: on, count: 6, amount: 60000));
    final only = {('installment_purchases', ref.id)};
    expect(await noted(), only);

    await clear();
    now = now.add(const Duration(minutes: 1));
    final edit = await moves.replace(
      ref,
      expense(on: on, count: 3, amount: 60000),
    );
    expect(await noted(), only);
    // The dropped rows carry the old time; the record has the edit's.
    expect((await entry(ref.id)).changedAt, now.millisecondsSinceEpoch);

    await clear();
    now = now.add(const Duration(minutes: 1));
    await moves.undoReplace(edit);
    expect(await noted(), only);
    expect((await entry(ref.id)).changedAt, now.millisecondsSinceEpoch);

    await clear();
    await moves.remove(ref);
    expect(await noted(), only);
  });

  test('dropping an installment alone notes its purchase', () async {
    final on = PaymentRef(PaymentKind.card, await addCard());
    final ref = await moves.add(expense(on: on, count: 3, amount: 60000));
    final single = await moves.add(expense());
    await store.link('a');
    await (db.delete(
      db.movements,
    )..where((m) => m.installmentNo.equals(3) | m.id.equals(single.id))).go();
    expect(await noted(), {('installment_purchases', ref.id)});
  });

  test('other settings stay here', () async {
    await store.link('a');
    for (final key in ['theme_mode', 'budget_notices_sent']) {
      await db.setSetting(key, '1');
      await db.setSetting(key, '2');
      await (db.delete(db.settings)..where((s) => s.key.equals(key))).go();
    }
    expect(await noted(), isEmpty);
  });

  test('generating notes the record, not the rule', () async {
    final id = await rules.add(rent(day: 1));
    await store.link('a');
    now = DateTime(2026, 12, 1, 9);
    expect(await rules.generate(now), 1);
    expect(await noted(), {('movements', (await ofRule(id)).single.id)});
    expect(
      (await db.select(db.recurringRules).getSingle()).generatedThrough,
      DateTime(2026, 12, 1),
    );
  });

  test('deleting a rule notes only the rule', () async {
    final id = await rules.add(rent(day: 1, auto: false));
    now = DateTime(2026, 12, 1, 9);
    await rules.generate(now);
    final before = (await ofRule(id)).single;
    expect(before.status, 'pending');
    expect(before.generated, isTrue);
    await store.link('a');
    now = now.add(const Duration(hours: 2));

    final removal = await rules.delete(id);

    // The others drop these rows themselves, so only the rule is news.
    expect(await noted(), {('recurring_rules', id)});
    final gone = await move(before.id);
    expect(gone.deletedAt, now);
    expect(gone.updatedAt, before.updatedAt);
    expect(gone.generated, isTrue);

    await rules.undoDelete(removal);
    final back = await move(before.id);
    expect(back.deletedAt, isNull);
    expect(back.updatedAt, now);
    expect(await noted(), contains(('movements', before.id)));
  });

  test('applied rows are not noted', () async {
    await store.link('a');
    final id = await store.applying(() => rules.add(rent()));
    expect(await noted(), isEmpty);
    expect(await ofRule(id), hasLength(1));
  });

  test('applying inside applying still notes nothing', () async {
    await store.link('a');
    await store.applying(() async {
      await store.applying(() => moves.add(expense()));
      await moves.add(expense());
    });
    expect(await noted(), isEmpty);
    await moves.add(expense());
    expect(await noted(), hasLength(1));
  });

  test('a failed apply is rolled back and noting goes on', () async {
    await store.link('a');
    await expectLater(
      store.applying(() async {
        await moves.add(expense());
        throw StateError('broken');
      }),
      throwsStateError,
    );
    expect(await db.select(db.movements).get(), isEmpty);
    expect(await noted(), isEmpty);
    final ref = await moves.add(expense());
    expect(await noted(), {('movements', ref.id)});
  });

  test('a second change raises the version', () async {
    final ref = await moves.add(expense());
    await store.link('a');
    now = now.add(const Duration(minutes: 1));
    await moves.replace(ref, expense(amount: 6000));
    final first = (await entry(ref.id)).version;
    expect((await entry(ref.id)).changedAt, now.millisecondsSinceEpoch);

    // Sent in between: it waits again, and what the server gave stays.
    await db
        .update(db.syncEntries)
        .write(
          const SyncEntriesCompanion(waiting: Value(false), serverNo: Value(7)),
        );
    now = now.add(const Duration(minutes: 1));
    await moves.replace(ref, expense(amount: 7000));
    final e = await entry(ref.id);
    expect(e.version, first + 1);
    expect(e.changedAt, now.millisecondsSinceEpoch);
    expect(e.waiting, isTrue);
    expect(e.serverNo, 7);
  });

  group('the mark goes with the first touch', () {
    Future<Movement> generated({bool auto = true}) async {
      final id = await rules.add(rent(day: 1, auto: auto));
      now = DateTime(2026, 12, 1, 9);
      await rules.generate(now);
      final row = (await ofRule(id)).single;
      expect(row.generated, isTrue);
      return row;
    }

    final touches = <String, Future<void> Function(Movement)>{
      'approve': (m) => rules.approve(m.id, m.amountKurus),
      'skip': (m) => rules.skip(m.id),
      'edit': (m) => moves.replace(MoveRef(m.id), expense(amount: 1)),
      'remove': (m) => moves.remove(MoveRef(m.id)),
    };
    for (final MapEntry(key: name, value: touch) in touches.entries) {
      for (final linked in [false, true]) {
        test('$name${linked ? ', linked' : ''}', () async {
          if (linked) await store.link('a');
          final row = await generated(
            auto: name != 'approve' && name != 'skip',
          );
          await clear();
          await touch(row);
          expect((await move(row.id)).generated, isFalse);
          expect((await noted()).contains(('movements', row.id)), linked);
        });
      }
    }

    test('deleting its category is not a touch', () async {
      final row = await generated();
      final ref = await moves.add(expense());
      await store.link('a');
      final before = [await move(row.id), await move(ref.id)];
      now = now.add(const Duration(hours: 2));
      final repo = CategoriesRepo(db);
      final removal = await repo.delete(category);

      // Every device makes the same repair, so only the category is news.
      expect(await noted(), {('categories', category)});
      final moved = [await move(row.id), await move(ref.id)];
      final other = moved.first.categoryId;
      expect(other, isNot(category));
      expect(moved, [
        for (final m in before) m.copyWith(categoryId: Value(other)),
      ]);

      // The others have repaired their rows by then: the undo sends them.
      await repo.undoDelete(removal);
      expect(
        await noted(),
        containsAll([
          ('categories', category),
          ('movements', row.id),
          ('movements', ref.id),
          ('recurring_rules', row.ruleId!),
        ]),
      );
    });

    test('deleting its category keeps the mark without an account', () async {
      final row = await generated();
      await CategoriesRepo(db).delete(category);
      expect((await move(row.id)).generated, isTrue);
    });

    test('undoing an edit does not bring it back', () async {
      final row = await generated();
      final edit = await moves.replace(
        MoveRef(row.id),
        expense(amount: row.amountKurus + 1),
      );
      await moves.undoReplace(edit);
      final after = await move(row.id);
      expect(after.amountKurus, row.amountKurus);
      expect(after.generated, isFalse);
    });

    test('generating again leaves it', () async {
      final row = await generated();
      await rules.generate(now);
      expect((await move(row.id)).generated, isTrue);
    });

    test('a write of the same values leaves it', () async {
      final row = await generated();
      await db.update(db.movements).replace(row.copyWith(updatedAt: now));
      expect((await move(row.id)).generated, isTrue);
    });

    test('applied rows keep the mark they came with', () async {
      final row = await generated();
      await store.link('a');
      await store.applying(
        () => db.update(db.movements).replace(row.copyWith(amountKurus: 7)),
      );
      final after = await move(row.id);
      expect(after.amountKurus, 7);
      expect(after.generated, isTrue);
      expect(await noted(), isEmpty);
    });
  });

  test('opening twice works', () async {
    final dir = Directory.systemTemp.createTempSync('melfi');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/melfi.sqlite');
    AppDatabase open() => AppDatabase(NativeDatabase(file), () => now);

    final first = open();
    await SyncStore(first).link('a');
    await first.close();

    final second = open();
    addTearDown(second.close);
    // Set up again on the same connection, as a second opening would.
    for (final statement in changeTracking(second)) {
      await second.customStatement(statement);
    }
    final ref = await MovesRepo(second).add(expense());
    final e = (await SyncStore(second).waiting()).single;
    // The first change is number 2; noted twice it would be 3.
    expect((e.kind, e.recordId, e.version), ('movements', ref.id, 2));
  });

  test('the account and the waiting count can be watched', () async {
    final accounts = <String?>[];
    final counts = <int>[];
    final a = store.watchAccount().listen(accounts.add);
    final b = store.watchWaiting().listen(counts.add);
    addTearDown(a.cancel);
    addTearDown(b.cancel);
    await pumpEventQueue();
    await store.link('a');
    await pumpEventQueue();
    expect(await store.account(), 'a');
    await moves.add(expense());
    await pumpEventQueue();
    await store.applying(() => moves.add(expense()));
    await pumpEventQueue();
    await store.unlink();
    await pumpEventQueue();
    expect(await store.account(), isNull);
    expect(accounts, [null, 'a', null]);
    expect(counts, [0, 1, 0]);
  });

  test('wiping and restoring work on a linked device', () async {
    final on = PaymentRef(PaymentKind.card, await addCard());
    await moves.add(expense());
    await moves.add(expense(on: on, count: 3, amount: 60000));
    await rules.add(rent());
    await db.setSetting(cardSortKey, 'debt');
    final backups = BackupRepo(db);
    final file = await backups.export();
    await store.link('a');

    await backups.wipe(language: 'tr');
    expect(await db.select(db.movements).get(), isEmpty);
    await backups.restore(file);
    expect(await db.select(db.movements).get(), hasLength(5));
    expect(await store.account(), 'a');
    // The rows come back as they were, the mark included.
    expect(
      (await db.select(db.movements).get()).where((m) => m.generated),
      hasLength(1),
    );
  });
}
