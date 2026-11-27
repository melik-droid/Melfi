# Özet + Harcama gir (Plan 2 / 8): implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the old dashboard with the Berrak Özet page and replace the expense flow with the new "Harcama gir" sheet/modal. Both rest on one pure cash-flow engine that computes "Bu ay serbest" and the 12-month projection.

**Architecture:**
- **Engine:** `CashFlowEngine` in `lib/core/financial_engine/cash_flow_engine.dart`. It is pure Dart over the Drift data classes, with no Flutter and no database access. It computes the month flow, the projection and the installment preview.
- **Özet logic:** upcoming payments and to-dos are pure builders in `lib/features/home/`.
- **Providers:** Riverpod providers in `lib/features/home/home_providers.dart` assemble a `CashFlowInputs` from the existing stream providers and expose the derived values.
- **Screens:** Özet lives in `lib/features/home/`. Harcama gir lives in `lib/features/expense/`: one shared form, shown in a bottom sheet on mobile and in a centred dialog at width ≥ 840.

**Tech Stack:** Flutter 3.50.1, `material_ui`, flutter_riverpod 3, go_router 18, Drift 2.35.4, intl (`tr_TR`), flutter_test.

**Spec:** `docs/superpowers/specs/2026-11-26-melfi-urun-tasarimi-design.md`, sections 6.2, 6.3, 6.11 (Özet web layout, N/⇥/1–5/⏎/esc) and 6.13. Plan 1 (`docs/superpowers/plans/2026-11-26-berrak-temel.md`) built the tokens, components and shell this plan uses.

## Global Constraints

Plan 1's Global Constraints still apply unchanged: tokens, Geist with Inter as fallback, `Ph`/`PhFill`/`PhBold` icons only, no Material `Icons.*` in new code, motion values, int kuruş with `MoneyUtils.formatKurus`, Turkish copy, breakpoint 840.

Rules added by this plan:
- **"Serbest" formula.** The spec names the number but does not define it. This plan's definition (my call) is in Task 1; it implements decisions 4 and 8b (cash-flow view; minimum card and loan payments count as needs).
- **Harcama gir:**
  - expense only;
  - field order: amount, date, category chips, payment method;
  - installment options are exactly `Tek, 2, 3, 6, 9, 12`, shown only when the payment method is a credit card;
  - warning threshold: 20% of monthly income.
