import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/generated.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/domain/recurrence.dart';

import '../../support/db.dart';

void main() {
  late AppDatabase db;
  late SyncStore store;
  late RecurringRepo rules;
  var now = DateTime(2026, 11, 30, 10);

  setUp(() async {
    now = DateTime(2026, 11, 30, 10);
    db = testDb(clock: () => now);
    store = SyncStore(db);
    rules = RecurringRepo(db);
    await store.link('a');
  });
  tearDown(() => db.close());

  final cash = PaymentRef(PaymentKind.account, cashAccountId);
  final dec1 = DateTime(2026, 12, 1);

  /// A rent on [day] whose records up to [today] were written on this device.
  Future<String> rent({DateTime? today, int day = 1, bool auto = true}) async {
    final id = await rules.add(
      RuleDraft(
        kind: 'expense',
        name: 'Kira',
        amountKurus: 900000,
        isVariable: false,
        schedule: Schedule(
          frequency: Frequency.monthly,
          dayOfMonth: day,
          startDate: now,
        ),
        autoPost: auto,
        payment: cash,
        categoryId: seedId('cat-exp-0'),
      ),
    );
    now = today ?? DateTime(2026, 12, 1, 9);
    await rules.generate(now);
    return id;
  }

  /// The rule as it arrives from another device, which has not looked at it
  /// since November unless [values] say so.
  Future<void> pulled(String id, RecurringRulesCompanion values) =>
      store.applying(
        () =>
            (db.update(db.recurringRules)..where((r) => r.id.equals(id))).write(
              values.generatedThrough.present
                  ? values
                  : values.copyWith(
                      generatedThrough: Value(DateTime(2026, 11, 30)),
                    ),
            ),
      );

  /// As after a push that sent the record of [date].
  Future<void> sent(String ruleId, DateTime date) =>
      (db.update(
        db.syncEntries,
      )..where((e) => e.recordId.equals(ruleRecordId(ruleId, date)))).write(
        const SyncEntriesCompanion(waiting: Value(false), serverNo: Value(1)),
      );

  Future<List<DateTime>> dates(String ruleId) async => [
    for (final m
        in await (db.select(db.movements)
              ..where((m) => m.ruleId.equals(ruleId))
              ..orderBy([(m) => OrderingTerm(expression: m.ruleDate)]))
            .get())
      m.ruleDate!,
  ];

  Future<bool> noted(String ruleId, DateTime date) async =>
      await (db.select(db.syncEntries)
            ..where((e) => e.recordId.equals(ruleRecordId(ruleId, date))))
          .getSingleOrNull() !=
      null;

  /// As after a pull that replaced these rules.
  Future<int> withdraw(Set<String> pulledRules) =>
      withdrawGenerated(db, store, rules: pulledRules);

  /// The rent of 1 December is gone, row and entry.
  Future<void> expectWithdrawn(String id) async {
    expect(await withdraw({id}), 1);
    expect(await dates(id), isEmpty);
    expect(await noted(id, dec1), isFalse);
  }

  test('a record its rule still writes stays', () async {
    final id = await rent();
    await pulled(id, const RecurringRulesCompanion());
    expect(await withdraw({id}), 0);
    expect(await dates(id), [dec1]);
    expect(await noted(id, dec1), isTrue);
  });

  final changes = {
    'amount': const RecurringRulesCompanion(amountKurus: Value(1200000)),
    'name': const RecurringRulesCompanion(name: Value('Ev')),
    'category': RecurringRulesCompanion(categoryId: Value(seedId('cat-exp-1'))),
    'asking first': const RecurringRulesCompanion(autoPost: Value(false)),
  };
  for (final MapEntry(key: name, value: change) in changes.entries) {
    test('written again when the rule has another $name', () async {
      final id = await rent();
      await pulled(id, change);

      expect(await withdraw({id}), 1);
      await rules.generate(now);

      final rule = await (db.select(
        db.recurringRules,
      )..where((r) => r.id.equals(id))).getSingle();
      final record = await db.select(db.movements).getSingle();
      expect(record.ruleDate, dec1);
      expect(
        (record.amountKurus, record.note, record.categoryId, record.status),
        (
          rule.amountKurus,
          rule.name,
          rule.categoryId,
          rule.autoPost ? 'posted' : 'pending',
        ),
      );
      expect(await noted(id, dec1), isTrue);
    });
  }

  test('written again when the rule pays from elsewhere', () async {
    final id = await rent();
    final bank = await AccountsRepo(db).add(name: 'Banka', balanceKurus: 0);
    await pulled(id, RecurringRulesCompanion(accountId: Value(bank)));
    expect(await withdraw({id}), 1);
    await rules.generate(now);
    expect((await db.select(db.movements).getSingle()).accountId, bank);
  });

  test('withdrawn when the other device was done with the date and wrote '
      'nothing', () async {
    final id = await rent();
    // As after a pause and a resume.
    await pulled(id, RecurringRulesCompanion(generatedThrough: Value(dec1)));
    await expectWithdrawn(id);
    await rules.generate(now);
    expect(await dates(id), isEmpty);
  });

  test('stays when a pull brought another rule', () async {
    final id = await rent();
    await pulled(id, RecurringRulesCompanion(generatedThrough: Value(dec1)));
    expect(await withdraw({'another'}), 0);
    expect(await dates(id), [dec1]);
  });

  test('withdrawn once the rule is deleted', () async {
    final id = await rent();
    await pulled(id, RecurringRulesCompanion(deletedAt: Value(now)));
    await expectWithdrawn(id);
  });

  test('withdrawn once the rule was paused before the date', () async {
    final id = await rent();
    await pulled(
      id,
      RecurringRulesCompanion(pausedAt: Value(DateTime(2026, 11, 30, 23))),
    );
    await expectWithdrawn(id);
  });

  test('stays when the rule was paused after the date', () async {
    final id = await rent();
    await pulled(
      id,
      RecurringRulesCompanion(pausedAt: Value(DateTime(2026, 12, 2))),
    );
    expect(await withdraw({id}), 0);
    expect(await dates(id), [dec1]);
  });

  test('withdrawn once the day moved', () async {
    final id = await rent();
    await pulled(id, const RecurringRulesCompanion(dayOfMonth: Value(5)));
    await expectWithdrawn(id);
  });

  test('withdrawn when it lies before the start', () async {
    final id = await rent();
    await pulled(
      id,
      RecurringRulesCompanion(startDate: Value(DateTime(2026, 12, 2))),
    );
    await expectWithdrawn(id);
  });

  test('withdrawn when it lies after the end', () async {
    final id = await rent();
    await pulled(
      id,
      RecurringRulesCompanion(
        endKind: const Value('until'),
        endDate: Value(DateTime(2026, 11, 30)),
      ),
    );
    await expectWithdrawn(id);
  });

  test('withdrawn when the count is used up', () async {
    final id = await rent(today: DateTime(2027, 1, 1, 9));
    await sent(id, dec1);
    await pulled(
      id,
      const RecurringRulesCompanion(
        endKind: Value('count'),
        endCount: Value(1),
      ),
    );
    expect(await withdraw({id}), 1);
    expect(await dates(id), [dec1]);
  });

  test('of two unsent records the count keeps the earlier one', () async {
    final id = await rent(today: DateTime(2027, 1, 1, 9));
    await pulled(
      id,
      const RecurringRulesCompanion(
        endKind: Value('count'),
        endCount: Value(1),
      ),
    );
    expect(await withdraw({id}), 1);
    expect(await dates(id), [dec1]);
  });

  test('withdrawn when its month is already filled', () async {
    final id = await rent();
    // Another device moved the day and wrote December there.
    await pulled(id, const RecurringRulesCompanion(dayOfMonth: Value(5)));
    now = DateTime(2026, 12, 5, 9);
    await store.applying(() async {
      await (db.update(db.recurringRules)..where((r) => r.id.equals(id))).write(
        RecurringRulesCompanion(generatedThrough: Value(DateTime(2026, 12, 4))),
      );
      await rules.generate(now);
    });
    // The 1st is on the schedule again, so only the month speaks against it.
    await pulled(id, const RecurringRulesCompanion(dayOfMonth: Value(1)));
    expect(await dates(id), [dec1, DateTime(2026, 12, 5)]);

    expect(await withdraw({id}), 1);
    expect(await dates(id), [DateTime(2026, 12, 5)]);
    expect(await noted(id, dec1), isFalse);
  });

  // A monthly schedule has one date a month, so of two unsent records one is
  // off it. That one must not fill the month for the other.
  for (final kept in [1, 5]) {
    test(
      'of two unsent records in a month the one on day $kept stays',
      () async {
        final id = await rent();
        // The day moved, and December was written again.
        await pulled(
          id,
          RecurringRulesCompanion(
            dayOfMonth: const Value(5),
            generatedThrough: Value(DateTime(2026, 12, 4)),
          ),
        );
        now = DateTime(2026, 12, 5, 9);
        await rules.generate(now);
        expect(await dates(id), [dec1, DateTime(2026, 12, 5)]);
        await pulled(id, RecurringRulesCompanion(dayOfMonth: Value(kept)));

        expect(await withdraw({id}), 1);
        expect(await dates(id), [DateTime(2026, 12, kept)]);
      },
    );
  }

  test(
    'a record written before the rule was deleted elsewhere stays',
    () async {
      final id = await rent();
      await pulled(
        id,
        RecurringRulesCompanion(deletedAt: Value(DateTime(2026, 12, 10))),
      );
      expect(await withdraw({id}), 0);
      expect(await dates(id), [dec1]);
      expect(await noted(id, dec1), isTrue);
    },
  );

  final own = <String, Future<void> Function(String)>{
    'deleted': (id) async => rules.delete(id),
    'moved': (id) =>
        (db.update(db.recurringRules)..where((r) => r.id.equals(id))).write(
          const RecurringRulesCompanion(dayOfMonth: Value(5)),
        ),
  };
  for (final MapEntry(key: name, value: change) in own.entries) {
    test('a rule $name on this device withdraws nothing', () async {
      final id = await rent();
      now = DateTime(2026, 12, 10, 9);
      await change(id);
      // No pull replaced it, though one may have replaced another rule.
      expect(await withdraw({}), 0);
      expect(await withdraw({'another'}), 0);
      expect(await dates(id), [dec1]);
      expect(await noted(id, dec1), isTrue);
    });
  }

  test('a waiting record of a rule deleted here goes once pulled', () async {
    final id = await rent(auto: false);
    await rules.delete(id);
    expect(await withdraw({}), 0);
    final kept = await db.select(db.movements).getSingle();
    expect(kept.deletedAt, isNotNull);
    expect(await noted(id, dec1), isTrue);
    await expectWithdrawn(id);
  });

  test('a record the user confirmed is never withdrawn', () async {
    final id = await rent(auto: false);
    await rules.approve(ruleRecordId(id, dec1), 950000);
    await pulled(id, RecurringRulesCompanion(deletedAt: Value(now)));
    expect(await withdraw({id}), 0);
    expect(await dates(id), [dec1]);
  });

  test('one that was sent is never withdrawn', () async {
    final id = await rent();
    await sent(id, dec1);
    await pulled(id, RecurringRulesCompanion(deletedAt: Value(now)));
    expect(await withdraw({id}), 0);
    // A sent record changed again waits, with its server number.
    await db
        .update(db.syncEntries)
        .write(const SyncEntriesCompanion(waiting: Value(true)));
    expect(await withdraw({id}), 0);
    expect(await dates(id), [dec1]);
  });

  test('one without an entry stays', () async {
    await store.unlink();
    final id = await rent();
    await pulled(id, RecurringRulesCompanion(deletedAt: Value(now)));
    expect(await withdraw({id}), 0);
    expect(await dates(id), [dec1]);
  });

  test('a skipped installment leaves the count but fills the month', () async {
    now = DateTime(2026, 12, 1, 9);
    final loan = await DebtsRepo(db).addLoan(
      LoanDraft(
        name: 'Araba',
        installmentKurus: 100000,
        totalCount: 1,
        paidCount: 0,
        paymentDay: 1,
        todayCounted: false,
        payment: cash,
      ),
    );
    final rule = await (db.select(
      db.recurringRules,
    )..where((r) => r.loanId.equals(loan))).getSingle();
    expect(await dates(rule.id), [dec1]);
    await sent(rule.id, dec1);
    await store.applying(
      () => (db.update(db.movements)..where((m) => m.ruleId.equals(rule.id)))
          .write(const MovementsCompanion(status: Value('skipped'))),
    );
    // Skipped, so the installment is owed again and written in January.
    now = DateTime(2027, 1, 1, 9);
    await rules.generate(now);
    await pulled(rule.id, const RecurringRulesCompanion());
    expect(await withdraw({rule.id}), 0);
    expect(await dates(rule.id), [dec1, DateTime(2027, 1, 1)]);

    // A second date in the skipped month would be a second installment.
    await pulled(
      rule.id,
      RecurringRulesCompanion(
        dayOfMonth: const Value(5),
        generatedThrough: Value(DateTime(2026, 12, 4)),
      ),
    );
    await (db.delete(
      db.movements,
    )..where((m) => m.ruleDate.equalsValue(DateTime(2027, 1, 1)))).go();
    now = DateTime(2026, 12, 5, 9);
    await rules.generate(now);
    expect(await dates(rule.id), [dec1, DateTime(2026, 12, 5)]);
    await pulled(rule.id, const RecurringRulesCompanion());
    expect(await withdraw({rule.id}), 1);
    expect(await dates(rule.id), [dec1]);
  });
}
