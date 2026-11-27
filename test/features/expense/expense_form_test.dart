import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/shortcuts.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/expense/category_icons.dart';
import 'package:melfi/features/expense/expense_actions.dart';
import 'package:melfi/features/expense/expense_form.dart';
import 'package:melfi/features/home/home_providers.dart';

void main() {
  final fixedToday = DateTime(2026, 11, 27);

  setUpAll(() async {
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

  Future<void> pumpForm(
    WidgetTester t, {
    required void Function(SavedExpense) onSaved,
    bool keyboardMode = false,
    ThemeData? theme,
    Size size = const Size(440, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(fixedToday),
        ],
        child: MaterialApp(
          theme: theme ?? buildLightTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ExpenseForm(onSaved: onSaved, keyboardMode: keyboardMode),
            ),
          ),
        ),
      ),
    );
    await settle(t);
  }

  Future<void> unmountAndFlushDrift(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  }

  Future<String> createTestCard({
    String name = 'İş Bankası',
    int closingDay = 10,
    int dueDay = 20,
  }) {
    return db.createCreditCard(
      name: name,
      bankName: name,
      creditLimitKurus: 31210000,
      currentDebtKurus: 0,
      closingDay: closingDay,
      dueDay: dueDay,
      minPaymentRate: 0.40,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
    );
  }

  group('categoryIcon', () {
    test('maps seeded expense categories and falls back to Ph.tag', () {
      expect(categoryIcon('cat_exp_market'), Ph.shoppingCart);
      expect(categoryIcon('cat_exp_housing'), Ph.house);
      expect(categoryIcon('cat_exp_bills'), Ph.receipt);
      expect(categoryIcon('cat_exp_dining'), Ph.forkKnife);
      expect(categoryIcon('cat_exp_transport'), Ph.bus);
      expect(categoryIcon('cat_exp_shopping'), Ph.tag);
      expect(categoryIcon('cat_exp_health'), Ph.heart);
      expect(categoryIcon('cat_exp_interest'), Ph.creditCard);
      expect(categoryIcon('cat_exp_other'), Ph.dotsThree);
      expect(categoryIcon('custom_unknown'), Ph.tag);
    });
  });

  group('ExpenseForm', () {
    testWidgets('parses Turkish amount', (t) async {
      SavedExpense? saved;
      await pumpForm(t, onSaved: (s) => saved = s);

      await t.enterText(find.byKey(const Key('amountField')), '1.250,50');
      await t.pump();

      await t.tap(find.byKey(const Key('saveExpense')));
      await settle(t);

      expect(saved, isA<SavedTransaction>());
      final txs = await recent(t);
      expect(txs, hasLength(1));
      expect(txs.single.amountKurus, 125050);
      expect(txs.single.type, 'expense');
      expect(txs.single.accountId, 'acc_cash_try');

      await unmountAndFlushDrift(t);
    });

    testWidgets('invalid amounts keep save disabled', (t) async {
      await pumpForm(t, onSaved: (_) {});

      for (final raw in ['', '0', 'abc']) {
        await t.enterText(find.byKey(const Key('amountField')), raw);
        await t.pump();

        final button = t.widget<FilledButton>(
          find.byKey(const Key('saveExpense')),
        );
        expect(
          button.onPressed,
          isNull,
          reason: 'Expected Kaydet disabled for "$raw"',
        );
      }

      await unmountAndFlushDrift(t);
    });

    testWidgets('enter with invalid amount does nothing', (t) async {
      var saveCalls = 0;
      await pumpForm(t, onSaved: (_) => saveCalls++, keyboardMode: true);

      await t.enterText(find.byKey(const Key('amountField')), '');
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);

      expect(saveCalls, 0);
      expect(await recent(t), isEmpty);

      await unmountAndFlushDrift(t);
    });

    testWidgets('enter with valid amount saves in keyboard mode', (t) async {
      SavedExpense? saved;
      await pumpForm(t, onSaved: (s) => saved = s, keyboardMode: true);

      await t.enterText(find.byKey(const Key('amountField')), '250');
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(isEditingText(), isFalse);

      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);

      expect(saved, isA<SavedTransaction>());
      final txs = await recent(t);
      expect(txs, hasLength(1));
      expect(txs.single.amountKurus, 25000);

      await unmountAndFlushDrift(t);
    });

    testWidgets('installment picker only for cards', (t) async {
      await t.runAsync(
        () => createTestCard(name: 'İş Bankası', closingDay: 10, dueDay: 20),
      );
      await t.runAsync(
        () => db
            .into(db.recurringRules)
            .insert(
              RecurringRulesCompanion.insert(
                id: 'rule_inc_1',
                title: 'Maaş',
                type: 'income',
                accountId: 'acc_isbank_checking',
                amountKurus:
                    40000, // ₺400 -> 20% is ₺80, so ₺100/mo exceeds 20%
                dayOfMonth: 15,
                updatedAt: fixedToday,
              ),
            ),
      );

      SavedExpense? saved;
      await pumpForm(t, onSaved: (s) => saved = s);

      // Default is cash account: installment picker must not be visible.
      expect(find.byKey(const Key('installmentPicker')), findsNothing);

      // Select the credit card.
      await t.ensureVisible(find.text('İş Bankası'));
      await t.pump();
      await t.tap(find.text('İş Bankası'));
      await settle(t);

      expect(find.byKey(const Key('installmentPicker')), findsOneWidget);
      for (final label in ['Tek', '2', '3', '6', '9', '12']) {
        expect(
          find.descendant(
            of: find.byKey(const Key('installmentPicker')),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }

      // Enter 300 and choose 3 installments.
      await t.enterText(find.byKey(const Key('amountField')), '300');
      await t.pump();
      await t.tap(
        find.descendant(
          of: find.byKey(const Key('installmentPicker')),
          matching: find.text('3'),
        ),
      );
      await settle(t);

      expect(find.byKey(const Key('installmentPreview')), findsOneWidget);
      expect(find.textContaining('Aylık ₺100,00'), findsOneWidget);
      expect(find.textContaining('İlk taksit 20 Ara'), findsOneWidget);

      final warningFinder = find.text("Taksitler gelirinin %20'sini aşıyor.");
      expect(warningFinder, findsOneWidget);
      expect(
        t.widget<Text>(warningFinder).style?.color,
        BerrakColors.light.debt,
      );

      // Save creates an installment purchase.
      await t.ensureVisible(find.byKey(const Key('saveExpense')));
      await t.pump();
      await t.tap(find.byKey(const Key('saveExpense')));
      await settle(t);
      expect(saved, isA<SavedInstallment>());

      await unmountAndFlushDrift(t);
    });

    testWidgets('digit picks category in keyboard mode', (t) async {
      SavedExpense? saved;
      await pumpForm(t, onSaved: (s) => saved = s, keyboardMode: true);

      // Typing digits while amountField has focus enters them instead of selecting category.
      expect(isEditingText(), isTrue);
      await t.enterText(find.byKey(const Key('amountField')), '125');
      await t.pump();

      // Move focus off the amount field via Tab.
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(isEditingText(), isFalse);

      // Key hints 1..5 are shown in keyboardMode.
      for (final hint in ['1', '2', '3', '4', '5']) {
        expect(
          find.descendant(
            of: find.byKey(const Key('categoryChips')),
            matching: find.text(hint),
          ),
          findsOneWidget,
        );
      }

      // Pressing 2 selects the second category chip (seed order: Kira & Aidat).
      await t.sendKeyEvent(LogicalKeyboardKey.digit2);
      await t.pump();

      // Verify selected state via saving and checking persisted categoryId.
      await t.tap(find.byKey(const Key('saveExpense')));
      await settle(t);

      expect(saved, isA<SavedTransaction>());
      final txs = await recent(t);
      expect(txs, hasLength(1));
      expect(txs.single.categoryId, 'cat_exp_housing');
      expect(txs.single.description, 'Kira & Aidat');

      await unmountAndFlushDrift(t);
    });

    testWidgets(
      'orders categories by usage count and defaults to recent account',
      (t) async {
        await t.runAsync(
          () => db.recordTransaction(
            accountId: 'acc_isbank_checking',
            type: 'expense',
            amountKurus: 5000,
            occurredAt: fixedToday.subtract(const Duration(days: 2)),
            description: 'Yeme İçme & Kafe',
            categoryId: 'cat_exp_dining',
          ),
        );
        await t.runAsync(
          () => db.recordTransaction(
            accountId: 'acc_isbank_checking',
            type: 'expense',
            amountKurus: 7500,
            occurredAt: fixedToday.subtract(const Duration(days: 1)),
            description: 'Yeme İçme & Kafe',
            categoryId: 'cat_exp_dining',
          ),
        );

        SavedExpense? saved;
        await pumpForm(t, onSaved: (s) => saved = s, keyboardMode: true);

        // Tab off amount and press 1 -> picks most-used category (cat_exp_dining).
        await t.enterText(find.byKey(const Key('amountField')), '90');
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.digit1);
        await t.pump();

        await t.tap(find.byKey(const Key('saveExpense')));
        await settle(t);

        expect(saved, isA<SavedTransaction>());
        final txs = await recent(t);
        expect(txs.first.categoryId, 'cat_exp_dining');
        expect(txs.first.accountId, 'acc_isbank_checking');

        await unmountAndFlushDrift(t);
      },
    );

    testWidgets('no overflow at 360 px in light and dark', (t) async {
      await t.runAsync(
        () => createTestCard(
          name: 'İş Bankası Maximum',
          closingDay: 10,
          dueDay: 20,
        ),
      );

      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        await pumpForm(
          t,
          onSaved: (_) {},
          theme: theme,
          size: const Size(360, 844),
        );

        await t.ensureVisible(find.text('İş Bankası Maximum'));
        await t.pump();
        await t.tap(find.text('İş Bankası Maximum'));
        await settle(t);
        await t.enterText(find.byKey(const Key('amountField')), '12500,50');
        await t.pump();
        await t.tap(
          find.descendant(
            of: find.byKey(const Key('installmentPicker')),
            matching: find.text('6'),
          ),
        );
        await settle(t);

        expect(t.takeException(), isNull);
      }

      await unmountAndFlushDrift(t);
    });
  });
}