- **Undo toast copy:** `Kaydedildi` with the action `Geri al`, shown for 5 s.
- **Sheet and modal:** the mobile sheet uses `BerrakMotion.sheet` with `BerrakMotion.drawer`. The web modal has no animation (`Duration.zero`), 440 px wide.
- **Copy used in this plan:** Bu ay serbest, tahmini, Harcama gir, Bu ay yapılacaklar, Yaklaşanlar, 12 aylık projeksiyon, Gelir, Faturalar ve abonelikler, Taksitler, Krediler, Kart asgari ödemeleri, Harcanan, Serbest, Bugün, Dün, Tarih seç, Kategori, Ödeme yöntemi, Taksit, Tek, Aylık, İlk taksit, Kaydet, Kaydedildi, Geri al, Asgari ödeme, Gelirini ekle, Bu ay açık var, Önümüzdeki 14 günde ödeme yok., Bu ay yapılacak bir şey yok., Son ödeme günü geçti
- **Empty states:** one sentence plus at most one button, no illustration (spec 6.13).
- **Do not change** the Drift schema (`schemaVersion` stays 1). New tables come in later plans.
- **Leave alone:** `lib/features/transactions/add_transaction_sheet.dart` stays for its remaining callers (Para's transactions list and the card payment buttons). Plans 3 and 4 replace those. Only the shell's N / "Harcama gir" entry points move to the new flow.

## Review Focus

These five cases are where breakage is most likely. Each one has a test in the task named after the arrow.

1. **The user's real numbers must give a negative free amount, shown clearly.**
   - Inputs: income ₺12.000; subscriptions ₺1.000 + ₺115; İş Bankası card with ₺42.525,28 debt, ₺312.100 limit and a 40% minimum.
   - Expected free amount: −₺6.125,11. It is shown with a minus sign in the Borç colour.
   - → Tasks 1 and 4
2. **Undo of an installment purchase leaves no trace:** the plan, every item and the transaction are soft-deleted, and the card balance returns to its old value. → Task 2
3. **Card date edges:**
   - A purchase after the closing day lands on the next statement.
   - Due day 31 in February is clamped to the last day.
   - When the due day is not after the closing day, the payment falls in the following month.
   → Task 1
4. **Amount input:**
   - `"1.250,50"` parses to 125050.
   - `""`, `"0"` and `"abc"` keep Kaydet disabled.
   - Enter with an invalid amount does nothing.
   → Task 6
5. **Narrow and scaled text:** Özet at 360 px with `TextScaler.linear(1.3)` and a 7-digit amount, and the Harcama gir sheet at 360 px, render with no overflow in both light and dark themes. → Tasks 4 and 7

---

### Task 1: Cash-flow engine

**Files:**
- Create: `lib/core/financial_engine/cash_flow_engine.dart`
- Test: `test/core/cash_flow_engine_test.dart`

**Interfaces:**
- Consumes: Drift data classes `RecurringRule`, `Transaction`, `Account`, `CreditCardProfile`, `InstallmentItem`, `Loan` from `app_database.dart`, and `CreditCardEngine.statementPeriodForDate` / `clampDayOfMonth`.
- Produces:
  ```dart
  class CashFlowInputs {
    const CashFlowInputs({
      required this.today,
      this.rules = const [],               // all RecurringRule; engine uses isActive && deletedAt == null
      this.transactions = const [],        // must cover the current month and any month asked for
      this.cards = const [],               // List<(Account, CreditCardProfile)>
      this.installmentItems = const [],    // unpaid, not deleted
      this.loans = const [],
      this.livingBudgetKurus = 0,          // used as "Harcanan" for future months
    });
  }
  class MonthFlow {
    final DateTime month;                  // first day of month
    final int incomeKurus, billsKurus, installmentsKurus, loansKurus, cardMinimumKurus, spentKurus;
    final bool isEstimate;                 // true when there is no active income rule
    final bool isFuture;                   // month after today's month
    int get outflowKurus;                  // bills + installments + loans + cardMinimum + spent
    int get freeKurus;                     // income - outflow
  }
  class InstallmentPreview {
    final int count, monthlyKurus;         // monthlyKurus = total ~/ count
    final DateTime firstPaymentDate;
    final bool exceedsIncomeShare;
  }
  class CashFlowEngine {
    static const double installmentIncomeShareLimit = 0.20;
    static DateTime paymentMonth(DateTime statementMonth, CreditCardProfile card);
    static MonthFlow monthFlow(DateTime month, CashFlowInputs inputs);
    static List<MonthFlow> projection(CashFlowInputs inputs, {int months = 12}); // starts at today's month
    static InstallmentPreview installmentPreview({required int totalKurus, required int count,
        required DateTime purchaseDate, required CreditCardProfile card, required CashFlowInputs inputs});
  }
  ```

**The formula.** `m` is a month and `cur` is today's month. Each term is a non-negative kuruş value.

- **income(m):**
  - the sum of the active `income` rules;
  - plus, when `m <= cur`, the sum of `income` transactions in `m` with `isFixed == false`. Fixed ones were created from rules, so adding them would count the same money twice.
- **bills(m):** the sum of the active `expense` rules.
- **installments(m):** the sum of `installmentItems` where `paymentMonth(item.statementMonth, card) == m`.
  - `paymentMonth` is the statement month when `dueDay > closingDay`, and the following month otherwise.
- **loans(m):** for each loan, `k = months from firstDueDate's month to m`. Add `monthlyInstallmentKurus` when `0 <= k < termMonths`.
- **cardMinimum(m):** a sum over the cards.
  - Start with `revolving = |balance| − (that card's unpaid installment items)`.
  - When `m == cur`, also subtract that card's `expense` transactions in `cur` that have `installmentPlanId == null`. They are already in `spent`.
  - Clamp `revolving` at 0.
  - `minimum = (revolving × minPaymentRate).round()`.
  - When `m == cur`, use `max(minimum, sum of card_payment transactions in cur whose counterpartyAccountId == card id)`. Paying the card must not raise the free amount.
- **spent(m):**
  - when `m <= cur`: the sum of `expense` transactions in `m` with `isFixed == false && installmentPlanId == null`;
  - otherwise: `livingBudgetKurus`.
- **isEstimate:** true when there is no active income rule.

Past months use today's card balances; this approximation is accepted until Plan 4.

- [ ] **Step 1: Write the failing tests** in `test/core/cash_flow_engine_test.dart`. Build the data classes directly, e.g. `RecurringRule(id:…, title:…, type:'income', accountId:'a', amountKurus:1200000, dayOfMonth:15, isFixed:true, isActive:true, updatedAt:d)`. Use `today = DateTime(2026, 11, 27)`.
  - `user case is negative`:
    - Inputs: an income rule of 1200000; expense rules of 100000 and 11500; one card with `balanceKurus: -4252528`, limit 31210000, closing 10, due 20, `minPaymentRate: 0.40`, with no items or transactions.
    - Expect, for November: income 1200000, bills 111500, cardMinimum 1701011, free −612511, isEstimate false.
  - `installment counts only its month`:
    - A 3-item purchase on a card with closing 10 and due 20: items of 30000 each with statementMonth Dec, Jan and Feb.
    - Card balance −90000 and `minPaymentRate` 0.4.
    - The purchase's expense transaction is in November with `installmentPlanId` set.
    - Expect: installments(Dec) == 30000; Nov spent == 0; Nov cardMinimum == 0.
  - `due day not after closing pays next month`: with closing 20 and due 5, `paymentMonth(DateTime(2026,12,1), card) == DateTime(2027,1,1)`.
  - `card payment does not raise free`:
    - Balance −2500000 at rate 0.4 gives a minimum of 1000000.
    - A `card_payment` of 1700000 to the card in November gives cardMinimum(Nov) == 1700000.
  - `fixed and installment transactions are not spent`: a fixed expense of 5000 and an expense of 9000 with `installmentPlanId` give spent 0. A plain 4500 expense gives spent 4500.
  - `loan schedule`:
    - firstDueDate 2026-10-05, termMonths 3, monthly 250000.
    - Expect loans(Oct, Nov, Dec) = 250000 each and loans(Jan) = 0.
  - `projection` has 12 entries:
    - The first is today's month; `isFuture` is false only for the first.
    - Future spent equals `livingBudgetKurus`.
  - `no income rule is estimate`: isEstimate is true.
  - `preview`:
    - Total 100000, count 3, purchase 2026-11-12, closing 10, due 20.
    - Expect monthlyKurus 33333 and firstPaymentDate 2026-12-20.
    - With an income rule of 100000 and existing December items of 0, `exceedsIncomeShare` is true (33333 > 20000).
    - With income 1200000 it is false.
  - `preview clamps day 31`: due 31, closing 25, purchase 2027-01-30. Expect firstPaymentDate 2027-02-28.

- [ ] **Step 2:** `flutter test test/core/cash_flow_engine_test.dart` fails (file missing).
- [ ] **Step 3:** Implement the engine as specified.
  - `installmentPreview`:
    - Derive the months from `CreditCardEngine.generateInstallments` plus `paymentMonth`.
    - `exceedsIncomeShare`: for any payment month `p`, `installments(p) + the new amount for p > income rules sum × 0.20`. It is false when the income rules sum is 0.
    - `firstPaymentDate` comes from `statementPeriodForDate(...).dueDate`.
- [ ] **Step 4:** The test passes, and `flutter analyze` is clean.
- [ ] **Step 5:** Commit `feat(engine): cash-flow engine for free amount and projection`.

---

### Task 2: Undoable expense actions

**Files:**
- Modify: `lib/core/database/app_database.dart` (add one method after `createInstallmentPurchase`)
- Create: `lib/features/expense/expense_actions.dart`
- Test: `test/features/expense/expense_actions_test.dart`

**Interfaces:**
- Consumes: `AppDatabase.recordTransaction`, `createInstallmentPurchase`, `softDeleteTransaction`, `createCreditCard`, `AppDatabase.forTesting`.
- Produces:
  ```dart
  // app_database.dart
  Future<void> deleteInstallmentPurchase(String planId); // soft-deletes plan + items, softDeleteTransaction on its tx, enqueues sync deletes
  // expense_actions.dart
  class ExpenseDraft {
    const ExpenseDraft({required this.amountKurus, required this.date, required this.accountId,
      this.categoryId, this.categoryName, this.installments = 1});
  }
  sealed class SavedExpense { }                       // SavedTransaction(String id) | SavedInstallment(String planId)
  Future<SavedExpense> saveExpense(AppDatabase db, ExpenseDraft d, {required bool isCreditCard});
  Future<void> undoExpense(AppDatabase db, SavedExpense saved);
  ```
- **Rules:**
  - `description` is `categoryName ?? 'Harcama'`.
  - With `isCreditCard && installments > 1`, call `createInstallmentPurchase`. Otherwise call `recordTransaction(type: 'expense')`.

- [ ] **Step 1: Write the failing tests** against `AppDatabase.forTesting(NativeDatabase.memory())`. They use the seeded accounts; `acc_cash_try` exists after the seed migration.
  - `cash expense saves and undoes`:
    - The cash balance drops by 45000.
    - After `undoExpense` the balance is restored and `watchRecentTransactions` is empty.
  - `card installment saves and undoes`:
    - Use `createCreditCard` with debt 0, closing 10 and due 20, then save 3 × 100000 on 2026-11-12.
    - Expect 3 items and the card balance at −100000.
    - After undo:
      - the plan, the 3 items and the transaction all have `deletedAt != null`;
      - the balance is back to 0;
      - `watchUpcomingInstallments(accountId: card)` emits an empty list.
  - `card single purchase is a plain transaction`: with installments 1 on a card, the result is a `SavedTransaction`.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement. `deleteInstallmentPurchase` runs in one `transaction`. It finds the plan's transaction by `installmentPlanId` and calls `softDeleteTransaction`, which restores the balance.
- [ ] **Step 4:** The tests pass, and `flutter analyze` is clean.
- [ ] **Step 5:** Commit `feat(expense): save and undo expense, including installment purchases`.

---

### Task 3: Özet providers, upcoming payments, to-dos

**Files:**
- Create: `lib/features/home/upcoming.dart`, `lib/features/home/todos.dart`, `lib/features/home/home_providers.dart`
- Modify: `lib/core/database/database_provider.dart` (add the 2 providers below)
- Test: `test/features/home/upcoming_test.dart`, `test/features/home/todos_test.dart`, `test/features/home/home_providers_test.dart`

**Interfaces:**
- Consumes: Task 1 (`CashFlowInputs`, `CashFlowEngine`).
- Produces:
  ```dart
  // database_provider.dart
  final monthTransactionsProvider = StreamProvider.family<List<Transaction>, DateTime>(...); // watchTransactionsForMonth
  final monthBudgetsProvider = StreamProvider.family<List<Budget>, String>(...);            // 'YYYY-MM'
  // upcoming.dart
  enum UpcomingKind { card, loan, bill }
  class UpcomingPayment { final DateTime date; final String title; final int amountKurus; final UpcomingKind kind; final String route; }
  List<UpcomingPayment> buildUpcoming(CashFlowInputs inputs, {int days = 14});
  // todos.dart
  class HomeTodo { final String title; final String? subtitle; final int? amountKurus; final String route; }
  List<HomeTodo> buildTodos(CashFlowInputs inputs, MonthFlow current);
  // home_providers.dart
  final todayProvider = Provider<DateTime>((ref) => DateTime.now());   // overridable in tests
  final selectedMonthProvider = NotifierProvider<SelectedMonth, DateTime>(SelectedMonth.new); // first of today's month; previous(), next()
  final cashFlowInputsProvider = Provider<AsyncValue<CashFlowInputs>>(...);
  final selectedMonthFlowProvider = Provider<AsyncValue<MonthFlow>>(...);
  final projectionProvider = Provider<AsyncValue<List<MonthFlow>>>(...);
  final upcomingProvider = Provider<AsyncValue<List<UpcomingPayment>>>(...);
  final todosProvider = Provider<AsyncValue<List<HomeTodo>>>(...);
  ```
- **`buildUpcoming`:** the window runs from `today` through `today + days − 1`, sorted by date. Items:
  - **card:** the next due date in the window (clamped day). Title `"<card name> · Asgari ödeme"`. Amount is that month's `cardMinimum` share for that card. Route `/debt/cards`. Skip it when the amount is 0.
  - **loan:** each installment date in the window, from `firstDueDate + k months`, clamped. Title is the loan name. Route `/debt`.
  - **bill:** each active expense rule's `dayOfMonth` (clamped) in the window. Title is the rule title. Route `/money`.
- **`buildTodos`:** items in this order.
  1. When `current.isEstimate`: `Gelirini ekle`, route `/money`.
  2. Each card whose due date falls in today's month and whose `card_payment` transactions this month are below its minimum: `"<card name> asgari ödemesi"`, with the remaining amount, route `/debt/cards`.
  3. Each loan with an installment due this month where `k >= paidInstallments`: `"<loan name> taksiti"`, route `/debt`.
  4. When `current.freeKurus < 0`: `Bu ay açık var`, with amount `−freeKurus`, route `/plan`.
- **`cashFlowInputsProvider`:**
  - Combine `recurringRulesStreamProvider`, `monthTransactionsProvider` for today's month and for the selected month (deduplicated by id), `creditCardsStreamProvider`, `upcomingInstallmentsStreamProvider`, `activeLoansStreamProvider`, and `monthBudgetsProvider(today 'YYYY-MM')` (summed into `livingBudgetKurus`).
  - It is loading while any input is loading.
  - Also add `monthTransactionsProvider` and `monthBudgetsProvider` to `test/support/overrides.dart` as empty streams.

- [ ] **Step 1: Write the failing tests.**
  - **Upcoming:**
    - Today 2026-11-27, and a card with due day 5 shows on 2026-12-05.
    - A bill with day 28 shows on 2026-11-28.
    - A bill with day 15 does not show (its next date, 2026-12-15, is outside 14 days).
    - Results are sorted by date.
  - **Todos:**
    - With no income rule, the first item is `Gelirini ekle`.
    - The user case (Task 1 numbers, today 2026-11-12 so that due day 20 is still ahead) gives `İş Bankası asgari ödemesi` with amount 1701011 and `Bu ay açık var` with 612511.
    - With income 5000000 and no cards, the list is empty.
  - **Providers** (a `ProviderContainer` with `emptyDbOverrides` plus `todayProvider` fixed to 2026-11-27):
    - `selectedMonthProvider` starts at 2026-11-01. `next()` gives 2026-12-01; `previous()` twice from there gives 2026-10-01.
    - `projectionProvider` resolves to 12 months.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** The tests pass, `flutter analyze` is clean, and the full `flutter test` passes.
- [ ] **Step 5:** Commit `feat(home): Özet data: inputs, upcoming payments, to-dos`.

---

### Task 4: Özet screen (mobile)

**Files:**
- Create: `lib/features/home/home_screen.dart`, `lib/features/home/widgets/free_amount.dart`, `lib/features/home/widgets/projection_chart.dart`, `lib/features/home/widgets/breakdown.dart`, `lib/features/home/widgets/month_picker.dart`
- Modify: `lib/app/router.dart` (`/` builds `HomeScreen`)
- Delete: `lib/features/dashboard/dashboard_screen.dart`
- Test: `test/features/home/home_screen_test.dart`

**Interfaces:**
- Consumes: the Task 3 providers, and Plan 1 components (`SurfaceBox`, `SectionHeader`, `RowTile`, `DateCell`, `MoneyText`, `Pressable`, `PhIcon`).
- Produces: `class HomeScreen extends ConsumerWidget` with `const HomeScreen({super.key, this.onAddExpense})`, where `final VoidCallback? onAddExpense`. When null, it calls `showExpenseEntry(context)` from Task 7. Until Task 7 lands, the fallback is a no-op; Task 7 wires it.
- Keys for tests: `Key('freeAmount')`, `Key('addExpenseButton')`, `Key('todoList')`, `Key('upcomingList')`, `Key('projectionChart')`, `Key('monthPicker')`.

**Layout below 840 px:** one scroll column, 20 px side padding, in spec 6.2 order.

1. **Month picker row.**
   - Left side: `‹` (`Ph.caretLeft`), then a month label such as "Kasım 2026" from `DateFormat('LLLL y', 'tr_TR')` with the first letter upper-cased, then `›`.
   - Right side: a profile button (`Ph.userCircle`, 28) that pushes `/settings`.
2. **"Bu ay serbest" label** in muted 13. When `isEstimate`, a `tahmini` chip follows it: raised background, muted 11.
3. **`MoneyText(free, size: 44, weight: w600)`.**
   - Colour: `text` when ≥ 0, `debt` when < 0.
   - Tapping opens the breakdown: a bottom sheet with one row per term. Rows: Gelir (+), Faturalar ve abonelikler, Taksitler, Krediler, Kart asgari ödemeleri, Harcanan, then a divider and Serbest.
4. **Full-width accent button** `Harcama gir` (`PhBold.plus`, `onAccent` text, radius 14, height 52).
5. **`SectionHeader('Bu ay yapılacaklar')`** and a `SurfaceBox` of `RowTile`s. Each row:
   - trailing `Ph.caretRight`;
   - the amount as `MoneyText` when present;
   - tapping calls `context.go(route)`.
   - Empty state: `Bu ay yapılacak bir şey yok.`
6. **`SectionHeader('Yaklaşanlar')`** and `RowTile`s with `DateCell(day, 'Kas')` leading (short month from `DateFormat('MMM','tr_TR')`).
   - Empty state: `Önümüzdeki 14 günde ödeme yok.`
7. **`SectionHeader('12 aylık projeksiyon')`** and `ProjectionChart`:
   - 12 vertical bars from a zero baseline, height 140;
   - `accent` above zero and `debt` below;
   - month initials under the bars;
   - drawn once with a 700 ms `easeOut` grow from the baseline, via `BerrakMotion.of(context, BerrakMotion.chart)`;
   - tapping it calls `context.go('/plan')`.

Bottom padding clears the bar: `MediaQuery.paddingOf(context).bottom + 96`.

- [ ] **Step 1: Write the failing widget tests.** Use `pumpApp` from `shell_test.dart`; move it to `test/support/pump_app.dart` so both files share it. Size 390×844. Override `cashFlowInputsProvider` to a fixed `AsyncData`.
  - `shows the user case free amount in debt colour`:
    - `find.text('-₺6.125,11')`. MoneyText animates, so call `pumpAndSettle` first.
    - The text's style colour is `BerrakColors.light.debt`.
  - `estimate chip shows without income`: `find.text('tahmini')`.
  - `tapping free amount opens breakdown`: `find.text('Kart asgari ödemeleri')`.
  - `add button calls onAddExpense`.
  - `todo tap navigates`: tapping `Gelirini ekle` lands on `/money`. Check for a widget unique to TransactionsScreen.
  - `month picker steps`: tapping `›` shows `Aralık 2026`.
  - `no overflow at 360 with text scale 1.3`:
    - Wrap in `MediaQuery(textScaler: TextScaler.linear(1.3))`, free amount 123456789.
    - `tester.takeException()` is null, in light and in dark.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement. Swap the route, delete `dashboard_screen.dart`, and fix its imports. Update `shell_test` expectations that referred to `DashboardScreen` so they use `HomeScreen`.
- [ ] **Step 4:** `flutter test` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(home): Berrak Özet screen`.

---

### Task 5: Özet web layout

**Files:**
- Modify: `lib/features/home/home_screen.dart`
- Test: `test/features/home/home_screen_test.dart` (add cases)

**Interfaces:** `HomeScreen` picks its layout with `MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide`. The width check uses the window width, not the content width.

**Layout at ≥ 840 px** (spec 6.11; the canvas board is `W-Home`). Content has max width 1120, 32 px padding, and a top bar with the month picker plus the profile button.
- **Row 1:**
  - left, flex 3: a `SurfaceBox` with "Bu ay serbest", the amount at 52, the `tahmini` chip, and the projection chart below;
  - right, flex 2: a `SurfaceBox` with "Yaklaşanlar".
- **Row 2:** "Bu ay yapılacaklar" at full width.
- **No "Harcama gir" button** in the page body; the sidebar already has it, plus N.
- **Not in this plan:** Kartlar (Plan 4), Sağlık (Plan 5), and the live-rate strip (Plan 7). Leave no placeholder for them.
- **Breakdown:** opens as a centred dialog with no animation (`showGeneralDialog`, `transitionDuration: Duration.zero`), max width 400.

- [ ] **Step 1: Failing tests** at 1440×900:
  - `wide layout puts upcoming beside free amount`: the `Key('upcomingList')` left edge is greater than the `Key('freeAmount')` right edge.
  - `wide has no in-page add button`: `find.byKey(Key('addExpenseButton'))` finds nothing.
  - `wide breakdown is a dialog`: after a tap and a single `pump()` (no settle), `find.text('Kart asgari ödemeleri')` is visible.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(home): Özet web dashboard layout`.

---

### Task 6: Harcama gir form

**Files:**
- Create: `lib/features/expense/expense_form.dart`, `lib/features/expense/category_icons.dart`
- Test: `test/features/expense/expense_form_test.dart`

**Interfaces:**
- Consumes:
  - Task 1 `CashFlowEngine.installmentPreview` and `cashFlowInputsProvider` from Task 3;
  - Task 2 `ExpenseDraft`, `saveExpense`;
  - `accountsStreamProvider`, `categoriesStreamProvider`, `creditCardsStreamProvider`, `recentTransactionsStreamProvider`;
  - `MoneyUtils.parseToKurus`.
- Produces:
  ```dart
  IconData categoryIcon(String categoryId); // cat_exp_market→Ph.shoppingCart, housing→Ph.house, bills→Ph.receipt,
      // dining→Ph.forkKnife, transport→Ph.bus, shopping→Ph.tag, health→Ph.heart, interest→Ph.creditCard,
      // other→Ph.dotsThree, anything else→Ph.tag
  class ExpenseForm extends ConsumerStatefulWidget {
    const ExpenseForm({super.key, required this.onSaved, this.keyboardMode = false});
    final void Function(SavedExpense saved) onSaved;
    final bool keyboardMode; // web modal: enables 1–5 category keys and shows key hints
  }
  ```
- Keys for tests: `Key('amountField')`, `Key('saveExpense')`, `Key('installmentPicker')`, `Key('installmentPreview')`, `Key('categoryChips')`.

**The form, top to bottom:**
1. **Amount field.**
   - `TextField`, autofocus, `TextInputType.numberWithOptions(decimal: true)`.
   - Geist 40 w600, tabular figures, a `₺` prefix, no border.
   - `textInputAction: TextInputAction.done`; `onSubmitted` saves.
2. **Date.**
   - Chips `Bugün` and `Dün`, plus a `Tarih seç` chip that opens `showDatePicker` with the tr locale.
   - The selected chip uses `accentSoft` with `accent` text.
3. **"Kategori".**
   - `Wrap` of chips with `categoryIcon` and the name, for expense categories only.
   - Order: by use count in `recentTransactionsStreamProvider`, descending; ties keep the seed order.
   - When `keyboardMode`, the first 5 chips show a `KeyLabel('1'..'5')` hint.
4. **"Ödeme yöntemi".**
   - Horizontal chips for accounts with type `cash`, `checking`, `kmh` or `credit_card`, not archived.
   - Default: the account of the most recent expense transaction; otherwise the first `cash` account; otherwise the first account.
5. **"Taksit".** Shown only when the selected account is a credit card.
   - Segmented chips: `Tek, 2, 3, 6, 9, 12`.
   - When the count is > 1 and the amount is valid, a `Key('installmentPreview')` line reads `Aylık ₺X · İlk taksit 20 Ara`.
   - When `exceedsIncomeShare`, a line in the debt colour follows: `Taksitler gelirinin %20'sini aşıyor.`
6. **`Kaydet` button.**
   - Accent, full width.
   - Disabled while the amount parses to null or ≤ 0, or no account is selected.

**Save:**
- Build an `ExpenseDraft` and call `saveExpense`, with `isCreditCard` set from the account type.
- Then call `onSaved`.
- Guard against double submit with a `_saving` flag.

**Keyboard (`keyboardMode` only):**
- `Shortcuts` + `Actions` at the form root:
  - `Enter` saves when valid, from any field;
  - digits `1`–`5` pick a category only while no `EditableText` has focus.
- Extract the check `_isEditableTextFocused` from `lib/app/shortcuts.dart` into a public top-level `bool isEditingText()` in the same file, and use it in both places.
- Tab order is the field order: wrap the form in a `FocusTraversalGroup(policy: OrderedTraversalPolicy())`.

- [ ] **Step 1: Write the failing widget tests.** Pump the form inside `Scaffold` + `ProviderScope`, with in-memory DB overrides that seed the default accounts and categories, so use the real `databaseProvider` override and the real streams.
  - `parses Turkish amount`: entering `1.250,50` and tapping Kaydet saves a transaction with `amountKurus == 125050`.
  - `invalid amounts keep save disabled`: for each of `''`, `'0'` and `'abc'`, the Kaydet button's `onPressed` is null.
  - `enter with invalid amount does nothing`: in keyboardMode, after `''` and `sendKeyEvent(LogicalKeyboardKey.enter)`, there are no transactions.
  - `installment picker only for cards`:
    - Not visible with the cash account selected.
    - After a card is created and selected, `Key('installmentPicker')` is visible.
    - Choosing `3` with amount `300` shows `Aylık ₺100,00`.
  - `digit picks category in keyboard mode`: after Tab moves focus off the amount field, pressing `2` selects the second chip.
  - `no overflow at 360 px` in light and dark.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(expense): Harcama gir form with installments`.

---

### Task 7: Sheet, web modal, undo toast, wiring

**Files:**
- Create: `lib/features/expense/expense_entry.dart`, `lib/design/components/undo_toast.dart`
- Modify: `lib/design/design.dart` (export `undo_toast.dart`), `lib/app/app_shell.dart` (the two `showAddTransactionSheet(context)` calls become `showExpenseEntry(context)`), `lib/features/home/home_screen.dart` (fallback calls `showExpenseEntry`)
- Test: `test/features/expense/expense_entry_test.dart`

**Interfaces:**
- Consumes: Task 6 `ExpenseForm`, Task 2 `undoExpense`, `databaseProvider`.
- Produces:
  ```dart
  Future<void> showExpenseEntry(BuildContext context); // < 840: bottom sheet; ≥ 840: centred dialog
  void showUndoToast(BuildContext context, {required String message, required VoidCallback onUndo});
  ```

**Mobile:**
- `showModalBottomSheet` with `isScrollControlled: true` and `useSafeArea: true`.
- `sheetAnimationStyle: AnimationStyle(duration: BerrakMotion.of(context, BerrakMotion.sheet), curve: BerrakMotion.drawer)`.
- Background `surf`, top radius 20.
- A drag handle, then the `Harcama gir` title (18 w600), then the `ExpenseForm`.
- The content pads by `MediaQuery.viewInsetsOf(context).bottom`.

**Web:**
- `showGeneralDialog` with `transitionDuration: Duration.zero` and `barrierDismissible: true`.
- Barrier colour: black at 0.32 alpha.
- Centred `ConstrainedBox(maxWidth: 440)`, `SurfaceBox`, radius 20.
- The title row shows a `KeyLabel('esc')` hint on the right.
- `ExpenseForm(keyboardMode: true)`. `Esc` closes through the default dialog dismissal.

**After save:**
1. Pop the sheet or dialog.
2. Call `showUndoToast(rootContext, message: 'Kaydedildi', onUndo: () => undoExpense(db, saved))`.
3. The free amount on Özet updates through the streams, and `MoneyText` rolls it.

**`showUndoToast`:**
- `ScaffoldMessenger.of(context).showSnackBar` with `behavior: floating`, `duration: 5 s`.
- Background `tokens.text`, text `tokens.bg`, radius 14.
- `SnackBarAction(label: 'Geri al', textColor: tokens.accentSoft)`.
- Hide the current snackbar first.

- [ ] **Step 1: Write the failing tests.**
  - `N opens centred modal on wide`:
    - At 1440×900, press `N`, then a single `pump()`.
    - `ExpenseForm` is found and there is no `BottomSheet` ancestor.
  - `button opens sheet on mobile`: at 390×844, tapping `Key('addExpenseButton')` then `pumpAndSettle` finds a `BottomSheet`.
  - `save shows toast and undo removes`:
    - Type `450`, tap Kaydet.
    - `find.text('Kaydedildi')` is shown.
    - Tapping `Geri al` leaves `watchRecentTransactions` empty.
  - `esc closes modal`: on wide, after `Escape`, `ExpenseForm` is gone.
  - `sheet fits 360` in light and dark, with no exception.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement and wire the shell.
- [ ] **Step 4:** `flutter test` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(expense): Harcama gir sheet and web modal with undo`.

---

### Task 8: Visual check and device install

- [ ] **Step 1:** Golden screenshots from the scratchpad harness (`flutter-shots/zz_shots`): Özet in light and dark at 390 and 1440, plus the Harcama gir sheet at 390 and the modal at 1440. Compare them with the canvas boards `V-Home`, `V-Add`, `W-Home` and `W-Add`.
- [ ] **Step 2:** `flutter build web`, serve it, and check in Chrome:
  - N opens the modal;
  - Tab moves through the fields in order;
  - Enter saves;
  - the toast appears, and Geri al works.
- [ ] **Step 3:** `flutter build apk --release` and `adb install -r` on the phone. The user already approved installing builds on the phone and the tablet. Take a screenshot of Özet.
- [ ] **Step 4:** Report to the user.
