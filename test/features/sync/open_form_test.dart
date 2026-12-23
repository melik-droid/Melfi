import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/domain/savings.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/budget/limit_sheet.dart';
import 'package:melfi/features/categories/category_form.dart';
import 'package:melfi/features/debts/debt_form.dart';
import 'package:melfi/features/debts/debts_model.dart';
import 'package:melfi/features/debts/loan_form.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/ledger/move_detail.dart';
import 'package:melfi/features/payments/statement_sheet.dart';
import 'package:melfi/features/recurring/recurring_model.dart';
import 'package:melfi/features/recurring/rule_form.dart';
import 'package:melfi/features/savings/savings_model.dart';
import 'package:melfi/features/savings/savings_sheets.dart';
import 'package:melfi/features/wallet/account_sheets.dart';
import 'package:melfi/features/wallet/card_sheets.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/account.dart';
import '../../support/devices.dart' hide settle;
import '../../support/fake_sync_server.dart';
import '../../support/sheet.dart';

/// Every form that edits a record, open while a pull changes that record.
void main() {
  late DateTime time;
  late FakeSyncServer server;
  late Device phone, web;

  final market = seedId('cat-exp-0');
  final cash = PaymentRef(PaymentKind.account, cashAccountId);
  final day = DateTime(2026, 11, 30);

  void pass() {
    time = time.add(const Duration(minutes: 1));
    for (final device in [phone, web]) {
      device.now = device.now.add(const Duration(minutes: 1));
    }
  }

  Future<void> sync() async {
    for (final device in [phone, web, phone]) {
      await device.engine.run();
    }
  }

  EntryDraft expense(int amount, {String? note, int parts = 1, String? card}) =>
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: amount,
        date: day,
        note: note,
        categoryId: market,
        payment: card == null ? cash : PaymentRef(PaymentKind.card, card),
        installments: parts,
      );

  Future<String> card() => phone.cards.add(
    name: 'Bonus',
    bankName: 'Banka',
    theme: 0,
    limitKurus: 900000,
    debtKurus: 10000,
    statementDay: 5,
    dueDay: 15,
  );

  Future<String> bank() =>
      phone.accounts.add(name: 'Maaş', balanceKurus: 50000);

  Future<String> category() => phone.categories.add(
    kind: 'expense',
    name: 'Kitap',
    icon: 'book',
    monthlyLimitKurus: 10000,
  );

  Future<String> debt() =>
      phone.debts.addDebt(personName: 'Ali', totalKurus: 10000);

  /// Until the database and the screen have nothing left to do.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(pumpEventQueue);
      await t.pumpAndSettle();
    }
  }

  setUp(() {
    time = DateTime(2026, 11, 30, 10);
    server = FakeSyncServer(clock: () => time);
  });

  /// [sync] with the app on screen. What it watches in the phone's database
  /// goes on only while the test pumps, so the phone's runs do too.
  Future<void> syncAll(WidgetTester t) async {
    for (final device in [phone, web, phone]) {
      if (device == web) {
        await t.runAsync(web.engine.run);
        continue;
      }
      var done = false;
      unawaited(phone.engine.run().then((_) => done = true));
      for (var i = 0; i < 10 && !done; i++) {
        await settle(t);
      }
      expect(done, isTrue);
    }
    await settle(t);
  }

  Future<ProviderContainer> launch(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(phone.db),
          initialPrefsProvider.overrideWithValue(const AppPrefs()),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => ToastHost(child: app!),
          home: Consumer(
            builder: (context, ref, _) {
              // What the screens below the sheet keep alive.
              ref
                ..watch(walletProvider)
                ..watch(lookupProvider)
                ..watch(categoriesProvider)
                ..watch(debtsProvider)
                ..watch(rulesProvider)
                ..watch(savingsProvider);
              return const Scaffold(body: SizedBox.expand(key: Key('home')));
            },
          ),
        ),
      ),
    );
    await settle(t);
    return ProviderScope.containerOf(t.element(find.byKey(const Key('home'))));
  }

  Future<void> show(WidgetTester t, SheetPage page) async {
    showMelfiSheet<void>(t.element(find.byKey(const Key('home'))), page);
    await settle(t);
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await tapOn(t, f);
    await settle(t);
  }

  Future<List<OverwrittenVersion>> listed(WidgetTester t) async =>
      (await t.runAsync(phone.session.overwritten))!;

  Future<int> amountOnWeb(WidgetTester t, String id) async => (await t.runAsync(
    () => (web.db.select(
      web.db.movements,
    )..where((m) => m.id.equals(id))).getSingle(),
  ))!.amountKurus;

  final save = find.byWidgetPredicate(
    (w) =>
        w is MButton &&
        [
          'Kaydet',
          'Ekstreyi kaydet',
          'Ödedim',
          'Aktar',
        ].any(w.label.startsWith),
  );

  group('an expense', () {
    late String id;

    Future<void> openThenPull(WidgetTester t) async {
      await t.runAsync(() async {
        [phone, web] = await linkedDevices(server, 2);
        id = (await phone.moves.add(expense(10000))).id;
        await sync();
      });
      await launch(t);
      await show(t, moveDetailPage(id));
      await tap(t, find.text('Düzenle'));
      await t.runAsync(() async {
        pass();
        await web.moves.replace(MoveRef(id), expense(12000));
      });
      await syncAll(t);
      pass();
    }

    testWidgets('gets a note while its amount is corrected on the web: the '
        'corrected one is listed', (t) async {
      await openThenPull(t);
      await typeInto(t, 'Not', 'Kahve');
      await tap(t, save);
      await syncAll(t);

      expect(await amountOnWeb(t, id), 10000);
      final lost = (await listed(t)).single;
      expect((lost.recordId, lost.data['amount_kurus']), (id, 12000));
      expect(lost.winner['note'], 'Kahve');
      await closeApp(t);
    });

    // A deletion can mean that it lives on as another record. Coming back
    // beside that one, it would count twice.
    for (final (what, left) in [
      ('deleted', 0),
      ('turned into installments', 10000),
    ]) {
      testWidgets('$what on the web meanwhile is not saved', (t) async {
        late String bonus;
        await t.runAsync(() async {
          [phone, web] = await linkedDevices(server, 2);
          bonus = await card();
          id = (await phone.moves.add(expense(10000))).id;
          await sync();
        });
        await launch(t);
        await show(t, moveDetailPage(id));
        await tap(t, find.text('Düzenle'));
        await t.runAsync(() async {
          pass();
          await (left == 0
              ? web.moves.remove(MoveRef(id))
              : web.moves.replace(
                  MoveRef(id),
                  expense(10000, parts: 2, card: bonus),
                ));
        });
        await syncAll(t);
        pass();

        await typeInto(t, 'Not', 'Kahve');
        await tap(t, save);
        expect(find.text('Değişiklik kaydedildi'), findsNothing);
        expect(find.text('Kaydedilemedi.'), findsOneWidget);
        await syncAll(t);

        final rows = (await t.runAsync(
          () => web.db.select(web.db.movements).get(),
        ))!;
        final live = rows.where((m) => m.deletedAt == null);
        expect(live.fold(0, (sum, m) => sum + m.amountKurus), left);
        expect(await listed(t), isEmpty);
        await closeApp(t);
      });
    }

    testWidgets('an undo tapped after a pull lists what it writes over', (
      t,
    ) async {
      await t.runAsync(() async {
        [phone, web] = await linkedDevices(server, 2);
        id = (await phone.moves.add(expense(10000))).id;
        await sync();
      });
      await launch(t);
      await show(t, moveDetailPage(id));
      await tap(t, find.text('Düzenle'));
      await typeInto(t, 'Not', 'Kahve');
      await tap(t, save);
      // Nothing takes the undo away here: another tab did the pull.
      await syncAll(t);
      await t.runAsync(() async {
        pass();
        await web.moves.replace(MoveRef(id), expense(12000));
      });
      await syncAll(t);
      pass();
      expect(await listed(t), isEmpty);

      await t.tap(find.text('Geri al'));
      await settle(t);
      await syncAll(t);

      expect(await amountOnWeb(t, id), 10000);
      expect((await listed(t)).single.data['amount_kurus'], 12000);
      await closeApp(t);
    });
  });

  // What each form edits, how it opens and what the web changes meanwhile.
  final forms =
      <
        String,
        (
          String kind,
          Future<String> Function() add,
          SheetPage Function(ProviderContainer app, String id) page,
          String change,
        )
      >{
        'a purchase': (
          'installment_purchases',
          () async => (await phone.moves.add(
            expense(30000, parts: 3, card: await card()),
          )).id,
          (app, id) => moveDetailPage(installmentId(id, 1)),
          "note = 'Web'",
        ),
        'a transfer': (
          'movements',
          () async => (await phone.moves.add(
            TransferDraft(
              fromId: await bank(),
              toId: cashAccountId,
              amountKurus: 10000,
              date: day,
            ),
          )).id,
          (app, id) => moveDetailPage(id),
          'amount_kurus = 12000',
        ),
        'a card payment': (
          'movements',
          () async => (await phone.moves.add(
            CardPaymentDraft(
              accountId: cashAccountId,
              cardId: await card(),
              amountKurus: 5000,
              date: day,
            ),
          )).id,
          (app, id) => moveDetailPage(id),
          'amount_kurus = 6000',
        ),
        'a debt payment': (
          'movements',
          () async => (await phone.moves.add(
            DebtPaymentDraft(
              accountId: cashAccountId,
              debtId: await debt(),
              amountKurus: 5000,
              date: day,
            ),
          )).id,
          (app, id) => moveDetailPage(id),
          'amount_kurus = 6000',
        ),
        'a category': (
          'categories',
          category,
          (app, id) => categoryFormPage(
            category: app
                .read(categoriesProvider)
                .value!
                .firstWhere((c) => c.id == id),
          ),
          'monthly_limit_kurus = 12000',
        ),
        'an account': (
          'accounts',
          bank,
          (app, id) => accountFormPage(
            AccountFormMode.edit,
            account: app
                .read(walletProvider)
                .value!
                .accounts
                .firstWhere((a) => a.account.id == id),
          ),
          "name = 'Web'",
        ),
        'a balance': (
          'accounts',
          bank,
          (app, id) => accountFormPage(
            AccountFormMode.balance,
            account: app
                .read(walletProvider)
                .value!
                .accounts
                .firstWhere((a) => a.account.id == id),
          ),
          'opening_balance_kurus = 60000',
        ),
        'a card': (
          'cards',
          card,
          (app, id) =>
              cardFormPage(card: app.read(walletProvider).value!.cards.single),
          'limit_kurus = 800000',
        ),
        "a card's debt": (
          'cards',
          card,
          (app, id) =>
              cardDebtPage(app.read(walletProvider).value!.cards.single),
          'opening_debt_kurus = 20000',
        ),
        'a rule': (
          'recurring_rules',
          () => phone.rules.add(
            RuleDraft(
              kind: 'expense',
              name: 'Kira',
              amountKurus: 10000,
              isVariable: false,
              schedule: Schedule(
                frequency: Frequency.monthly,
                dayOfMonth: 5,
                startDate: day,
              ),
              autoPost: true,
              payment: cash,
              categoryId: market,
            ),
          ),
          (app, id) =>
              ruleFormPage(rule: app.read(rulesProvider).value!.single),
          'amount_kurus = 12000',
        ),
        'a loan': (
          'loans',
          () => phone.debts.addLoan(
            LoanDraft(
              name: 'Taşıt',
              installmentKurus: 10000,
              totalCount: 12,
              paidCount: 0,
              paymentDay: 5,
              payment: cash,
            ),
          ),
          (app, id) =>
              loanFormPage(app.read(debtsProvider).value!.loans.single),
          'installment_kurus = 12000',
        ),
        'a debt': (
          'personal_debts',
          debt,
          (app, id) =>
              debtFormPage(app.read(debtsProvider).value!.debts.single),
          'total_kurus = 12000',
        ),
        'a goal': (
          'savings_goals',
          () => phone.savings.addGoal(name: 'Tatil', targetKurus: 10000),
          (app, id) => editTargetPage(GoalRef(id)),
          'target_kurus = 12000',
        ),
        'a wish': (
          'wish_items',
          () => phone.savings.addItem(
            const WishDraft(
              name: 'Kulaklık',
              priceKurus: 10000,
              need: true,
              isGoal: false,
            ),
          ),
          (app, id) => editTargetPage(ItemRef(id)),
          'price_kurus = 12000',
        ),
        'a statement': (
          'card_statements',
          () async {
            final id = await card();
            await phone.statements.save(id, DateTime(2026, 11, 5), 10000);
            return id;
          },
          (app, id) => statementPage(id),
          'amount_kurus = 12000',
        ),
      };

  for (final MapEntry(key: name, value: (kind, add, page, change))
      in forms.entries) {
    testWidgets('$name changed on the web while its form is open is listed', (
      t,
    ) async {
      late String id;
      await t.runAsync(() async {
        [phone, web] = await linkedDevices(server, 2);
        id = await add();
        await sync();
      });
      final app = await launch(t);
      await show(t, page(app, id));
      if (find.text('Düzenle').evaluate().isNotEmpty) {
        await tap(t, find.text('Düzenle'));
      }

      await t.runAsync(() async {
        pass();
        final key = kind == 'card_statements' ? 'card_id' : 'id';
        await web.db.customStatement(
          'UPDATE $kind SET $change, updated_at = ? WHERE $key = ?',
          [web.now.millisecondsSinceEpoch ~/ 1000, id],
        );
      });
      await syncAll(t);
      pass();
      expect(await listed(t), isEmpty);

      await tap(t, save);
      await syncAll(t);

      final [column, value] = change.split(' = ');
      final lost = (await listed(t)).singleWhere((v) => v.kind == kind);
      expect('${lost.data[column]}', value.replaceAll("'", ''));
      expect(lost.winner[column], isNot(lost.data[column]));
      await closeApp(t);
    });
  }

  testWidgets('a limit changed on the web after the first key is listed', (
    t,
  ) async {
    late String id;
    await t.runAsync(() async {
      [phone, web] = await linkedDevices(server, 2);
      id = await category();
      await sync();
    });
    await launch(t);
    await show(t, limitPage(id, YearMonth.of(day)));

    for (final (typed, theirs) in [(false, 12000), (true, 13000)]) {
      if (typed) {
        await show(t, limitPage(id, YearMonth.of(day)));
        await tap(t, find.bySemanticsLabel('500 artır'));
      }
      await t.runAsync(() async {
        pass();
        await web.categories.setLimit(id, theirs);
      });
      await syncAll(t);
      pass();
      // Untouched, the sheet shows what came, so there is nothing to list.
      if (!typed) await tap(t, find.bySemanticsLabel('500 artır'));
      await tap(t, save);
      await syncAll(t);
      expect(
        [for (final v in await listed(t)) v.data['monthly_limit_kurus']],
        [if (typed) theirs],
      );
    }
    await closeApp(t);
  });
}
