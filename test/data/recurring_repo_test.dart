import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/today.dart';
import 'package:melfi/data/db/database.dart';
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
    final added = await moves.replace(
      old,
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 950000,
        date: DateTime(2026, 11, 30),
        categoryId: category,
        payment: PaymentRef(PaymentKind.account, cashAccountId),
      ),
    );
    expect((await live()).single.ruleId, id);
    now = DateTime(2026, 11, 30, 23);
    expect(await repo.generate(now), 0);
    await moves.undoReplace(added, old);
    final back = (await live()).single;
    expect((back.id, back.ruleId), (old.id, id));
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
}
