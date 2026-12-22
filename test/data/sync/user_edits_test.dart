import 'package:drift/drift.dart' show DataClass, TableInfo;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/domain/recurrence.dart';

import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';

typedef Undo = Future<void> Function();

/// A kind of record with a form. What the tests change is one amount of it.
class Form {
  const Form(
    this.name, {
    required this.add,
    required this.save,
    this.remove,
    required this.column,
  });

  final String name;

  /// Adds one with the amount 100 and returns its id.
  final Future<String> Function(Device on) add;

  /// What saving the form does, and its undo if it offers one.
  final Future<Undo?> Function(Device on, List<DataClass> opened, int amount)
  save;

  final Future<void> Function(Device on, String id)? remove;

  /// Where the amount is, in the record of [name].
  final String column;
}

void main() {
  late DateTime time;
  late FakeSyncServer server;
  late Device phone, web;

  setUp(() async {
    time = DateTime(2026, 11, 30, 10);
    server = FakeSyncServer(clock: () => time);
    [phone, web] = await linkedDevices(server, 2);
  });

  final market = seedId('cat-exp-0');
  final cash = PaymentRef(PaymentKind.account, cashAccountId);

  void pass([Duration by = const Duration(minutes: 1)]) {
    time = time.add(by);
    for (final device in [phone, web]) {
      device.now = device.now.add(by);
    }
  }

  EntryDraft expense(int amount, {int parts = 1, String? card}) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: DateTime(2026, 11, 30),
    categoryId: market,
    payment: card == null ? cash : PaymentRef(PaymentKind.card, card),
    installments: parts,
  );

  Future<String> card(Device on) => on.cards.add(
    name: 'Bonus',
    bankName: 'Banka',
    theme: 0,
    limitKurus: 100,
    debtKurus: 0,
    statementDay: 5,
    dueDay: 15,
  );

  RuleDraft rent(int amount, {int day = 5}) => RuleDraft(
    kind: 'expense',
    name: 'Kira',
    amountKurus: amount,
    isVariable: false,
    schedule: Schedule(
      frequency: Frequency.monthly,
      dayOfMonth: day,
      startDate: DateTime(2026, 11, 30),
    ),
    autoPost: true,
    payment: cash,
    categoryId: market,
  );

  LoanDraft loan(int amount) => LoanDraft(
    name: 'Taşıt',
    installmentKurus: amount,
    totalCount: 12,
    paidCount: 0,
    paymentDay: 5,
    payment: cash,
  );

  WishDraft wish(int amount) =>
      WishDraft(name: 'Kulaklık', priceKurus: amount, need: true, isGoal: true);

  final forms = [
    Form(
      'movements',
      column: 'amount_kurus',
      add: (on) async => (await on.moves.add(expense(100))).id,
      save: (on, opened, amount) async {
        final ref = MoveRef((opened.single as Movement).id);
        final edit = await on.moves.replace(ref, expense(amount));
        return () => on.moves.undoReplace(edit);
      },
      remove: (on, id) => on.moves.remove(MoveRef(id)),
    ),
    Form(
      'installment_purchases',
      column: 'total_kurus',
      add: (on) async =>
          (await on.moves.add(expense(100, parts: 3, card: await card(on)))).id,
      save: (on, opened, amount) async {
        final row = opened.single as InstallmentPurchase;
        final edit = await on.moves.replace(
          PurchaseRef(row.id),
          expense(amount, parts: 4, card: row.cardId),
        );
        return () => on.moves.undoReplace(edit);
      },
      remove: (on, id) => on.moves.remove(PurchaseRef(id)),
    ),
    Form(
      'categories',
      column: 'monthly_limit_kurus',
      add: (on) => on.categories.add(
        kind: 'expense',
        name: 'Kitap',
        icon: 'book',
        keywords: const ['roman'],
        monthlyLimitKurus: 100,
      ),
      save: (on, opened, amount) async {
        final row = opened.single as Category;
        await on.categories.update(
          row.id,
          name: row.name,
          icon: row.icon,
          keywords: row.keywords,
          monthlyLimitKurus: amount,
        );
        return () => on.categories.restore(row);
      },
      remove: (on, id) => on.categories.delete(id),
    ),
    Form(
      'accounts',
      column: 'overdraft_limit_kurus',
      add: (on) => on.accounts.add(
        name: 'Maaş',
        balanceKurus: 0,
        overdraftLimitKurus: 100,
      ),
      save: (on, opened, amount) async {
        final row = opened.single as Account;
        await on.accounts.update(
          row.id,
          name: row.name,
          overdraftLimitKurus: amount,
        );
        return () => on.accounts.restore(row);
      },
      remove: (on, id) => on.accounts.remove(id),
    ),
    Form(
      'cards',
      column: 'limit_kurus',
      add: card,
      save: (on, opened, amount) async {
        final row = opened.single as CardRow;
        await on.cards.update(
          row.id,
          name: row.name,
          bankName: row.bankName,
          theme: row.theme,
          limitKurus: amount,
          statementDay: row.statementDay,
          dueDay: row.dueDay,
        );
        return () => on.cards.restore(row);
      },
      remove: (on, id) => on.cards.remove(id),
    ),
    Form(
      'recurring_rules',
      column: 'amount_kurus',
      add: (on) => on.rules.add(rent(100)),
      save: (on, opened, amount) async {
        final row = opened.single as RecurringRule;
        final wrote = await on.rules.update(row.id, rent(amount));
        return () => on.rules.restore(row, remove: wrote);
      },
      remove: (on, id) => on.rules.delete(id),
    ),
    Form(
      'loans',
      column: 'installment_kurus',
      add: (on) => on.debts.addLoan(loan(100)),
      save: (on, opened, amount) async {
        final [row as Loan, rule as RecurringRule] = opened;
        final wrote = await on.debts.updateLoan(row.id, loan(amount));
        return () => on.debts.restoreLoan(row, rule, remove: wrote);
      },
      remove: (on, id) => on.debts.removeLoan(id),
    ),
    Form(
      'personal_debts',
      column: 'total_kurus',
      add: (on) => on.debts.addDebt(personName: 'Ali', totalKurus: 100),
      save: (on, opened, amount) async {
        final row = opened.single as PersonalDebt;
        await on.debts.updateDebt(
          row.id,
          personName: row.personName,
          totalKurus: amount,
        );
        return () => on.debts.restoreDebt(row);
      },
      remove: (on, id) => on.debts.removeDebt(id),
    ),
    Form(
      'savings_goals',
      column: 'target_kurus',
      add: (on) => on.savings.addGoal(name: 'Tatil', targetKurus: 100),
      save: (on, opened, amount) async {
        final row = opened.single as SavingsGoal;
        await on.savings.updateGoal(
          row.id,
          name: row.name,
          targetKurus: amount,
        );
        return null;
      },
      remove: (on, id) => on.savings.deleteGoal(id),
    ),
    Form(
      'wish_items',
      column: 'price_kurus',
      add: (on) => on.savings.addItem(wish(100)),
      save: (on, opened, amount) async {
        await on.savings.updateItem(
          (opened.single as WishItem).id,
          wish(amount),
        );
        return null;
      },
      remove: (on, id) => on.savings.deleteItem(id),
    ),
  ];

  Future<DataClass> row(Device on, String kind, String id) async {
    final TableInfo table = on.db.dataTables.firstWhere(
      (t) => t.actualTableName == kind,
    );
    final stored = await on.db
        .customSelect("SELECT * FROM $kind WHERE id = '$id'")
        .getSingle();
    return await table.map(stored.data) as DataClass;
  }

  /// The rows the form of [id] opens with.
  Future<List<DataClass>> open(Device on, Form form, String id) async => [
    await row(on, form.name, id),
    if (form.name == 'loans')
      await (on.db.select(
        on.db.recurringRules,
      )..where((r) => r.loanId.equals(id))).getSingle(),
  ];

  /// The amount, or null when the record is deleted.
  Future<Object?> amount(Device on, Form form, String id) async {
    final stored = await on.db
        .customSelect("SELECT * FROM ${form.name} WHERE id = '$id'")
        .getSingle();
    return stored.data['deleted_at'] == null ? stored.data[form.column] : null;
  }

  Future<List<OverwrittenVersion>> listed() => phone.session.overwritten();

  /// The amounts of the versions listed for [form], null for a deleted one.
  Future<List<Object?>> lost(Form form) async => [
    for (final v in await listed())
      if (v.kind == form.name)
        v.data['deleted_at'] == null ? v.data[form.column] : null,
  ];

  /// [device] saves the form it had opened with [opened].
  Future<Undo?> save(
    Device device,
    Form form,
    List<DataClass> opened,
    int amount,
  ) => device.edits.over(opened, () => form.save(device, opened, amount));

  /// [web] changes the amount of a record it sees as it is, and both know.
  Future<void> changeOnWeb(Form form, String id, int amount) async {
    pass();
    await save(web, form, await open(web, form, id), amount);
    await settle([web, phone]);
    expect(await listed(), isEmpty);
    pass();
  }

  for (final form in forms) {
    group('${form.name}:', () {
      late String id;
      late List<DataClass> opened;

      setUp(() async {
        id = await form.add(phone);
        await settle([phone, web]);
        pass();
        opened = await open(phone, form, id);
      });

      test('a form open during a pull wins, and what came is listed', () async {
        await changeOnWeb(form, id, 120);
        expect(await amount(phone, form, id), 120);

        await save(phone, form, opened, 110);
        await settle([phone, web]);

        expect(await amount(web, form, id), 110);
        expect(await lost(form), [120]);
      });

      test('a form nothing came for lists nothing', () async {
        await changeOnWeb(form, id, 120);
        opened = await open(phone, form, id);

        await save(phone, form, opened, 110);
        await settle([phone, web]);

        expect(await amount(web, form, id), 110);
        expect(await listed(), isEmpty);
      });

      for (final sent in [false, true]) {
        test('over a change made here since, ${sent ? '' : 'not '}sent, '
            'nothing is listed', () async {
          await save(phone, form, await open(phone, form, id), 120);
          if (sent) await settle([phone, web]);
          pass();

          await save(phone, form, opened, 110);
          await settle([phone, web]);

          expect(await amount(web, form, id), 110);
          expect(await listed(), isEmpty);
        });
      }

      test(
        'deleted elsewhere: the edit is kept, the deletion listed',
        () async {
          await form.remove!(web, id);
          await settle([web, phone]);
          expect(await amount(phone, form, id), isNull);
          pass();

          await save(phone, form, opened, 110);
          await settle([phone, web]);

          expect(await amount(web, form, id), 110);
          expect(await lost(form), [null]);
        },
      );

      test('an undo over what came since lists it', () async {
        final undo = await save(phone, form, opened, 110);
        // Goals and wish items offer none.
        if (undo == null) return;
        final then = phone.edits.mark();
        await settle([phone, web]);
        await changeOnWeb(form, id, 120);

        // As in a second tab, whose undo no pull takes away.
        await phone.edits.since(then, undo);
        await settle([phone, web]);

        expect(await amount(web, form, id), 100);
        expect(await lost(form), [120]);
      });

      test('an undo with nothing in between lists nothing', () async {
        await changeOnWeb(form, id, 120);
        opened = await open(phone, form, id);
        final undo = await save(phone, form, opened, 110);
        if (undo == null) return;
        final then = phone.edits.mark();
        await settle([phone, web]);
        pass();

        await phone.edits.since(then, undo);
        await settle([phone, web]);

        expect(await amount(web, form, id), 120);
        expect(await listed(), isEmpty);
      });
    });
  }

  final movement = forms.first;

  test(
    'a purchase that was deleted comes back with its installments',
    () async {
      final form = forms[1];
      final id = await form.add(phone);
      await settle([phone, web]);
      final opened = await open(phone, form, id);
      pass();
      await web.moves.remove(PurchaseRef(id));
      await settle([web, phone]);
      pass();

      await save(phone, form, opened, 400);
      await settle([phone, web]);

      final parts = await (web.db.select(
        web.db.movements,
      )..where((m) => m.purchaseId.equals(id))).get();
      expect(
        [for (final m in parts) (m.amountKurus, m.deletedAt)],
        [for (var i = 0; i < 4; i++) (100, null)],
      );
    },
  );

  test('a form that is no reason to bring a record back leaves it', () async {
    final id = await movement.add(phone);
    await settle([phone, web]);
    final opened = await open(phone, movement, id);
    pass();
    await web.moves.remove(MoveRef(id));
    await settle([web, phone]);
    pass();

    await phone.edits.over(
      opened,
      () => phone.moves.remove(MoveRef(id)),
      revive: false,
    );
    await settle([phone, web]);

    expect(await amount(web, movement, id), isNull);
    expect(await listed(), isEmpty);
  });

  test('a category deleted elsewhere whose name is taken by now: refused, or '
      'saved under another', () async {
    final form = forms[2];
    final id = await form.add(phone);
    await settle([phone, web]);
    final row = (await open(phone, form, id)).single as Category;
    pass();
    await web.categories.delete(id);
    await form.add(web);
    await settle([web, phone]);
    pass();

    await expectLater(
      save(phone, form, [row], 110),
      throwsA(isA<DuplicateCategoryName>()),
    );
    expect(await amount(phone, form, id), isNull);

    await phone.edits.over(
      [row],
      () => phone.categories.update(
        id,
        name: 'Roman',
        icon: row.icon,
        keywords: row.keywords,
        monthlyLimitKurus: 110,
      ),
    );
    await settle([phone, web]);
    expect(await amount(web, form, id), 110);
  });

  test('a record the engine is just sending: nothing is lost', () async {
    final id = await movement.add(phone);
    await settle([phone, web]);
    final opened = await open(phone, movement, id);
    await changeOnWeb(movement, id, 120);
    // Made in another tab, by someone who saw the 120.
    await save(phone, movement, await open(phone, movement, id), 130);
    var saved = false;
    server.after = (call) async {
      if (call != 'push' || saved) return;
      saved = true;
      pass();
      await save(phone, movement, opened, 110);
    };

    await settle([phone, web]);

    expect(saved, isTrue);
    expect(await amount(web, movement, id), 110);
    expect(await listed(), isEmpty);
  });

  test('a form saved twice before it is sent still lists what came', () async {
    final id = await movement.add(phone);
    await settle([phone, web]);
    final opened = await open(phone, movement, id);
    await changeOnWeb(movement, id, 120);

    await save(phone, movement, opened, 110);
    pass();
    await save(phone, movement, await open(phone, movement, id), 115);
    await settle([phone, web]);

    expect(await amount(web, movement, id), 115);
    expect(await lost(movement), [120]);
  });

  test('the reply to the push is lost: listed once', () async {
    final id = await movement.add(phone);
    await settle([phone, web]);
    final opened = await open(phone, movement, id);
    await changeOnWeb(movement, id, 120);
    await save(phone, movement, opened, 110);
    var lostReply = false;
    server.after = (call) async {
      if (call != 'push' || lostReply) return;
      lostReply = true;
      throw const SyncOffline();
    };
    await expectLater(phone.engine.run(), throwsA(isA<SyncOffline>()));

    await settle([phone, web]);

    expect(await amount(web, movement, id), 110);
    expect(await lost(movement), [120]);
  });

  test('a rule that was only looked at is the one the form knows', () async {
    final form = forms[5];
    final id = await form.add(phone);
    await settle([phone, web]);
    await changeOnWeb(form, id, 120);
    final opened = await open(phone, form, id);
    pass(const Duration(days: 1));
    // Moves `generated_through`, and with it the row's time.
    await phone.rules.generate(phone.now);
    expect(await open(phone, form, id), isNot(opened));

    await save(phone, form, opened, 110);
    await settle([phone, web]);

    expect(await amount(web, form, id), 110);
    expect(await listed(), isEmpty);
  });

  test(
    'a rule confirmed nothing: a record it wrote, edited elsewhere',
    () async {
      await phone.rules.add(rent(100, day: 30));
      await settle([phone, web]);
      final id = (await phone.db.select(phone.db.movements).get()).single.id;
      final opened = await open(phone, movement, id);
      await changeOnWeb(movement, id, 120);

      await save(phone, movement, opened, 110);
      await settle([phone, web]);

      expect(await amount(web, movement, id), 110);
      expect(await lost(movement), [120]);
    },
  );

  test(
    'the undo of a new record that was edited elsewhere lists the edit',
    () async {
      final id = await movement.add(phone);
      final then = phone.edits.mark();
      await settle([phone, web]);
      await changeOnWeb(movement, id, 120);

      await phone.edits.since(then, () => phone.moves.remove(MoveRef(id)));
      await settle([phone, web]);

      expect(await amount(web, movement, id), isNull);
      expect(await lost(movement), [120]);
    },
  );

  test('a category brought back lists none of its records', () async {
    final id = await forms[2].add(web);
    await web.moves.add(
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 100,
        date: DateTime(2026, 11, 30),
        categoryId: id,
        payment: cash,
      ),
    );
    await settle([web, phone]);
    pass();

    final removal = await phone.categories.delete(id);
    final then = phone.edits.mark();
    await settle([phone, web]);
    pass();
    await phone.edits.since(then, () => phone.categories.undoDelete(removal));
    await settle([phone, web]);

    final kept = (await web.db.select(web.db.movements).get()).single;
    expect(kept.categoryId, id);
    expect(await listed(), isEmpty);
  });

  test(
    'a statement written elsewhere while its sheet was open is listed',
    () async {
      final id = await card(phone);
      await settle([phone, web]);
      final cut = DateTime(2026, 11, 5);
      for (final (mine, theirs) in [(400, 500), (600, 700)]) {
        final opened = phone.edits.mark();
        pass();
        await web.statements.save(id, cut, theirs);
        await settle([web, phone]);
        pass();

        await phone.edits.since(
          opened,
          () => phone.statements.save(id, cut, mine),
        );
        await settle([phone, web]);

        final row = await (web.db.select(
          web.db.cardStatements,
        )..where((s) => s.id.equals(statementId(id, cut)))).getSingle();
        expect(row.amountKurus, mine);
      }
      expect(
        [for (final v in await listed()) v.data['amount_kurus']],
        [500, 700],
      );
    },
  );

  test('a statement that was there before its sheet opened is not', () async {
    final id = await card(phone);
    await settle([phone, web]);
    final cut = DateTime(2026, 11, 5);
    pass();
    await web.statements.save(id, cut, 500);
    await settle([web, phone]);
    pass();

    final opened = phone.edits.mark();
    pass();
    await phone.edits.since(opened, () => phone.statements.save(id, cut, 400));
    await settle([phone, web]);

    expect(await listed(), isEmpty);
  });

  test('nor what was already changed here, on top of what came', () async {
    final id = await movement.add(phone);
    await settle([phone, web]);
    final opened = await open(phone, movement, id);
    pass();
    await save(web, movement, await open(web, movement, id), 120);
    await settle([web, phone]);
    pass();
    await save(phone, movement, await open(phone, movement, id), 130);
    pass();
    await save(phone, movement, opened, 110);
    await settle([phone, web]);

    expect(await amount(web, movement, id), 110);
    expect(await listed(), isEmpty);
  });

  test('without an account the save is all that happens', () async {
    final alone = Device(server);
    final id = await movement.add(alone);
    final opened = await open(alone, movement, id);
    await alone.moves.remove(MoveRef(id));

    await expectLater(save(alone, movement, opened, 110), throwsStateError);
    await alone.edits.since(
      alone.edits.mark(),
      () => alone.moves.restore(MoveRef(id)),
    );
    await save(alone, movement, opened, 110);

    expect(await amount(alone, movement, id), 110);
    expect(await alone.db.select(alone.db.syncEntries).get(), isEmpty);
  });
}
