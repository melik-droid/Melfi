import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/expense/expense_entry.dart';
import 'package:melfi/features/expense/expense_form.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixedToday = DateTime(2026, 11, 27);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
  });

  late AppDatabase db;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  /// Real Drift I/O does not run inside testWidgets' fake-async zone, so let
  /// it progress on the real clock, then rebuild with the results.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<List<Transaction>> recent(WidgetTester t) async =>
      (await t.runAsync(() => db.watchRecentTransactions().first))!;

  Future<void> unmountAndFlushDrift(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  }

  Future<void> pumpFullApp(
    WidgetTester t,
    Size size, {
    ThemeData? theme,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final router = buildRouter();
    addTearDown(router.dispose);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(fixedToday),
        ],
        child: MaterialApp.router(
          theme: theme ?? buildLightTheme(),
          routerConfig: router,
        ),
      ),
    );
    await settle(t);
    await t.pumpAndSettle();
  }

  testWidgets('N opens centred modal on wide', (t) async {
    await pumpFullApp(t, const Size(1440, 900));

    await t.sendKeyEvent(LogicalKeyboardKey.keyN);
    await t.pump();

    expect(find.byType(ExpenseForm), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(ExpenseForm),
        matching: find.byType(BottomSheet),
      ),
      findsNothing,
    );
    expect(find.text('esc'), findsOneWidget);
    final form = t.widget<ExpenseForm>(find.byType(ExpenseForm));
    expect(form.keyboardMode, isTrue);

    await unmountAndFlushDrift(t);
  });

  testWidgets('button opens sheet on mobile', (t) async {
    await pumpFullApp(t, const Size(390, 844));

    final addButton = find.byKey(const Key('addExpenseButton'));
    await t.ensureVisible(addButton);
    await t.pump();
    await t.tap(addButton);
    await t.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(ExpenseForm), findsOneWidget);
    // The sheet opens on the root navigator, above the tab bar: the bar is
    // covered by the modal barrier and cannot be tapped.
    expect(find.byKey(const Key('bottomBar')).hitTestable(), findsNothing);

    await unmountAndFlushDrift(t);
  });

  testWidgets('save shows toast and undo removes', (t) async {
    await pumpFullApp(t, const Size(1440, 900));

    await t.sendKeyEvent(LogicalKeyboardKey.keyN);
    await t.pump();
    await settle(t);

    await t.enterText(find.byKey(const Key('amountField')), '450');
    await t.pump();

    final saveButton = find.byKey(const Key('saveExpense'));
    await t.ensureVisible(saveButton);
    await t.pump();
    await t.tap(saveButton);
    await settle(t);
    await t.pump(const Duration(milliseconds: 300));

    expect(find.byType(ExpenseForm), findsNothing);
    expect(find.text('Kaydedildi'), findsOneWidget);
    expect(find.text('Geri al'), findsOneWidget);
    expect(await recent(t), hasLength(1));

    await t.tap(find.text('Geri al'));
    await settle(t);

    expect(await recent(t), isEmpty);

    await unmountAndFlushDrift(t);
  });

  testWidgets('esc closes modal', (t) async {
    await pumpFullApp(t, const Size(1440, 900));

    await t.sendKeyEvent(LogicalKeyboardKey.keyN);
    await t.pump();
    expect(find.byType(ExpenseForm), findsOneWidget);

    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(find.byType(ExpenseForm), findsNothing);

    await unmountAndFlushDrift(t);
  });

  testWidgets('sheet fits 360 in light and dark with no exception', (t) async {
    for (final theme in [buildLightTheme(), buildDarkTheme()]) {
      await pumpFullApp(t, const Size(360, 844), theme: theme);

      final addButton = find.byKey(const Key('addExpenseButton'));
      await t.ensureVisible(addButton);
      await t.pump();
      await t.tap(addButton);
      await t.pumpAndSettle();
      await settle(t);

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(ExpenseForm), findsOneWidget);
      expect(t.takeException(), isNull);

      // Reference showExpenseEntry directly to ensure the public API exists.
      expect(showExpenseEntry, isA<Future<void> Function(BuildContext)>());

      await unmountAndFlushDrift(t);
    }
  });

  testWidgets('mobile save updates free amount and undo restores it', (
    t,
  ) async {
    await t.runAsync(
      () => db
          .into(db.recurringRules)
          .insert(
            RecurringRulesCompanion.insert(
              id: 'rule_inc_1',
              title: 'Maaş',
              type: 'income',
              accountId: 'acc_isbank_checking',
              amountKurus: 100000, // ₺1.000,00
              dayOfMonth: 15,
              updatedAt: fixedToday,
            ),
          ),
    );

    await pumpFullApp(t, const Size(390, 844));
    expect(find.text('₺1.000,00'), findsOneWidget);

    final addButton = find.byKey(const Key('addExpenseButton'));
    await t.ensureVisible(addButton);
    await t.pump();
    await t.tap(addButton);
    await t.pumpAndSettle();

    await t.enterText(find.byKey(const Key('amountField')), '450');
    await t.pump();

    final saveButton = find.byKey(const Key('saveExpense'));
    await t.ensureVisible(saveButton);
    await t.pump();
    await t.tap(saveButton);
    await settle(t);
    await t.pump(const Duration(milliseconds: 500));

    expect(find.text('Kaydedildi'), findsOneWidget);
    expect(find.text('₺550,00'), findsOneWidget);
    expect(await recent(t), hasLength(1));

    await t.tap(find.text('Geri al'));
    await settle(t);
    await t.pump(const Duration(milliseconds: 500));

    expect(await recent(t), isEmpty);
    expect(find.text('₺1.000,00'), findsOneWidget);

    await unmountAndFlushDrift(t);
  });

  testWidgets('undo toast is a 400 px pill on wide', (t) async {
    await pumpFullApp(t, const Size(1440, 900));
    showUndoToast(
      t.element(find.byKey(const Key('sidebar'))),
      message: 'Kaydedildi',
      onUndo: () {},
    );
    await t.pump();
    expect(t.widget<SnackBar>(find.byType(SnackBar)).width, 400);
    await unmountAndFlushDrift(t);
  });

  testWidgets('showUndoToast uses Berrak tokens, 5s duration, floating style', (
    t,
  ) async {
    var undone = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showUndoToast(
                context,
                message: 'Kaydedildi',
                onUndo: () => undone++,
              ),
              child: const Text('Show'),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Show'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final snackBar = t.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.behavior, SnackBarBehavior.floating);
    expect(snackBar.duration, const Duration(seconds: 5));
    expect(snackBar.backgroundColor, BerrakColors.light.text);
    final shape = snackBar.shape as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(BerrakRadius.button));
    final content = snackBar.content as Text;
    expect(content.data, 'Kaydedildi');
    expect(content.style?.color, BerrakColors.light.bg);
    expect(snackBar.action?.label, 'Geri al');
    expect(snackBar.action?.textColor, BerrakColors.light.accentSoft);

    await t.tap(find.text('Geri al'));
    await t.pump();
    expect(undone, 1);
  });

  for (final (original, expected) in [
    ('Market & Gıda', 'Yeme İçme & Kafe'),
    ('MIGROS SANAL', 'MIGROS SANAL'),
  ]) {
    testWidgets('edit with new category: "$original" becomes "$expected"', (
      t,
    ) async {
      await t.runAsync(
        () => db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: fixedToday,
          description: original,
          categoryId: 'cat_exp_market',
        ),
      );
      final originalTx = (await recent(t)).single;
      await pumpFullApp(t, const Size(390, 844));

      final hostContext = t.element(find.byKey(const Key('addExpenseButton')));
      final future = showExpenseEntry(hostContext, edit: originalTx);
      await t.pumpAndSettle();
      await settle(t);

      final chip = find.text('Yeme İçme & Kafe');
      await t.ensureVisible(chip);
      await t.pump();
      await t.tap(chip);
      await t.pump();

      final saveButton = find.byKey(const Key('saveExpense'));
      await t.ensureVisible(saveButton);
      await t.pump();
      await t.tap(saveButton);
      await settle(t);
      await t.pump(const Duration(milliseconds: 500));
      await future;

      final after = (await recent(t)).single;
      expect(after.categoryId, 'cat_exp_dining');
      expect(after.description, expected);

      await unmountAndFlushDrift(t);
    });
  }

  testWidgets('edit sheet is prefilled', (t) async {
    await t.runAsync(
      () => db.recordTransaction(
        accountId: 'acc_cash_try',
        type: 'expense',
        amountKurus: 45000,
        occurredAt: fixedToday,
        description: 'Market & Gıda',
        categoryId: 'cat_exp_market',
      ),
    );
    final originalTx = (await recent(t)).single;

    await pumpFullApp(t, const Size(390, 844));

    final hostContext = t.element(find.byKey(const Key('addExpenseButton')));
    final future = showExpenseEntry(hostContext, edit: originalTx);
    await t.pumpAndSettle();
    await settle(t);

    expect(find.text('Düzenle'), findsOneWidget);
    final amountField = t.widget<TextField>(
      find.byKey(const Key('amountField')),
    );
    expect(amountField.controller?.text, '450');

    await t.enterText(find.byKey(const Key('amountField')), '500');
    await t.pump();

    final saveButton = find.byKey(const Key('saveExpense'));
    await t.ensureVisible(saveButton);
    await t.pump();
    await t.tap(saveButton);
    await settle(t);
    await t.pump(const Duration(milliseconds: 500));
    await future;

    final afterEdit = await recent(t);
    expect(afterEdit, hasLength(1));
    expect(afterEdit.single.amountKurus, 50000);
    expect(find.text('Kaydedildi'), findsOneWidget);

    // Geri al replaces back to the old 45000 draft.
    await t.tap(find.text('Geri al'));
    await settle(t);
    await t.pump(const Duration(milliseconds: 500));

    final afterUndo = await recent(t);
    expect(afterUndo, hasLength(1));
    expect(afterUndo.single.amountKurus, 45000);
    expect(afterUndo.single.categoryId, 'cat_exp_market');

    await unmountAndFlushDrift(t);
  });

  testWidgets('edit installment prefills and replaces 3 taksit with 6', (
    t,
  ) async {
    final cardId = (await t.runAsync(
      () => db.createCreditCard(
        name: 'İş Bankası',
        bankName: 'İş Bankası',
        creditLimitKurus: 31210000,
        currentDebtKurus: 0,
        closingDay: 10,
        dueDay: 20,
        minPaymentRate: 0.40,
        contractualMonthlyRate: 0.045,
        overdueMonthlyRate: 0.048,
      ),
    ))!;
    final oldPlanId = (await t.runAsync(
      () => db.createInstallmentPurchase(
        cardAccountId: cardId,
        description: 'Alışveriş & Teknoloji',
        totalAmountKurus: 180000,
        installmentCount: 3,
        purchaseDate: fixedToday,
        categoryId: 'cat_exp_shopping',
      ),
    ))!;
    final originalTx = (await recent(t)).single;

    await pumpFullApp(t, const Size(1440, 900));

    final hostContext = t.element(find.byKey(const Key('sidebar')));
    final future = showExpenseEntry(hostContext, edit: originalTx);
    await settle(t);
    await t.pumpAndSettle();

    expect(find.text('Düzenle'), findsOneWidget);
    final amountField = t.widget<TextField>(
      find.byKey(const Key('amountField')),
    );
    expect(amountField.controller?.text, '1800');
    expect(find.byKey(const Key('installmentPicker')), findsOneWidget);

    final sixChip = find.descendant(
      of: find.byKey(const Key('installmentPicker')),
      matching: find.text('6'),
    );
    await t.ensureVisible(sixChip);
    await t.pump();
    await t.tap(sixChip);
    await settle(t);

    final saveButton = find.byKey(const Key('saveExpense'));
    await t.ensureVisible(saveButton);
    await t.pump();
    await t.tap(saveButton);
    await settle(t);
    await t.pump(const Duration(milliseconds: 500));
    await future;

    final activePlans = (await t.runAsync(
      () => (db.select(
        db.installmentPlans,
      )..where((p) => p.deletedAt.isNull())).get(),
    ))!;
    expect(activePlans, hasLength(1));
    expect(activePlans.single.installmentCount, 6);
    expect(activePlans.single.id, isNot(oldPlanId));

    final activeItems = (await t.runAsync(
      () => (db.select(
        db.installmentItems,
      )..where((i) => i.deletedAt.isNull())).get(),
    ))!;
    expect(activeItems, hasLength(6));

    final cardAfterEdit = (await t.runAsync(
      () => (db.select(
        db.accounts,
      )..where((a) => a.id.equals(cardId))).getSingle(),
    ))!;
    expect(cardAfterEdit.balanceKurus, -180000);

    // Geri al restores a 3-installment plan and keeps card balance intact.
    await t.tap(find.text('Geri al'));
    await settle(t);
    await t.pump(const Duration(milliseconds: 500));

    final plansAfterUndo = (await t.runAsync(
      () => (db.select(
        db.installmentPlans,
      )..where((p) => p.deletedAt.isNull())).get(),
    ))!;
    expect(plansAfterUndo, hasLength(1));
    expect(plansAfterUndo.single.installmentCount, 3);
    expect(
      (await t.runAsync(
        () => (db.select(
          db.accounts,
        )..where((a) => a.id.equals(cardId))).getSingle(),
      ))!.balanceKurus,
      -180000,
    );

    await unmountAndFlushDrift(t);
  });
}
