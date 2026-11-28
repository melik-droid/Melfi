import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/money/money_providers.dart';
import 'package:melfi/features/money/money_screen.dart';
import 'package:melfi/features/money/widgets/recurring_form.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final today = DateTime(2026, 11, 27);
  final stamp = DateTime(2026, 11, 1);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
  });

  RecurringRule rule({
    required String id,
    required String title,
    required String kind,
    required int amountKurus,
    required int dayOfMonth,
    String accountId = 'acc_checking',
  }) {
    return RecurringRule(
      id: id,
      title: title,
      type: kind == 'income' ? 'income' : 'expense',
      kind: kind,
      accountId: accountId,
      amountKurus: amountKurus,
      dayOfMonth: dayOfMonth,
      isFixed: true,
      isActive: true,
      updatedAt: stamp,
    );
  }

  (Account, CreditCardProfile) isBankCard({int debtKurus = 4252528}) {
    final account = Account(
      id: 'card_is',
      name: 'İş Bankası',
      type: 'credit_card',
      bankName: 'İş Bankası',
      currency: 'TRY',
      balanceKurus: -debtKurus,
      colorHex: 0xFF1E3A8A,
      isArchived: false,
      createdAt: stamp,
      updatedAt: stamp,
    );
    final profile = CreditCardProfile(
      accountId: 'card_is',
      creditLimitKurus: 31210000,
      closingDay: 10,
      dueDay: 20,
      minPaymentRate: 0.40,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
      kkdfRate: 0.15,
      bsmvRate: 0.15,
      updatedAt: stamp,
    );
    return (account, profile);
  }

  Account checkingAccount() => Account(
        id: 'acc_checking',
        name: 'İş Bankası Vadesiz',
        type: 'checking',
        bankName: 'İş Bankası',
        currency: 'TRY',
        balanceKurus: 0,
        colorHex: 0xFF1D4ED8,
        isArchived: false,
        createdAt: stamp,
        updatedAt: stamp,
      );

  List<RecurringRule> userCaseRules() => [
        rule(
          id: 'r_inc',
          title: 'Maaş',
          kind: 'income',
          amountKurus: 1200000,
          dayOfMonth: 15,
        ),
        rule(
          id: 'r_claude',
          title: 'Claude',
          kind: 'subscription',
          amountKurus: 100000,
          dayOfMonth: 5,
          accountId: 'card_is',
        ),
        rule(
          id: 'r_hbo',
          title: 'HBO Max',
          kind: 'subscription',
          amountKurus: 11500,
          dayOfMonth: 28,
          accountId: 'card_is',
        ),
      ];

  Future<void> pumpMoneyApp(
    WidgetTester t,
    Size size, {
    ThemeData? theme,
    String initialLocation = '/money',
    int reviewCount = 0,
    double? inflationRate,
    List<Budget> budgets = const [],
    List<Category> categories = const [],
    List<Transaction> thisMonthTxs = const [],
    List<Transaction> lastYearTxs = const [],
    List<Loan> loans = const [],
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final rules = userCaseRules();
    final card = isBankCard();
    final inputs = CashFlowInputs(
      today: today,
      rules: rules,
      transactions: thisMonthTxs,
      cards: [card],
      loans: loans,
    );
    final currentMonth = DateTime(today.year, today.month, 1);
    final lastYearMonth = DateTime(today.year - 1, today.month, 1);

    final router = buildRouter(initialLocation: initialLocation);
    addTearDown(router.dispose);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) {
            driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
            final db = AppDatabase.forTesting(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          todayProvider.overrideWithValue(today),
          cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
          recurringRulesStreamProvider.overrideWith(
            (ref) => Stream.value(rules),
          ),
          accountsStreamProvider.overrideWith(
            (ref) => Stream.value([checkingAccount(), card.$1]),
          ),
          categoriesStreamProvider.overrideWith(
            (ref) => Stream.value(categories),
          ),
          recentTransactionsStreamProvider.overrideWith(
            (ref) => Stream.value(thisMonthTxs),
          ),
          monthTransactionsProvider.overrideWith((ref, month) {
            if (month == currentMonth) return Stream.value(thisMonthTxs);
            if (month == lastYearMonth) return Stream.value(lastYearTxs);
            return Stream.value(const <Transaction>[]);
          }),
          monthBudgetsProvider.overrideWith((ref, ym) => Stream.value(budgets)),
          creditCardsStreamProvider.overrideWith((ref) => Stream.value([card])),
          upcomingInstallmentsStreamProvider.overrideWith(
            (ref) => Stream.value(const <InstallmentItem>[]),
          ),
          activeLoansStreamProvider.overrideWith((ref) => Stream.value(loans)),
          kmhAccountsStreamProvider.overrideWith(
            (ref) => Stream.value(const <(Account, KmhProfile)>[]),
          ),
          personalDebtsStreamProvider.overrideWith(
            (ref) => Stream.value(const <PersonalDebt>[]),
          ),
          savingsGoalsStreamProvider.overrideWith(
            (ref) => Stream.value(const <SavingsGoal>[]),
          ),
          assetHoldingsStreamProvider.overrideWith(
            (ref) => Stream.value(const <AssetHolding>[]),
          ),
          pendingSyncCountProvider.overrideWith((ref) => Stream.value(0)),
          reviewCountProvider.overrideWith((ref) => Stream.value(reviewCount)),
          merchantRulesProvider.overrideWith(
            (ref) => Stream.value(const <MerchantRule>[]),
          ),
          inflationRateProvider.overrideWithValue(inflationRate),
        ],
        child: MaterialApp.router(
          theme: theme ?? buildLightTheme(),
          routerConfig: router,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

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

  Future<void> unmountAndFlushDrift(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  }

  testWidgets('sections show the user\'s rules', (t) async {
    await pumpMoneyApp(t, const Size(390, 844));

    expect(find.byType(MoneyScreen), findsOneWidget);
    expect(find.byKey(const Key('incomeSection')), findsOneWidget);
    expect(find.byKey(const Key('billsSection')), findsOneWidget);
    expect(find.byKey(const Key('subsSection')), findsOneWidget);
    expect(find.byKey(const Key('installmentsSection')), findsNothing);

    expect(find.text('Maaş'), findsOneWidget);
    expect(find.text('Claude'), findsOneWidget);
    expect(find.text('HBO Max'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('billsSection')),
        matching: find.text('Henüz fatura yok.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('flow bar shows Giren and Çıkan', (t) async {
    await pumpMoneyApp(t, const Size(390, 844));

    final flowBar = find.byKey(const Key('flowBar'));
    expect(flowBar, findsOneWidget);
    expect(
      find.descendant(of: flowBar, matching: find.text('Giren')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: flowBar, matching: find.text('Çıkan')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: flowBar, matching: find.text('₺12.000,00')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: flowBar, matching: find.byType(BerrakBar)),
      findsOneWidget,
    );
  });

  testWidgets('subscription detail shows yearly cost, work hours, card and cancel toast', (
    t,
  ) async {
    await pumpMoneyApp(t, const Size(390, 844));

    await t.scrollUntilVisible(
      find.text('Claude'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('Claude'));
    await t.pumpAndSettle();

    expect(find.text('Yıllık'), findsOneWidget);
    expect(find.text('₺12.000,00'), findsOneWidget);
    expect(find.text('≈ 173 saatlik çalışma'), findsOneWidget);
    expect(find.text('Kart'), findsOneWidget);
    expect(find.text('İş Bankası'), findsOneWidget);

    await t.tap(find.text('İptal ettim'));
    await t.pumpAndSettle();

    expect(find.text('İptal edildi'), findsOneWidget);
    expect(find.text('Geri al'), findsOneWidget);
  });

  testWidgets('cancel raises free amount and Geri al restores it (real DB)', (
    t,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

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
    await t.runAsync(
      () => db.createRecurringRule(
        title: 'Maaş',
        accountId: 'acc_isbank_checking',
        amountKurus: 1200000,
        dayOfMonth: 15,
        kind: 'income',
      ),
    );
    await t.runAsync(
      () => db.createRecurringRule(
        title: 'Claude',
        accountId: cardId,
        amountKurus: 100000,
        dayOfMonth: 5,
        kind: 'subscription',
      ),
    );
    await t.runAsync(
      () => db.createRecurringRule(
        title: 'HBO Max',
        accountId: cardId,
        amountKurus: 11500,
        dayOfMonth: 28,
        kind: 'subscription',
      ),
    );

    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final router = buildRouter(initialLocation: '/');
    addTearDown(router.dispose);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(today),
        ],
        child: MaterialApp.router(
          theme: buildLightTheme(),
          routerConfig: router,
        ),
      ),
    );
    await settle(t);
    await t.pumpAndSettle();

    final container = ProviderScope.containerOf(
      t.element(find.byKey(const Key('bottomBar'))),
    );
    final freeBefore = container.read(selectedMonthFlowProvider).requireValue.freeKurus;
    expect(freeBefore, 1088500);
    expect(find.text('₺10.885,00'), findsOneWidget);

    // Go to Para tab.
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('bottomBar')),
        matching: find.text('Para'),
      ),
    );
    await settle(t);
    await t.pumpAndSettle();

    // Open HBO Max detail and cancel it.
    await t.scrollUntilVisible(
      find.text('HBO Max'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('HBO Max'));
    await settle(t);
    await t.pumpAndSettle();

    await t.tap(find.text('İptal ettim'));
    await settle(t);
    await t.pump(const Duration(milliseconds: 300));

    expect(find.text('İptal edildi'), findsOneWidget);
    final freeAfterCancel = container.read(selectedMonthFlowProvider).requireValue.freeKurus;
    expect(freeAfterCancel, freeBefore + 11500);

    // Tap Geri al to restore HBO Max.
    await t.tap(find.text('Geri al'));
    await settle(t);
    await t.pump(const Duration(milliseconds: 300));

    final freeAfterUndo = container.read(selectedMonthFlowProvider).requireValue.freeKurus;
    expect(freeAfterUndo, freeBefore);

    await unmountAndFlushDrift(t);
  });

  testWidgets('review badge shows count on movesButton', (t) async {
    await pumpMoneyApp(t, const Size(390, 844), reviewCount: 2);

    final movesButton = find.byKey(const Key('movesButton'));
    expect(movesButton, findsOneWidget);
    expect(
      find.descendant(of: movesButton, matching: find.text('2')),
      findsOneWidget,
    );
  });

  testWidgets('no overflow at 360 in light and dark', (t) async {
    for (final theme in [buildLightTheme(), buildDarkTheme()]) {
      await pumpMoneyApp(
        t,
        const Size(360, 844),
        theme: theme,
        reviewCount: 3,
      );
      expect(find.byType(MoneyScreen), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('wide has two columns and opens subscription detail as dialog', (
    t,
  ) async {
    await pumpMoneyApp(t, const Size(1440, 900));

    final subsRect = t.getRect(find.byKey(const Key('subsSection')));
    final livingRect = t.getRect(find.byKey(const Key('livingSection')));
    expect(livingRect.left, greaterThan(subsRect.right));

    await t.tap(find.text('Claude'));
    await t.pump();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('≈ 173 saatlik çalışma'), findsOneWidget);
  });

  testWidgets('living section shows budget, YoY comparison, and optional inflation', (
    t,
  ) async {
    final marketCat = Category(
      id: 'cat_exp_market',
      name: 'Market & Gıda',
      kind: 'expense',
      iconCodePoint: 0xe59c,
      colorHex: 0xFFF59E0B,
      isSystem: true,
      updatedAt: stamp,
    );
    final budget = Budget(
      id: 'b_1',
      categoryId: 'cat_exp_market',
      yearMonth: '2026-11',
      limitKurus: 400000,
      updatedAt: stamp,
    );
    final thisMonthTx = Transaction(
      id: 'tx_1',
      accountId: 'acc_checking',
      categoryId: 'cat_exp_market',
      type: 'expense',
      amountKurus: 224000,
      occurredAt: DateTime(2026, 11, 10),
      description: 'Migros',
      isFixed: false,
      needsReview: false,
      createdAt: stamp,
      updatedAt: stamp,
    );
    final lastYearTx = Transaction(
      id: 'tx_0',
      accountId: 'acc_checking',
      categoryId: 'cat_exp_market',
      type: 'expense',
      amountKurus: 200000,
      occurredAt: DateTime(2025, 11, 10),
      description: 'Migros',
      isFixed: false,
      needsReview: false,
      createdAt: stamp,
      updatedAt: stamp,
    );

    // Without inflation rate (default null): only Geçen yıl +%12.
    await pumpMoneyApp(
      t,
      const Size(390, 844),
      categories: [marketCat],
      budgets: [budget],
      thisMonthTxs: [thisMonthTx],
      lastYearTxs: [lastYearTx],
    );

    await t.scrollUntilVisible(
      find.byKey(const Key('livingSection')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Market & Gıda'), findsOneWidget);
    expect(find.text('Geçen yıl +%12'), findsOneWidget);
    expect(find.textContaining('enflasyon'), findsNothing);

    // With inflation rate 0.45: shows · enflasyon %45.
    await pumpMoneyApp(
      t,
      const Size(390, 844),
      inflationRate: 0.45,
      categories: [marketCat],
      budgets: [budget],
      thisMonthTxs: [thisMonthTx],
      lastYearTxs: [lastYearTx],
    );

    await t.scrollUntilVisible(
      find.byKey(const Key('livingSection')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Geçen yıl +%12 · enflasyon %45'), findsOneWidget);
  });

  testWidgets('showRecurringForm records one-time income when Her ay is off', (
    t,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(today),
        ],
        child: MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showRecurringForm(context, kind: 'income'),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(t);

    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
    await settle(t);

    await t.enterText(find.byKey(const Key('recurringTitleField')), 'Prim');
    await t.enterText(find.byKey(const Key('recurringAmountField')), '2500');
    await t.pump();

    // Turn off Her ay switch.
    await t.tap(find.byType(Switch));
    await t.pump();

    await t.tap(find.text('Kaydet'));
    await settle(t);
    await t.pumpAndSettle();

    final rules = (await t.runAsync(() => db.watchRecurringRules().first))!;
    expect(rules, isEmpty);
    final txs = (await t.runAsync(() => db.watchRecentTransactions().first))!;
    expect(txs, hasLength(1));
    expect(txs.single.type, 'income');
    expect(txs.single.amountKurus, 250000);
    expect(txs.single.description, 'Prim');

    await unmountAndFlushDrift(t);
  });
}
