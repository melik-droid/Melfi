import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/today.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/features/recurring/recurring_model.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late RecurringRepo repo;
  var now = DateTime(2026, 11, 30, 10);

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    now = DateTime(2026, 11, 30, 10);
    db = testDb(clock: () => now);
    repo = RecurringRepo(db);
  });
  tearDown(() => db.close());

  final category = seedId('cat-exp-0');

  RuleDraft draft({
    String name = 'Kira',
    int amount = 900000,
    bool variable = false,
    bool auto = true,
    int day = 30,
    String endKind = 'never',
    int? remaining,
    DateTime? endDate,
    PaymentRef? payment,
    bool remind = false,
  }) => RuleDraft(
    kind: 'expense',
    name: name,
    amountKurus: amount,
    isVariable: variable,
    schedule: Schedule(
      frequency: Frequency.monthly,
      dayOfMonth: day,
      startDate: DateTime(2026, 11, 30),
    ),
    endKind: endKind,
    endDate: endDate,
    remaining: remaining,
    autoPost: auto,
    remind: remind,
    payment: payment ?? PaymentRef(PaymentKind.account, cashAccountId),
    categoryId: category,
  );

  Future<List<Movement>> rows() async {
    final all = await db.select(db.movements).get();
    return all..sort((a, b) => a.date.compareTo(b.date));
  }

  Future<List<Movement>> live() async =>
      (await rows()).where((m) => m.deletedAt == null).toList();

  Future<RecurringRule> rule(String id) =>
      (db.select(db.recurringRules)..where((r) => r.id.equals(id))).getSingle();

  test('adding on the rule day writes it at once', () async {
    final id = await repo.add(draft());
    final m = (await rows()).single;
    expect(m.ruleId, id);
    expect(m.ruleDate, DateTime(2026, 11, 30));
    expect(m.date, DateTime(2026, 11, 30));
    expect(m.status, 'posted');
    expect(m.note, 'Kira');
    expect(m.amountKurus, 900000);
    expect(m.accountId, cashAccountId);
    expect(m.categoryId, category);
  });

  test('a day still to come writes nothing yet', () async {
    await repo.add(draft(day: 5));
    expect(await rows(), isEmpty);
  });

  test('variable or manual records wait and are not counted', () async {
    await repo.add(draft(variable: true));
    await repo.add(draft(name: 'Temizlik', auto: false));
    final all = await rows();
    expect(all.map((m) => m.status), ['pending', 'pending']);
    expect(all.where((m) => isShown(m, now)), isEmpty);
    expect(await repo.watchPending().first, hasLength(2));
  });

  test('every missed date is written once', () async {
    final id = await repo.add(draft());
    now = DateTime(2027, 4, 30, 9);
    expect(await repo.generate(now), 5);
    expect(await repo.generate(now), 0);
    expect((await rows()).map((m) => m.date), [
      DateTime(2026, 11, 30),
      DateTime(2026, 12, 30),
      DateTime(2027, 1, 30),
      DateTime(2027, 2, 28),
      DateTime(2027, 3, 30),
      DateTime(2027, 4, 30),
    ]);
    expect(await repo.watchWritten().first, {id: 6});
  });

  test('a count of records ends the rule', () async {
    await repo.add(draft(endKind: 'count', remaining: 2));
    now = DateTime(2027, 4, 30, 9);
    await repo.generate(now);
    expect(await rows(), hasLength(2));
  });

  test('the reminder is stored, changed and restored', () async {
    final id = await repo.add(draft(remind: true));
    final before = await rule(id);
    expect(before.remind, isTrue);
    await repo.update(id, draft());
    expect((await rule(id)).remind, isFalse);
    await repo.restore(before);
    expect((await rule(id)).remind, isTrue);
  });

  test('editing changes later dates only', () async {
    final id = await repo.add(draft());
    await repo.update(id, draft(amount: 1000000));
    expect((await rows()).single.amountKurus, 900000);
    now = DateTime(2026, 12, 30, 9);
    await repo.generate(now);
    expect((await rows()).map((m) => m.amountKurus), [900000, 1000000]);
  });

  test('an edit shows the remaining count', () async {
    final id = await repo.add(draft(endKind: 'count', remaining: 3));
    await repo.update(id, draft(endKind: 'count', remaining: 3));
    expect((await rule(id)).endCount, 4);
  });

  test('the paused period stays empty', () async {
    final id = await repo.add(draft());
    await repo.pause(id);
    now = DateTime(2027, 2, 15, 9);
    expect(await repo.generate(now), 0);
    await repo.resume(id);
    now = DateTime(2027, 2, 28, 9);
    await repo.generate(now);
    expect((await rows()).map((m) => m.date), [
      DateTime(2026, 11, 30),
      DateTime(2027, 2, 28),
    ]);
  });

  test('an archived payment writes nothing and is not made up later', () async {
    final accounts = AccountsRepo(db);
    final bank = await accounts.add(
      name: 'Banka',
      bankName: 'B',
      balanceKurus: 0,
    );
    await repo.add(
      draft(day: 5, payment: PaymentRef(PaymentKind.account, bank)),
    );
    final snapshot = await (db.select(
      db.accounts,
    )..where((a) => a.id.equals(bank))).getSingle();
    await accounts.archive(bank);
    now = DateTime(2027, 1, 20, 9);
    expect(await repo.generate(now), 0);
    await accounts.restore(snapshot);
    expect(await repo.generate(now), 0);
    now = DateTime(2027, 2, 5, 9);
    expect(await repo.generate(now), 1);
  });

  test('deleting keeps written records and drops pending ones', () async {
    final posted = await repo.add(draft());
    final waiting = await repo.add(draft(name: 'Elektrik', variable: true));
    await repo.delete(posted);
    final removal = await repo.delete(waiting);
    expect((await live()).map((m) => m.note), ['Kira']);
    expect(await repo.watchRules().first, isEmpty);
    await repo.undoDelete(removal);
    expect((await live()).map((m) => m.note), ['Kira', 'Elektrik']);
    expect(await repo.watchRules().first, hasLength(1));
  });

  test('undoing an add removes its records', () async {
    final id = await repo.add(draft());
    await repo.undoAdd(id);
    expect(await live(), isEmpty);
    expect(await repo.watchRules().first, isEmpty);
  });

  test('approve, skip and back to pending', () async {
    await repo.add(draft(variable: true));
    final m = (await rows()).single;
    await repo.approve(m.id, 64000);
    var row = (await rows()).single;
    expect((row.status, row.amountKurus), ('posted', 64000));
    expect(row.date, DateTime(2026, 11, 30));
    await repo.reopen(m.id, m.amountKurus);
    await repo.skip(m.id);
    row = (await rows()).single;
    expect((row.status, row.amountKurus), ('skipped', 900000));
    // A second answer changes nothing.
    await repo.approve(m.id, 1);
    expect((await rows()).single.status, 'skipped');
  });

  test('editing a written record keeps one linked row', () async {
    final id = await repo.add(draft());
    final moves = MovesRepo(db);
    final old = MoveRef((await rows()).single.id);
    final edit = await moves.replace(
      old,
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 950000,
        date: DateTime(2026, 11, 30),
        categoryId: category,
        payment: PaymentRef(PaymentKind.account, cashAccountId),
      ),
    );
    expect(edit.current, old);
    expect(await rows(), hasLength(1));
    final edited = (await live()).single;
    expect(
      (edited.id, edited.ruleId, edited.amountKurus),
      (old.id, id, 950000),
    );
    now = DateTime(2026, 11, 30, 23);
    expect(await repo.generate(now), 0);
    await moves.undoReplace(edit);
    final back = (await live()).single;
    expect((back.id, back.ruleId, back.amountKurus), (old.id, id, 900000));
    expect(await repo.generate(now), 0);
  });

  test('deleting a written record does not bring it back', () async {
    await repo.add(draft());
    await MovesRepo(db).remove(MoveRef((await rows()).single.id));
    expect(await repo.generate(now), 0);
    expect(await live(), isEmpty);
  });

  test('a new day writes what fell due', () async {
    await repo.add(draft(day: 1));
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    container.listen(generationProvider, (_, _) {});
    expect(await container.read(generationProvider.future), 0);
    now = DateTime(2026, 12, 1, 0, 1);
    container.invalidate(todayProvider);
    await Future<void>.delayed(Duration.zero);
    expect(await container.read(generationProvider.future), 1);
  });

  test('undoing a resume takes back what it wrote', () async {
    final id = await repo.add(draft(day: 15));
    await repo.pause(id);
    final paused = await rule(id);
    now = DateTime(2026, 12, 15, 9);
    final added = await repo.resume(id);
    expect(added, hasLength(1));
    await repo.restore(paused, remove: added);
    expect(await live(), isEmpty);
    expect((await rule(id)).pausedAt, isNotNull);
    // Resuming again writes it again.
    expect(await repo.resume(id), hasLength(1));
    expect(await live(), hasLength(1));
  });

  test('saving a finished counted rule writes nothing more', () async {
    final id = await repo.add(draft(endKind: 'count', remaining: 1));
    await repo.update(id, draft(endKind: 'count', remaining: 0));
    now = DateTime(2027, 1, 30, 9);
    await repo.generate(now);
    expect(await rows(), hasLength(1));
  });

  group('a changed day', () {
    Future<List<DateTime>> dates() async => [
      for (final m in await live()) m.date,
    ];

    test('does not write the month twice', () async {
      now = DateTime(2026, 12, 1, 10);
      final id = await repo.add(draft(day: 1));
      now = DateTime(2026, 12, 10, 10);
      await repo.update(id, draft(day: 25));
      expect(
        nextDates(await rule(id), today: now, written: 1, count: 1).single,
        DateTime(2027, 1, 25),
      );
      now = DateTime(2027, 1, 26, 10);
      await repo.generate(now);
      expect(await dates(), [DateTime(2026, 12), DateTime(2027, 1, 25)]);
    });

    test('still writes this month when its record was deleted', () async {
      now = DateTime(2026, 12, 1, 10);
      final id = await repo.add(draft(day: 1));
      await MovesRepo(db).remove(MoveRef((await live()).single.id));
      await repo.update(id, draft(day: 25));
      now = DateTime(2026, 12, 26, 10);
      await repo.generate(now);
      expect(await dates(), [DateTime(2026, 12, 25)]);
    });

    test('undone, leaves a weekly rule its weeks', () async {
      now = DateTime(2026, 12, 1, 10); // Tuesday
      final weekly = RuleDraft(
        kind: 'expense',
        name: 'Temizlik',
        amountKurus: 100,
        isVariable: false,
        schedule: Schedule(
          frequency: Frequency.weekly,
          weekday: 2,
          startDate: now,
        ),
        autoPost: true,
        payment: PaymentRef(PaymentKind.account, cashAccountId),
        categoryId: category,
      );
      final id = await repo.add(weekly);
      final before = await rule(id);
      await repo.update(id, draft(day: 25));
      await repo.restore(before);
      now = DateTime(2026, 12, 8, 10);
      await repo.generate(now);
      expect(await dates(), [DateTime(2026, 12), DateTime(2026, 12, 8)]);
    });

    test('back to weekly in the same month, writes the weeks left', () async {
      now = DateTime(2026, 12, 1, 10);
      final id = await repo.add(draft(day: 1));
      await repo.update(id, draft(day: 25));
      await repo.update(
        id,
        RuleDraft(
          kind: 'expense',
          name: 'Kira',
          amountKurus: 100,
          isVariable: false,
          schedule: Schedule(
            frequency: Frequency.weekly,
            weekday: 2,
            startDate: now,
          ),
          autoPost: true,
          payment: PaymentRef(PaymentKind.account, cashAccountId),
          categoryId: category,
        ),
      );
      now = DateTime(2026, 12, 8, 10);
      await repo.generate(now);
      expect(await dates(), [DateTime(2026, 12), DateTime(2026, 12, 8)]);
    });
  });

  group('a rule changed before the app wrote what was due', () {
    late String id;

    /// A rent on the 5th, made in November; the app is next opened on 10
    /// December, and the user is faster than the generation.
    Future<void> rent({
      String endKind = 'never',
      int? remaining,
      bool auto = true,
    }) async {
      id = await repo.add(
        draft(day: 5, endKind: endKind, remaining: remaining, auto: auto),
      );
      now = DateTime(2026, 12, 10, 9);
    }

    Future<List<(DateTime, int)>> ledger() async => [
      for (final m in await live()) (m.date, m.amountKurus),
    ];
    final dec5 = (DateTime(2026, 12, 5), 900000);

    test('edited: it is written as it was due, and stays on undo', () async {
      await rent();
      final before = await rule(id);
      final added = await repo.update(id, draft(day: 5, amount: 1000000));
      expect(await ledger(), [dec5]);
      expect((await live()).single.generated, isTrue);
      // Undoing the edit takes away what is returned here.
      expect(added, isEmpty);
      await repo.restore(before, remove: added);
      expect(await ledger(), [dec5]);
      expect(await repo.generate(now), 0);
      now = DateTime(2027, 1, 5, 9);
      await repo.generate(now);
      expect(await ledger(), [dec5, (DateTime(2027, 1, 5), 900000)]);
    });

    test('moved to today: December has its rent already', () async {
      await rent();
      expect(await repo.update(id, draft(day: 10)), isEmpty);
      expect(await ledger(), [dec5]);
    });

    test('due today too: that one follows the edit, and its undo', () async {
      final weekly = RuleDraft(
        kind: 'expense',
        name: 'Temizlik',
        amountKurus: 100,
        isVariable: false,
        schedule: Schedule(
          frequency: Frequency.weekly,
          weekday: DateTime.thursday,
          startDate: now,
        ),
        endKind: 'count',
        remaining: 4,
        autoPost: true,
        payment: PaymentRef(PaymentKind.account, cashAccountId),
        categoryId: category,
      );
      id = await repo.add(weekly);
      now = DateTime(2026, 12, 10, 9);
      final before = await rule(id);
      final added = await repo.update(
        id,
        RuleDraft(
          kind: weekly.kind,
          name: weekly.name,
          amountKurus: 200,
          isVariable: false,
          schedule: weekly.schedule,
          endKind: 'count',
          remaining: 4,
          autoPost: true,
          payment: weekly.payment,
          categoryId: category,
        ),
      );
      final dec3 = (DateTime(2026, 12, 3), 100);
      expect(await ledger(), [dec3, (DateTime(2026, 12, 10), 200)]);
      expect(added, hasLength(1));

      await repo.restore(before, remove: added);
      expect(await ledger(), [dec3]);
      // Opened again only when the count has long run out.
      now = DateTime(2027, 2, 1, 9);
      await repo.generate(now);
      expect(await ledger(), [
        dec3,
        (DateTime(2026, 12, 10), 100),
        (DateTime(2026, 12, 17), 100),
        (DateTime(2026, 12, 24), 100),
      ]);
    });

    test('due today, moved away and undone: it is still written', () async {
      await rent();
      await repo.generate(now);
      now = DateTime(2027, 1, 5, 9);
      final before = await rule(id);
      final added = await repo.update(id, draft(day: 20));
      expect(added, isEmpty);
      await repo.restore(before, remove: added);
      await repo.generate(now);
      expect(await ledger(), [dec5, (DateTime(2027, 1, 5), 900000)]);
    });

    test('deleted on another device while its form is open', () async {
      await rent();
      // As a pull writes it.
      await (db.update(db.recurringRules)..where((r) => r.id.equals(id))).write(
        RecurringRulesCompanion(deletedAt: Value(DateTime(2026, 12))),
      );
      await repo.update(id, draft(day: 5, amount: 1000000));
      await repo.delete(id);
      expect(await ledger(), isEmpty);
    });

    test('its end counts what the user saw left', () async {
      await rent(endKind: 'count', remaining: 3);
      await repo.update(
        id,
        draft(day: 5, amount: 1000000, endKind: 'count', remaining: 3),
      );
      now = DateTime(2027, 6, 1, 9);
      await repo.generate(now);
      expect(await ledger(), [
        dec5,
        (DateTime(2027, 1, 5), 1000000),
        (DateTime(2027, 2, 5), 1000000),
      ]);
    });

    for (final (day, what) in [(5, 'that date'), (8, 'another in its month')]) {
      test('asked to add $what: no second record', () async {
        await rent();
        final added = await repo.update(
          id,
          draft(day: day, amount: 1000000),
          backfill: DateTime(2026, 12, day),
        );
        expect(added, isEmpty);
        expect(await ledger(), [dec5]);
      });
    }

    test('paused, then resumed: the pause alone stays empty', () async {
      await rent();
      final before = await rule(id);
      await repo.pause(id);
      expect(await ledger(), [dec5]);
      expect(await repo.resume(id), isEmpty);
      expect(await ledger(), [dec5]);
      await repo.pause(id);
      now = DateTime(2027, 1, 10, 9);
      // An edit makes nothing up for a pause either.
      await repo.update(id, draft(day: 5, amount: 1000000));
      await repo.resume(id);
      expect(await ledger(), [dec5]);
      await repo.restore(before);
      expect(await repo.generate(now), 0);
      expect(await ledger(), [dec5]);
    });

    test('deleted: what was due stays, and undo adds nothing', () async {
      await rent();
      final removal = await repo.delete(id);
      expect(await ledger(), [dec5]);
      await repo.undoDelete(removal);
      expect(await repo.generate(now), 0);
      expect(await ledger(), [dec5]);
    });

    test('deleted while it asks first: nothing waits, until undone', () async {
      await rent(auto: false);
      final removal = await repo.delete(id);
      expect(await ledger(), isEmpty);
      await repo.undoDelete(removal);
      expect((await live()).single.status, 'pending');
      expect(await ledger(), [dec5]);
    });
  });

  group('a passed date', () {
    final passed = DateTime(2026, 12, 13);
    setUp(() => now = DateTime(2026, 12, 22, 10));

    test('is written with a new rule', () async {
      final id = await repo.add(draft(day: 13), backfill: passed);
      final m = (await live()).single;
      expect((m.date, m.ruleId, m.ruleDate), (passed, id, passed));
      expect(m.generated, isFalse, reason: 'the user chose the date');
      expect(m.status, 'posted');
      expect(await repo.watchDates().first, {
        id: [(date: passed, live: true)],
      });
      await repo.undoAdd(id);
      expect(await live(), isEmpty);
    });

    test('waits when the rule asks first', () async {
      await repo.add(draft(day: 13, auto: false), backfill: passed);
      expect((await live()).single.status, 'pending');
    });

    test('is one of the count', () async {
      await repo.add(
        draft(day: 13, endKind: 'count', remaining: 2),
        backfill: passed,
      );
      now = DateTime(2027, 6, 1, 10);
      await repo.generate(now);
      expect((await live()).map((m) => m.date), [
        passed,
        DateTime(2027, 1, 13),
      ]);
    });

    test('is written on an edit and undone with it', () async {
      final id = await repo.add(draft(day: 13));
      expect(await live(), isEmpty);
      final before = await rule(id);
      final added = await repo.update(id, draft(day: 13), backfill: passed);
      expect((await live()).single.date, passed);
      expect((await live()).single.generated, isFalse);
      expect(added, [(await live()).single.id]);
      await repo.restore(before, remove: added);
      expect(await live(), isEmpty);
      now = DateTime(2027, 1, 13, 10);
      await repo.generate(now);
      expect((await live()).single.date, DateTime(2027, 1, 13));
    });

    test('is one of the count on an edit', () async {
      final id = await repo.add(draft(day: 13, endKind: 'count', remaining: 2));
      await repo.update(
        id,
        draft(day: 13, endKind: 'count', remaining: 2),
        backfill: passed,
      );
      now = DateTime(2027, 6, 1, 10);
      await repo.generate(now);
      expect(await live(), hasLength(2));
    });

    test('already written is left alone', () async {
      final id = await repo.add(draft(day: 13), backfill: passed);
      expect(await repo.update(id, draft(day: 13), backfill: passed), isEmpty);
      expect(await live(), hasLength(1));
    });
  });

  test('two databases write the same id for a date', () async {
    final a = testDb(clock: () => now);
    final b = testDb(clock: () => now);
    addTearDown(a.close);
    addTearDown(b.close);

    final date = DateTime(2026, 11, 30);
    final companion = RecurringRulesCompanion.insert(
      id: const Value('r1'),
      kind: 'expense',
      name: 'Kira',
      amountKurus: 900000,
      isVariable: false,
      frequency: 'monthly',
      dayOfMonth: const Value(30),
      startDate: date,
      endKind: 'never',
      autoPost: true,
      remind: false,
      accountId: Value(cashAccountId),
      categoryId: category,
      createdAt: now,
      updatedAt: now,
    );
    await a.into(a.recurringRules).insert(companion);
    await b.into(b.recurringRules).insert(companion);

    expect(await RecurringRepo(a).generate(now), 1);
    expect(await RecurringRepo(b).generate(now), 1);

    final ma = (await a.select(a.movements).get()).single;
    final mb = (await b.select(b.movements).get()).single;
    expect(ma.id, mb.id);
    expect(ma.id, ruleRecordId('r1', date));
  });

  test('resume, undo, resume again writes the date once', () async {
    final id = await repo.add(draft(day: 15));
    await repo.pause(id);
    final paused = await rule(id);

    now = DateTime(2026, 12, 15, 9);
    final first = await repo.resume(id);
    expect(first, [ruleRecordId(id, DateTime(2026, 12, 15))]);
    expect((await live()).single.generated, isTrue);

    now = DateTime(2026, 12, 15, 9, 5);
    await repo.restore(paused, remove: first);

    final secondClock = DateTime(2026, 12, 15, 10, 30);
    now = secondClock;
    final second = await repo.resume(id);

    expect(second, first);
    final all = await rows();
    expect(all, hasLength(1));
    final liveRows = await live();
    expect(liveRows, hasLength(1));
    final m = liveRows.single;
    expect(m.id, first.single);
    expect(m.ruleId, id);
    expect(m.ruleDate, DateTime(2026, 12, 15));
    expect(m.deletedAt, isNull);
    expect(m.createdAt, secondClock);
    expect(m.updatedAt, secondClock);
    expect(m.generated, isFalse, reason: 'written again after an undo');
  });

  test('a live record under the derived id is never overwritten', () async {
    final id = await repo.add(draft(day: 15));
    await repo.pause(id);
    final paused = await rule(id);
    now = DateTime(2026, 12, 15, 9);
    final first = await repo.resume(id);
    final ref = MoveRef(first.single);
    await repo.restore(paused, remove: first);
    // Brought back by itself, without its rule.
    await MovesRepo(db).restore(ref);
    final kept = (await live()).single;

    expect(await repo.resume(id), isEmpty);
    expect(await live(), [kept]);
  });

  test('a date written with a random id is not written again', () async {
    final id = await repo.add(draft(day: 15));
    final date = DateTime(2026, 12, 15);
    now = DateTime(2026, 12, 15, 9);
    await db
        .into(db.movements)
        .insert(
          MovementsCompanion.insert(
            id: const Value('old-1'),
            kind: 'expense',
            amountKurus: 900000,
            date: date,
            note: const Value('Kira'),
            categoryId: Value(category),
            accountId: Value(cashAccountId),
            ruleId: Value(id),
            ruleDate: Value(date),
            createdAt: db.now(),
            updatedAt: db.now(),
          ),
        );

    expect(await repo.generate(now), 0);
    expect((await rows()).single.id, 'old-1');
  });
}
