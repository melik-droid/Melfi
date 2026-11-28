# Birikim + Plan (Plan 5 / 8): implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build two tabs and the flows that connect them to the rest of the app.

- **Birikim:** total, emergency fund, goals and assets. A savings balance rises only when the user taps "Ayırdım".
- **Plan:**
  - the 50/30/20 monthly plan with the deficit warning;
  - the 6-step roadmap;
  - financial health;
  - lessons;
  - the 30-day purchase queue;
  - the payday "Maaşı dağıt" flow, which writes the debt extra (Plan 4's single source) and creates Özet to-dos.

**Architecture:**
- **Pure logic** lives in `lib/core/financial_engine/plan_engine.dart`: required monthly spend, emergency target, roadmap step, salary split, health metrics, earliest-purchase month.
- **Schema v4** adds `SavingsMoves`, so each "Ayırdım" is a dated, undoable row and the cash-flow engine can subtract this month's set-aside money, and `PurchaseQueue`.
- **Plan settings** use the Plan 4 `AppSettings` API.
- **Screens:** `lib/features/savings/` and `lib/features/plan/`.

**Tech Stack:** Flutter 3.50.1, `material_ui`, flutter_riverpod 3, go_router 18, Drift 2.35.4, intl `tr_TR`, flutter_test.

**Spec:** `docs/superpowers/specs/2026-11-26-melfi-urun-tasarimi-design.md`, sections 6.6, 6.7, 6.5 (deficit warning), 6.11 and 6.13. Decisions 7, 8, 8b and 14 from the design-direction notes are restated in Global Constraints.

Earlier plans:
- `2026-11-27-ozet-harcama-gir.md`: `CashFlowEngine`, to-dos, `showExpenseEntry`.
- `2026-11-27-para.md`: recurring kinds, undo patterns.
- `2026-11-28-borc.md`: `debt.extraKurus`, `debtPlanProvider`, `planDebtsFrom`, settings API.

## Global Constraints

Plan 1's constraints still apply: tokens, Geist with Inter as fallback, `Ph` icons only, motion values, int kuruş, Turkish copy, breakpoint 840. No investment advice anywhere in copy.

**Required monthly spend** (`zorunlu aylık gider`, my call):

```
required = bills + installments + loans + cardMinimum   (current MonthFlow)
         + effective budgets of need categories
```

- Need categories: `cat_exp_market`, `cat_exp_housing`, `cat_exp_bills`, `cat_exp_transport`, `cat_exp_health`.
- Want categories: `cat_exp_dining`, `cat_exp_shopping`, `cat_exp_other`.
- Any other category counts as a want.

**Emergency fund:**
- the target is `6 × required` (decision 7, changeable);
- the "1 month" mark is `1 × required`;
- the fund is a `SavingsGoals` row with the fixed id `goal_emergency`, created on first "Ayırdım". Its stored `targetAmountKurus` is ignored; the target is always computed.

**Roadmap** (decision 14). The active step is the first one whose condition holds:
1. `Asgari ödemeleri karşıla`: income < required.
2. `1 aylık acil fon`: emergency < 1 × required.
3. `Yüksek faizli borcu kapat`: any card or KMH balance > 0.
4. `Acil fonu 6 aya çıkar`: emergency < 6 × required.
5. `Diğer borçları kapat`: any loan or personal debt > 0.
6. `Hedefler ve yatırım`: otherwise.

**Salary split** (decisions 8 and 8b). `I` is the sum of the active income rules.
- **Flex mode** (default, `plan.mode = flex`):
  - needs target `0.5 I`; needs actual = `required`;
  - wants target `0.3 I`; wants actual = the budgets of want categories;
  - the share is `S = max(0, I − max(needs actual, 0.5 I) − max(wants actual, 0.3 I))`. It equals `0.2 I` when needs and wants fit their targets and shrinks when they overrun.
- **Strict mode** (`plan.mode = strict`): `needs actual` excludes `cardMinimum + loans`. The minimums are paid out of the 20%, and `S` is whatever is left.
- **Where `S` goes:**
  - all of it goes to the active step: steps 2 and 4 to the emergency fund, steps 3 and 5 to the debt extra, step 6 to goals;
  - in step 1, `S` is 0 and the deficit warning shows.

**Deficit:**
- `deficit = required − I` when > 0.
- The warning copy is `<Ay> ayında ≈ ₺X açık var` (e.g. `Kasım ayında ≈ ₺6.125,11 açık var`). The word `ayında` avoids Turkish suffix rules.
- Options, each a row with a route:
  - `Harcamaları gözden geçir` → `/money`
  - `Ek gelir ekle` → `/money`
  - `Borç planını aç` → `/debt`
- The Özet to-do `Bu ay açık var` already exists (Plan 2).

**Health metrics** (my thresholds). Labels are `iyi`, `dikkat` and `riskli`, coloured `income`, `subscription` and `debt`.

| Metric | Formula | iyi | dikkat | riskli |
| --- | --- | --- | --- | --- |
| Birikim oranı | this month's `SavingsMoves` sum / I | ≥ 20% | ≥ 10% | < 10% |
| Acil fon | emergency / required, in months | ≥ 6 | ≥ 1 | < 1 |
| Taksit yükü | (installments + loans) / I | ≤ 20% | ≤ 35% | > 35% |
| Borç / gelir | (cardMinimum + loans + installments) / I | ≤ 36% | ≤ 50% | > 50% |
| Kart kullanımı | Σ card debt / Σ limits | ≤ 30% | ≤ 70% | > 70% |

When `I == 0`, the income-based metrics show `—` with no label.

**Purchase queue:**
- An item waits 30 days from `addedAt`. After that it shows `Aldım`, `Ertele` and `Vazgeçtim`.
- `Ertele` sets `postponedUntil = now + 30 days`.
- `Aldım` calls `showExpenseEntry` prefilled with the amount and the name as description, then marks the item `bought`.
- `Vazgeçtim` marks it `dropped`. A `Vazgeçtiklerim` list shows those items with their total.
- **"En erken":** the first projection month where the running sum of `max(free, 0)` from the current month reaches the price. When none of the 12 months reaches it, show `12 aydan sonra`. When the active roadmap step is < 4, add the note `Önce acil fon`.

**Maaşı dağıt:**
- Payday is the smallest `dayOfMonth` among the active income rules.
- From payday on, while setting `plan.distributedMonth != 'YYYY-MM'`, Özet shows the to-do `Maaşı dağıt` (route `/plan/payday`).
- The flow shows the split, prefilled from last month's settings. On confirm:
  - writes `debt.extraKurus` (steps 3 and 5);
  - or writes `plan.savingsTarget.YYYY-MM` (steps 2, 4 and 6);
  - sets `plan.distributedMonth`.
- When a savings target exists for this month, Özet shows the to-do `Acil fona ₺X ayır` (or `Hedeflere ₺X ayır` in step 6) until this month's `SavingsMoves` sum ≥ X. Its route is `/savings`.

**Cash flow:** `MonthFlow.savedKurus` is this month's `SavingsMoves` sum (current and past months; 0 in the future). It is part of `outflowKurus`. The Özet breakdown gets the row `Ayrılan birikim`.

**Assets:**
- Live prices come in Plan 7. Until then each holding shows its stored unit price and `son güncelleme <date>` in muted text.
- `Fiyatı güncelle` edits the unit price manually.

**Copy used in this plan:** Birikim, Toplam birikim, Acil fon, hedef, Ayırdım, Ayrıldı, Geri al, Hedefler, Hedef ekle, Varlıklar, Varlık ekle, Fiyatı güncelle, son güncelleme, Plan, Bu ayın planı, İhtiyaçlar, İstekler, Birikim ve ek borç, Katı 50/30/20, Yol haritası, Finansal sağlık, iyi, dikkat, riskli, Dersler, Alım sırası, Ekle, gün kaldı, Aldım, Ertele, Vazgeçtim, Vazgeçtiklerim, En erken, Maaşı dağıt, Onayla, Ayrılan birikim, Ek borç ödemesi.

**Empty states:**
- `Henüz hedef yok.` with the button `Hedef ekle`
- `Henüz varlık yok.` with `Varlık ekle`
- `Alım sırası boş.` with `Ekle`

## Review Focus

These five cases are where breakage is most likely. Each one has a test in the task named after the arrow.

1. **The user's numbers.**
   - Inputs: income ₺12.000; subscriptions ₺1.115; card minimum ₺17.010,11; no budgets.
   - Results: required ₺18.125,11; roadmap step 1; deficit ₺6.125,11; `S` 0.
   - Emergency target `6 × 1812511 = 10875066`.
   → Task 2
2. **Ayırdım then Geri al.** "Ayırdım" with ₺500 lowers Özet's free amount by ₺500 and raises the emergency fund by ₺500. Geri al restores both. → Tasks 1 and 3
3. **Strict mode** moves the minimums out of needs. With income ₺100.000, bills ₺20.000 and card minimum ₺10.000: flex `S` = ₺20.000, strict `S` = ₺10.000. → Task 2
4. **Purchase queue dates.**
   - An item added 2026-10-29 is ready on 2026-11-28, exactly at 30 days. An item added 2026-10-30 shows `1 gün kaldı`.
   - Ertele moves it to +30 days.
   → Tasks 2 and 6
5. **The Maaşı dağıt to-do** appears on payday and disappears after confirm. It comes back next month. → Task 5

---

### Task 1: Schema v4, savings moves, purchase queue, cash flow

**Files:**
- Modify: `lib/core/database/tables.dart`, `lib/core/database/app_database.dart` (v4 migration and API), regenerate `.g.dart`; `lib/core/financial_engine/cash_flow_engine.dart`, `lib/features/home/home_providers.dart`, `lib/features/home/widgets/breakdown.dart`, `lib/core/database/database_provider.dart`, `test/support/overrides.dart`
- Create: `supabase/migrations/004_birikim_plan.sql` (both tables, RLS like `002`; not run)
- Test: `test/core/database/migration_v4_test.dart` (uses `test/support/schema_v3.sql`), `test/core/database/savings_queue_api_test.dart`, `test/core/cash_flow_engine_test.dart` (add cases)

**Interfaces:**
- Produces:
  ```dart
  class SavingsMoves extends Table { id, goalId, amountKurus (int, > 0), at (dateTime), createdAt, updatedAt, deletedAt? }
  class PurchaseQueue extends Table { id, name, amountKurus, addedAt, postponedUntil?, decision? ('bought'|'dropped'), decidedAt?, updatedAt, deletedAt? }
  // app_database.dart
  Future<String> setAside({required String goalId, required int amountKurus, DateTime? at}); // inserts move, goal.currentAmount += amount; creates goal_emergency ('Acil fon') if goalId == 'goal_emergency' and missing
  Future<void> undoSetAside(String moveId);           // soft-delete move, goal.currentAmount -= amount
  Stream<List<SavingsMove>> watchSavingsMovesForMonth(DateTime month);
  Future<String> addToQueue({required String name, required int amountKurus, DateTime? at});
  Future<void> postponeQueueItem(String id, {DateTime? now}); // postponedUntil = now + 30d
  Future<void> decideQueueItem(String id, String decision, {DateTime? now});
  Stream<List<PurchaseQueueData>> watchQueue();       // not deleted, decision == null, oldest first
  Stream<List<PurchaseQueueData>> watchDroppedQueue();
  // database_provider.dart
  final monthSavingsMovesProvider = StreamProvider.family<List<SavingsMove>, DateTime>(...);
  // cash_flow_engine.dart: CashFlowInputs gains `final List<SavingsMove> savingsMoves` (default const []); MonthFlow gains `savedKurus` (in outflow)
  ```

- [ ] **Step 1: Write the failing tests.**
  - **Migration:** a v3 snapshot holding one goal opens at v4. The goal is kept, and both new tables are empty.
  - **setAside / undo:**
    - Calling `setAside('goal_emergency', 50000)` on an empty DB creates the `Acil fon` goal with `currentAmountKurus` 50000 and one move this month.
    - `undoSetAside` brings `currentAmountKurus` back to 0 and leaves no active move.
  - **Queue:**
    - `addToQueue` then `postponeQueueItem(now: 2026-11-28)` gives `postponedUntil` 2026-12-28.
    - `decideQueueItem('dropped')` removes the item from `watchQueue` and adds it to `watchDroppedQueue`.
  - **Engine:**
    - The user case with a 50000 move in November gives a November free amount of −662511 and `savedKurus` 50000.
    - December `savedKurus` is 0.
  - **Breakdown:** Özet's breakdown shows `Ayrılan birikim` when it is above 0.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement and run build_runner.
- [ ] **Step 4:** `flutter test --timeout 60s` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(db): schema v4 savings moves and purchase queue`.

---

### Task 2: Plan engine

**Files:**
- Create: `lib/core/financial_engine/plan_engine.dart`
- Test: `test/core/plan_engine_test.dart`

**Interfaces:**
- Consumes: `MonthFlow`, `CashFlowInputs`, `PlanDebt` (Plan 4), `Budget`, `SavingsGoal`, `PurchaseQueueData`.
- Produces:
  ```dart
  const needCategoryIds = {'cat_exp_market','cat_exp_housing','cat_exp_bills','cat_exp_transport','cat_exp_health'};
  enum PlanMode { flex, strict }
  int requiredMonthlyKurus(MonthFlow current, List<Budget> effectiveBudgets);
  int wantsBudgetKurus(List<Budget> effectiveBudgets);
  int emergencyTargetKurus(int required);                 // 6 × required
  int roadmapStep({required int incomeKurus, required int requiredKurus, required int emergencyKurus, required List<PlanDebt> debts}); // 1..6
  class SalarySplit { final int incomeKurus, needsTargetKurus, needsActualKurus, wantsTargetKurus, wantsActualKurus, shareKurus, deficitKurus; final int step; final String shareDestination; } // 'emergency'|'debt'|'goals'|'none'
  SalarySplit splitSalary({required int incomeKurus, required MonthFlow current, required List<Budget> effectiveBudgets, required int emergencyKurus, required List<PlanDebt> debts, PlanMode mode = PlanMode.flex});
  enum HealthLevel { good, watch, risky, unknown }
  class HealthMetric { final String title; final String valueText; final HealthLevel level; }
  List<HealthMetric> healthMetrics({required int incomeKurus, required MonthFlow current, required int savedThisMonthKurus, required int emergencyKurus, required int requiredKurus, required List<(Account, CreditCardProfile)> cards});
  bool isQueueItemReady(PurchaseQueueData item, DateTime now);   // now >= max(addedAt+30d, postponedUntil)
  int queueDaysLeft(PurchaseQueueData item, DateTime now);        // ceil days to ready, 0 when ready
  DateTime? earliestAffordableMonth(int priceKurus, List<MonthFlow> projection); // null => "12 aydan sonra"
  ```

- [ ] **Step 1: Write the failing tests.**
  - `user case`:
    - `requiredMonthlyKurus` is 1812511.
    - `emergencyTargetKurus` is 10875066.
    - `roadmapStep` is 1.
    - The split has `deficitKurus` 612511, `shareKurus` 0, destination `none`.
  - `steps`:
    - Income 5000000 and required 1000000:
      - emergency 0 → step 2;
      - emergency 1000000 with a card debt → step 3;
      - emergency 1000000 with no card/KMH debt but a loan → step 4;
      - emergency 6000000 with a loan → step 5;
      - emergency 6000000 with no debt → step 6.
  - `flex vs strict`:
    - Income 10000000, bills 2000000, cardMinimum 1000000, no budgets.
    - Flex: needs actual 3000000 and share `10000000 − max(3000000, 5000000) − max(0, 3000000) = 2000000`.
    - Strict: needs actual 2000000, so share = `10000000 − 5000000 − 3000000 − 1000000 (minimums) = 1000000`.
    - Implement strict as `max(0, I − max(needsActual, 0.5I) − max(wants, 0.3I) − (cardMinimum + loans))`.
  - `health`:
    - Card usage of 4252528 over a 31210000 limit gives 13,6% and `good`.
    - Taksit yükü with installments 0 and loans 0 gives `good`.
    - Birikim oranı with income 0 gives `unknown`.
  - `queue dates`:
    - Added 2026-10-29: ready at 2026-11-28 00:00.
    - Added 2026-10-30: at 2026-11-28 the days left are 1.
    - `postponedUntil` 2026-12-28 means not ready on 2026-12-01.
  - `earliest month`:
    - Projection frees of `[−5000, 30000, 30000, 30000]` (in kuruş) with price 50000 give month index 2, the third entry.
    - Price 10⁹ gives null.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test --timeout 60s` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(engine): plan engine for split, roadmap, health and queue`.

---

### Task 3: Birikim page

**Files:**
- Create: `lib/features/savings/savings_page.dart`, `lib/features/savings/set_aside_sheet.dart`, `lib/features/savings/goal_form.dart`, `lib/features/savings/asset_form.dart`, `lib/features/plan/plan_providers.dart` (shared providers listed below)
- Modify: `lib/app/router.dart` (`/savings` is `SavingsPage`)
- Delete: `lib/features/savings/savings_screen.dart` (fix imports and tests)
- Test: `test/features/savings/savings_page_test.dart`

**Interfaces:**
- Produces, in `plan_providers.dart`:
  ```dart
  final requiredMonthlyProvider = Provider<AsyncValue<int>>(...);
  final emergencyProvider = Provider<AsyncValue<(int current, int target)>>(...);
  final planModeProvider = StreamProvider<PlanMode>(...);           // setting 'plan.mode'
  final salarySplitProvider = Provider<AsyncValue<SalarySplit>>(...);
  final roadmapStepProvider = Provider<AsyncValue<int>>(...);
  ```
- Also produces: `Future<void> showSetAsideSheet(BuildContext context, {required String goalId, required String goalName});`. The amount defaults to this month's savings target when one is set. Saving calls `setAside`, then shows the toast `Ayrıldı` with Geri al calling `undoSetAside`.

**Layout below 840:**
1. Title `Birikim` and the profile button.
2. `Toplam birikim`: `MoneyText` 40 with the sum of the goals' `currentAmountKurus` plus the assets' `quantity × unitPrice`.
3. **Acil fon** box:
   - current / target, a `BerrakBar` in the `saving` colour with a tick at the 1-month mark, and `≈ N aylık` (current / required, one decimal);
   - an `Ayırdım` button.
4. **`SectionHeader('Hedefler', trailing: Hedef ekle)`:** rows with name, `current / target`, a bar, the target date when set, and an `Ayırdım` text button.
5. **`SectionHeader('Varlıklar', trailing: Varlık ekle)`:** rows with name, quantity × unit, TL value, `son güncelleme <d MMM>`, and a `Fiyatı güncelle` action.

**Web (≥ 840):** two columns, total and Acil fon on the left, Hedefler and Varlıklar on the right.

- [ ] **Step 1: Write the failing widget tests** (real in-memory DB, the `settle` helper).
  - `emergency target from user case`: `₺108.750,66` is visible.
  - `Ayırdım raises fund and Özet drops`:
    - Ayırdım with `500`: the emergency current shows `₺500,00`.
    - The Özet free amount drops by 50000.
    - Geri al restores both.
  - `add goal`: `Tatil` with ₺20.000 appears.
  - `asset price update`: the TL value changes.
  - `no overflow at 360`; `wide two columns`.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test --timeout 60s` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(savings): Berrak Birikim page with Ayırdım`.

---

### Task 4: Plan page

**Files:**
- Create: `lib/features/plan/plan_page.dart`, `lib/features/plan/widgets/split_card.dart`, `lib/features/plan/widgets/roadmap.dart`, `lib/features/plan/widgets/health_grid.dart`
- Modify: `lib/app/router.dart` (`/plan` is `PlanPage`)
- Delete: `lib/features/plan/plan_screen.dart`
- Test: `test/features/plan/plan_page_test.dart`

**Layout below 840:**
1. Title `Plan` and the profile button.
2. **`Bu ayın planı`** card:
   - three rows: `İhtiyaçlar` with actual / target and a bar; `İstekler`; `Birikim ve ek borç` with the share and its destination label (`→ Acil fon`, `→ Ek borç ödemesi`, `→ Hedefler`);
   - a `Katı 50/30/20` switch writing `plan.mode`;
   - when the deficit is above 0, a debt-tinted box with `<Ay> ayında ≈ ₺X açık var` and the 3 option rows;
   - a `Maaşı dağıt` button that pushes `/plan/payday`.
3. **`Yol haritası`:** a vertical list of the 6 steps with numbers.
   - Done steps (< active) have a check and muted text. The active step is accent-coloured and bold. Later steps are muted.
   - The active step's subtitle says where the share goes this month.
4. **`Finansal sağlık`:** 5 tiles in a 2-column grid, each with title, value and a level label in its colour.
5. Two navigation rows: `Alım sırası` (`/plan/queue`, with the count of ready items) and `Dersler` (`/plan/lessons`).

**Web (≥ 840):** left column with Bu ayın planı and Yol haritası; right column with Finansal sağlık, Alım sırası and Dersler.

- [ ] **Step 1: Write the failing widget tests.**
  - `user case shows deficit`: `Kasım ayında ≈ ₺6.125,11 açık var` plus the 3 options. The active roadmap step is 1.
  - `strict switch writes setting`.
  - `health tile levels`: `Kart kullanımı` shows `iyi`.
  - `rows navigate` to the queue and lessons.
  - `no overflow at 360`; `wide two columns`.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement. Routes `/plan/payday`, `/plan/queue` and `/plan/lessons` may point to placeholder pages that Tasks 5 and 6 replace.
- [ ] **Step 4:** `flutter test --timeout 60s` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(plan): Plan page with 50/30/20, roadmap and health`.

---

### Task 5: Maaşı dağıt and Özet to-dos

**Files:**
- Create: `lib/features/plan/payday_screen.dart`
- Modify: `lib/features/home/todos.dart`, `lib/features/home/home_providers.dart` (todos get settings, savings moves and the split), `lib/app/router.dart`
- Test: `test/features/plan/payday_test.dart`, `test/features/home/todos_test.dart` (add cases)

**Interfaces:** `buildTodos` gains `PaydayState? payday` and `SavingsTargetState? savingsTarget`. These are small records defined in `todos.dart`: `(DateTime payday, bool distributed)` and `(int targetKurus, int savedKurus, String label)`.

**To-do order:**
1. `Gelirini ekle`.
2. `Maaşı dağıt`, once payday has passed and the month is not distributed.
3. The card minimums.
4. The loans.
5. `Acil fona ₺X ayır` or `Hedeflere ₺X ayır`.
6. `Bu ay açık var`.

**Payday screen:**
- Title `Maaşı dağıt`, then the income `MoneyText`.
- The split rows as in the Plan card. The share row has an editable amount, prefilled with the share and clamped to 0..`income`.
- The destination label and `Onayla`.
- On confirm: write the settings from Global Constraints, pop, and show the toast `Plan kaydedildi`.

- [ ] **Step 1: Write the failing tests.**
  - **Todos:**
    - Payday 15 with today the 15th and not distributed: with an income rule set, the first item is `Maaşı dağıt`.
    - Today the 14th: no payday item.
    - A savings target of 100000 with 40000 saved shows `Acil fona ₺600,00 ayır`. Once 100000 is saved it is gone.
  - **Payday:**
    - Income 5000000, required 1000000, emergency 0 (step 2).
    - Onayla writes `plan.savingsTarget.2026-11` with the share and `plan.distributedMonth` `2026-11`.
    - The Özet to-do `Maaşı dağıt` disappears.
    - With step 3 (card debt), confirming writes `debt.extraKurus`.
  - **Next month:** advancing `todayProvider` to 2026-12-15 brings `Maaşı dağıt` back.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test --timeout 60s` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(plan): Maaşı dağıt flow and payday to-dos`.

---

### Task 6: Purchase queue and lessons

**Files:**
- Create: `lib/features/plan/queue_screen.dart`, `lib/features/plan/lessons_screen.dart`, `lib/features/plan/lessons.dart` (content)
- Modify: `lib/app/router.dart`
- Test: `test/features/plan/queue_screen_test.dart`, `test/features/plan/lessons_test.dart`

**Queue screen:**
- An `Ekle` button opens a sheet with `Ne almak istiyorsun?` (name) and `Tutar`.
- Each row shows name, amount, `En erken <Ay YYYY>` (or `12 aydan sonra`), plus `Önce acil fon` when it applies.
- While waiting, the row shows `N gün kaldı` (muted). When ready, it shows three buttons: `Aldım`, `Ertele`, `Vazgeçtim`.
  - `Aldım` calls `showExpenseEntry(context, initial: ExpenseDraft(amount, description: name))`. Add an `initial` parameter to `showExpenseEntry` if it is missing; the edit path already uses one internally. After a save, `decideQueueItem('bought')`.
  - `Ertele` and `Vazgeçtim` each show a toast with Geri al.
- At the bottom, `Vazgeçtiklerim · ₺total` expands to the dropped items.

**Lessons:**
- 10 one-screen cards in a `PageView` with a dot indicator.
- Each card has a title and a body of 2–4 short sentences, in plain Turkish, factual, with no investment advice. Lesson topics in order, each with its key point:
  1. `Asgari ödeme tuzağı`: paying only the minimum stretches the debt over months and the interest piles up. Show the user's own trap numbers when a card exists.
  2. `Akdi ve gecikme faizi`: the rates that apply to the unpaid part, and the late rate when even the minimum is missed.
  3. `KKDF ve BSMV`: the taxes added on top of the interest. This is why the effective rate is higher.
  4. `Kesim ve son ödeme günü`: a purchase right after the closing day gives the longest interest-free time.
  5. `Taksitin gerçek maliyeti`: instalments lower the monthly amount but tie up future months.
  6. `Önce acil fon`: why a 1-month buffer comes before extra debt payments.
  7. `Çığ mı Kartopu mu`: Çığ saves interest; Kartopu gives early wins.
  8. `50/30/20`: needs, wants, and saving or extra debt.
  9. `Enflasyon ve birikim`: idle cash loses value. Keep this to the fact only, with no product suggestion.
  10. `KMH riski`: the overdraft accrues daily interest plus taxes.
- The last card has a `Plan'a dön` button.

- [ ] **Step 1: Write the failing tests.**
  - **Queue:**
    - An item added today shows `30 gün kaldı`.
    - An item added 31 days ago shows the three buttons.
    - Vazgeçtim moves it to Vazgeçtiklerim, and Geri al restores it.
    - Aldım opens `Harcama gir` with the amount prefilled.
  - **Lessons:** there are 10 pages. Swiping reaches `KMH riski`. Lesson 1 shows `14 ay` with the user card.
  - **Layout:** no overflow at 360 for either screen.
- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test --timeout 60s` and `flutter analyze` are clean.
- [ ] **Step 5:** Commit `feat(plan): purchase queue and lessons`.

---

### Task 7: Visual check

- [ ] **Step 1:** Golden screenshots of Birikim, Plan, Maaşı dağıt, Alım sırası and Dersler, at 390 and 1440, light and dark, with the user case. Compare them with the canvas boards `V-Savings`, `V-Plan`, `V-Payday` and `V3-Queue`.
- [ ] **Step 2:** `flutter build web`. In Chrome: Ayırdım then Geri al, add a queue item, and use the strict switch.
- [ ] **Step 3:** Report. The phone install brings the v4 migration; back up first with the debug-APK approach in the memory note.
