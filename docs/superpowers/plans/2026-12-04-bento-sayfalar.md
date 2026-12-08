# Bento Pages Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move Hareketler, Cüzdan, Bütçe, Tekrarlayanlar and Ayarlar onto tiles on phone and web, with the intro, as spec section 7 describes. Layouts and lists stay as they are.

**Architecture:**
- Plan 2's tile helpers (`_Head`, `_Link`, `_TileButton`) and `PendingTile` become shared, so every page builds its tiles the same way.
- `MoveList` and `MoveTable` gain an inner-card variant, so a list can sit inside a tray.
- Each page then swaps `MCard`s and loose figures for `Tile` / `InnerCard` and gives its tiles intro orders.
- `ScreenFrame` already hosts the intro on every tab and web page. The phone's Tekrarlayanlar and Ayarlar are sheet pages: there is no `EntranceHost` there, so their tiles show at rest, and the sheet's own motion stays.

**Tech Stack:** Flutter 3.50.1, `material_ui`, Riverpod. No new package, no schema change.

**Spec:** `docs/superpowers/specs/2026-12-04-bento-canlilik-design.md`, section 7 (and 2, 4, 5, 8). Earlier plans: `docs/superpowers/plans/2026-12-04-bento-temel.md` and `docs/superpowers/plans/2026-12-04-bento-ozet.md` (both done).

## Global Constraints

- **Rules from earlier stages still hold:**
  - `material_ui` only. Lucide icons only through `Lu`. Touch targets at least 44 px.
  - Hidden amounts show no digit.
  - No overflow at 320×640 with text scale 1.6.
  - Every data change offers undo. Haptics only through `Haptics`.
- **Motion values:** every duration and curve is a `Motion` constant from `docs/design/hareket.md`. A new value is written there first.
- **Motion rules:**
  - A tile never reacts to hover itself.
  - Nothing loops.
  - After the intro, nothing moves.
- **Intro replays (spec 2, 5):**
  - Changing the month, filter, search, Cüzdan part or kind filter never replays the intro.
  - Such changes keep today's motion: `AnimatedRows`, `RollingFigure`, the Cüzdan part cross-fade, `Unfold`.
- **Intro orders:**
  - Each page's tiles get `order` in reading order (top to bottom, then left to right), starting at 0.
  - Titles, month switchers, segmented controls and action buttons get no order.
  - Orders past `Motion.introMaxOrder` share the cap; that is expected.
- **`TilePair`:** nothing inside a `TilePair` may use a `LayoutBuilder`, because `IntrinsicHeight` cannot measure one. This includes a `TileHead` with a trailing widget.
- **What stays as it is (spec 2):**
  - Sheets for entering or editing, details sheets, and Ayarlar's sub-pages (Görünüm, Genel, …).
  - `MCard` stays wherever this plan does not name it.
- **Empty states:** they sit inside their tile (spec 7). A tile never disappears just because it has no data.
- **Full-page routes:** stay non-opaque. `TickerMode` is the "page shown" signal that `ScreenFrame` reads.
- **Formatting and tests:**
  - Run `dart format` only on the files you changed.
  - Test with `flutter test -r failures-only 2>&1 | tail -30`.
- **Existing tests:**
  - They pass unchanged unless a task names them.
  - A test that finds `MCard` to measure a page's list is changed to find `InnerCard` in the task that moves that list. Each task lists those tests.

## Review Focus

1. **Searching all time** lists thousands of rows.
   - Expected: the page stays lazy. Each month is its own tray tile, a separate `ListView` child with no intro order.
   - Pinned by: Task 2, test `all-time search keeps months as separate tiles`.
2. **The Cüzdan card panel** opens and closes inside its tray.
   - Expected: the tray folds with the panel (`_panelController`), and no empty grey strip stays when no card is selected.
   - Pinned by: Task 3, test `no tray shows when no card is open`.
3. **A category with spending but no limit**, and a month with no limits at all.
   - Expected: Bütçe still shows the "Bütçesiz" tray, with a sentence and a "Bütçe koy" for each category, and no total tile.
   - Pinned by: Task 4, tests `no limits: a sentence and Bütçe koy in the tray`, `Bütçe koy opens that category's limit`.
4. **Tekrarlayanlar in a phone sheet**:
   - Expected: tiles show at rest (no host). Confirming the last pending row folds the strip away inside the sheet.
   - Pinned by: Task 5, tests `in a sheet the tiles rest`, `confirming the last pending row folds the strip`.
5. **Large text in half tiles** (Bütçe category pairs, Tekrarlayanlar figures):
   - Expected: no overflow at 320×640 with text scale 1.6.
   - Pinned by: the `no overflow at 320 px and text scale 1.6` test in Tasks 4 and 5.

---

### Task 1: Shared tile parts, inner lists, pending tile

**Files:**
- Create `lib/features/tile_parts.dart`:
  - Move `_Head`, `_Link` and `_TileButton` out of `home_tiles.dart` and make them public as `TileHead`, `TileLink` and `TileButton`.
  - Copy their doc comments, including the note that a `TileHead` with a trailing widget uses a `LayoutBuilder` and must stay out of a `TilePair`.
- Create `lib/features/recurring/pending_tile.dart`: move `PendingTile` and `_ConfirmButton` here from `home_tiles.dart`.
- Modify `lib/features/home/home_tiles.dart` and `home_screen.dart`: use the moved parts.
- Modify `lib/features/ledger/move_row.dart` (`MoveList`) and `lib/features/ledger/move_table.dart` (`MoveTable`).
- Tests:
  - `test/features/ledger/move_row_test.dart`.
  - Move the `PendingTile` group from `test/features/home/home_tiles_test.dart` to the new `test/features/recurring/pending_tile_test.dart`.

**Interfaces — Produces:**
- `TileHead(String title, {Widget? trailing})`.
- `TileLink(String label, {required VoidCallback onTap})`.
- `TileButton(String label, {required VoidCallback onTap})`.
- `PendingTile({required List<MoveView> views, double gap = 0, int? order})`. It behaves as it does today.
- `MoveList(rows, {identity, bool inner = false})` and `MoveTable(rows, {required onOpen, bool inner = false})`:
  - With `inner`, the `MCard` becomes an `InnerCard(padding: EdgeInsets.zero)`.
  - The rows, dividers and table header stay the same.

- [ ] **Step 1: Write the failing tests:**
  - `an inner list sits on an InnerCard`: `MoveList([...], inner: true)` finds one `InnerCard` and no `MCard`.
  - `an inner table sits on an InnerCard`: the same for `MoveTable`.
- [ ] **Step 2:** Run `flutter test test/features/ledger/move_row_test.dart`. It should FAIL because the `inner` parameter does not exist yet.
- [ ] **Step 3:** Implement and move the parts. Do not change behaviour.
- [ ] **Step 4:** Run `flutter test test/features/home test/features/ledger test/features/recurring`. Everything should PASS, including the moved `PendingTile` tests.
- [ ] **Step 5:** Commit `refactor: shared tile parts, inner lists` (together with this plan).

### Task 2: Hareketler on tiles

**Files:**
- Modify `lib/features/moves/moves_screen.dart` and `lib/features/recurring/upcoming.dart`.
- Tests:
  - `test/features/moves/moves_test.dart` and `test/features/moves/moves_wide_test.dart`.
  - Existing tests that measure `MCard` (`moves_test.dart:144`, `:625`) switch to `InnerCard`.

**Interfaces — Consumes:** `TileHead`, `MoveList(inner:)`, `MoveTable(inner:)` (Task 1).

**What it looks like:**
- **Phone:**
  - The title row and `_MonthBar` stay as they are.
  - **Controls tray** (`Tile(kind: tray, order: 0)`, `Key('movesControls')`): holds the search field, the scope switch (only while searching) and the filter. They keep their current one-row and stacked arrangements.
  - **Upcoming tray** (order 1): `UpcomingGroup` becomes a tray tile.
    - Head: `TileHead('Yaklaşan · ${shortDate(day)}', trailing: 'yarın' when it applies)`.
    - Rows: in one `InnerCard`, each still at 0.55 opacity.
    - The dashed border goes, and `_DashedBorder` is deleted.
  - **Days tray** (order 2, `Key('movesDays')`): one tray for all the days.
    - Each day keeps its `_GroupHeader`, followed by its rows in `MoveList(inner: true)`, or `MoveTable(inner: true)` on the wide table.
    - The `AnimatedRows` over the groups and the current `identity` stay as they are.
    - The empty states (`_buildEmpty`) are drawn inside this tray, with the same messages and actions.
- **Web:**
  - Same structure.
  - On top: a white `Tile(order: 0, key: Key('movesTotals'))`, the **Net / Gelen / Giden** strip. It shows three figures side by side, each a `RollingFigure` with a muted 12 px label:
    - Net: `money(income − expense)`, with `plusSign` when positive.
    - Gelen: in `c.income`.
    - Giden: shown as `money(−expense)`.
  - The strip replaces `_MonthBar` on the web, which today only shows the totals there.
  - Orders then run: controls 1, upcoming 2, days 3. `MoveTableHeader` moves inside the days tray, above the first group.
- **All-time search:**
  - Each month group is its own tray tile (`Key('monthTray-$label')`), with no order. Each is a separate `ListView` child, so the list stays lazy.
  - The rows inside are not animated, as today.

- [ ] **Step 1: Write the failing tests:**
  - **Phone** (`moves_test.dart`):
    - `controls, upcoming and days sit in trays`: the `TileKind` of `movesControls` and `movesDays` is `tray`, and the search field is a descendant of `movesControls`.
    - `each day's rows sit on an inner card`: two days give two `InnerCard`s inside `movesDays`.
    - `upcoming is a tray without a dashed border`: `Yaklaşan · …` sits inside a `Tile` of kind `tray`, and no `CustomPaint` uses `_DashedBorder` (find by `Key('upcomingTray')`).
    - `the empty state sits in the days tray`: a filter with no match shows `Bu ayda gider yok.` inside `movesDays`.
    - `tiles enter in reading order`: on the lively intro, at 100 ms `movesControls` is more opaque than `movesDays`.
    - `a filter change does not replay the intro`: after settling, tap `Gider`, then pump 16 ms. No `Opacity` below 1 wraps `movesDays`.
    - `no overflow at 320 px and text scale 1.6`.
  - **Web** (`moves_wide_test.dart`):
    - `the totals strip shows Net, Gelen and Giden`: with income ₺42.000 and expense ₺11.000, it shows the labels `Net`, `Gelen` and `Giden` and the figures `+₺31.000`, `+₺42.000` and `−₺11.000`.
    - `the strip is first, then the controls`: `movesTotals.bottom` is above `movesControls.top`.
    - `hidden amounts show no digit in the strip`.
    - `all-time search keeps months as separate tiles`: searching "Kayıt" over all time across two months gives two `monthTray-…` tiles, and none of them is wrapped in an `Enter`.
- [ ] **Step 2:** Run `flutter test test/features/moves`. The new tests should FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/moves test/features/recurring`. Everything should PASS.
- [ ] **Step 5:** Commit `feat(moves): Hareketler on tiles`.

### Task 3: Cüzdan on tiles

**Files:**
- Modify:
  - `lib/features/wallet/cards_section.dart`
  - `lib/features/wallet/accounts_section.dart`
  - `lib/features/debts/debts_section.dart`
  - `lib/features/wallet/wallet_screen.dart`
- Tests:
  - `test/features/wallet/cards_test.dart`, `test/features/wallet/accounts_test.dart`, `test/features/debts/debts_test.dart`, `test/features/wallet/wallet_wide_test.dart`.
  - Existing tests that measure `MCard` (`cards_test.dart:464`, `:592`, `accounts_test.dart:285`) switch to `InnerCard`.

**Interfaces — Consumes:** `TileHead`, `MoveList(inner:)` (Task 1).

**What it looks like:**
- **Kartlar** (spec: "Kart yığını ve hareketleri aynen kalır"):
  - The figures and the `CardStack` stay without a surface. They come in together as `Enter(order: 0)`.
  - **Phone:** the open panel (swatches and `_CardPanel`) sits in one `Tile(kind: tray, order: 1, key: Key('cardTray'))`. The tray lives inside the `_panelController` fold, so it opens and closes with the panel.
  - **Side by side (web):** the panel's column is that tray, and it is always shown.
  - Inside `_CardPanel`, these become `InnerCard`s:
    - the debt/limit `MCard`;
    - the dates `MCard`;
    - each `_OngoingCard`;
    - the "Bu karttan" list (`MoveList(inner: true)`) and its empty `MCard`.
  - The `WaveMember` timings and the buttons stay unchanged.
  - With no cards, the existing `EmptyState` is drawn inside a tray tile (order 0).
- **Hesaplar:** one `Tile(kind: tray, order: 0, key: Key('accountsTray'))` holds:
  - the `Toplam bakiye` figure and the `Aktar` button, in the row they are in today;
  - below them, the rows in one `InnerCard`.
- **Borçlar:**
  - One `Tile(kind: tray, order: 0, key: Key('debtsTray'))` holds `Kalan borç`, then each loan and debt `_Entry` on its own `InnerCard` instead of an `MCard`, 10 px apart.
  - The empty state is drawn inside the tray.

- [ ] **Step 1: Write the failing tests:**
  - `the open card's panel sits in a tray`: select `max`. `cardTray` is `tray`, and `Hesap kesim` is inside an `InnerCard` within it.
  - `no tray shows when no card is open`: at rest with nothing selected, `cardTray` is absent or has a height of 0.
  - `closing a card folds the tray with the panel`: deselect, pump `Motion.fold ~/ 2`. The tray's height is between 0 and its open height. After settling it is gone.
  - `the stack enters first`: on the lively intro at 100 ms, the stack's `Enter` is more opaque than `cardTray`, with a card already selected via `walletViewProvider`.
  - `accounts sit in a tray with an inner list`: `Toplam bakiye` and every account name are inside `accountsTray`, and the names sit in one `InnerCard`.
  - `debts sit in a tray, each on an inner card`: two debts give two `InnerCard`s inside `debtsTray`.
  - `no cards: the empty state sits in a tray`.
  - `switching parts does not replay the intro`: after settling, switch to Hesaplar and pump 16 ms. No `Opacity` below 1 wraps `accountsTray` except the part cross-fade's.
  - `web: the panel tray stands beside the stack` (in `wallet_wide_test.dart`).
  - `no overflow at 320 px and text scale 1.6` (Hesaplar, and an open card).
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/wallet test/features/debts`. Everything should PASS.
- [ ] **Step 5:** Commit `feat(wallet): Cüzdan on tiles`.

### Task 4: Bütçe on tiles

**Files:**
- Modify `lib/features/budget/budget_screen.dart`.
- Tests:
  - `test/features/budget/budget_test.dart` and `test/features/budget/budget_wide_test.dart`.
  - `budget_wide_test.dart:27` finds the line cards by `MCard`; it switches to `BudgetCategoryTile`.

**Interfaces — Consumes:** `TileHead`, `TileButton`, `TilePair`, `MeterRing`, `MeterBar`, `budgetInk`, `budgetBar`, `budgetLeftText`, `lacksLimit`, `spentProvider`.

**Interfaces — Produces:** `BudgetCategoryTile({required BudgetLine line, required AppPrefs prefs, required VoidCallback onTap, bool half = false, int? order})`. It uses no `LayoutBuilder`, because it sits in `TilePair`s.

**What it looks like:**
- **Total tile:** replaces the dark `_TotalPanel` (benim kararım: Özet dropped the dark hero card too).
  - It is a white `Tile(order: 0, key: Key('budgetTotal'))`, with the same content:
    - `Harcanan`;
    - the 36 px `RollingFigure` and `/ limit`;
    - a `MeterBar` 10 px high (`Key('budgetTotalBar')`, danger when over);
    - the note `Taksitler ve tekrarlayanlar dahildir.`
  - It appears only when at least one limit exists.
- **Category tile:** a tray tile, pressable, that opens `limitPage`. It contains:
  - the name (15 px, w500, one line);
  - a `MeterRing` (size 56, stroke 6, `budgetBar(state)`, `index` = its place);
  - next to the ring, `spent` in `budgetInk` and `/ limit` in muted text, scaled down as one;
  - below, `budgetLeftText` in `budgetInk`.
- **Bütçesiz tray** (`Key('unbudgetedTray')`, kind tray):
  - Head: `TileHead('Bütçesiz')`.
  - Rows: in one `InnerCard`. Each row shows the category name, the month's spending muted (`money(spent)` when above 0), and a `TileLink('Bütçe koy')` that opens `limitPage(category.id, viewed)`.
  - It appears whenever `categories.any(lacksLimit)`. This replaces the `Sınır ekle` button.
  - With no limits at all, the sentence `Harcamalara sınır koy, ilerlemesi burada görünsün.` sits above the rows. This replaces the old `EmptyState`.
- **Phone:**
  - Order: total, then category tiles in pairs (`TilePair`, `half: true`; an odd one takes the full row), then the Bütçesiz tray.
  - The intro runs in reading order.
- **Web:**
  - `Row(start)`: on the left, `Expanded(flex: 9)` holds the total, then the categories as a 3-column grid. On the right, `Expanded(flex: 3)` holds the Bütçesiz tray.
  - The grid is built from rows of three `Expanded`, with tiles top-aligned at their own heights.
  - Orders: total 0, Bütçesiz 1, then the categories from 2, row by row.
  - Below 760 px of content, it uses the phone order.

- [ ] **Step 1: Write the failing tests:**
  - **Phone** (`budget_test.dart`):
    - `each category is a tray tile with a ring`: three limits give three `BudgetCategoryTile`s, each of kind tray with one `MeterRing`.
    - `categories come in pairs`: the first two tiles share a `top`, and the third starts lower at full width.
    - `an over category says by how much`: Yemek, ₺1.300 spent of ₺1.000, shows `₺300 aştı` in `c.danger`.
    - `the total tile is white with a bar`: `budgetTotal` is `TileKind.plain`, and `budgetTotalBar` exists.
    - `Bütçesiz lists categories without a limit`: Ulaşım without a limit and ₺450 spent shows `Ulaşım`, `₺450` and `Bütçe koy` inside `unbudgetedTray`.
    - `Bütçe koy opens that category's limit`: tapping it shows the sheet `Bütçe sınırı` with `Ulaşım` in its header.
    - `no limits: a sentence and Bütçe koy in the tray`: no `budgetTotal` is shown, the sentence is shown, and one `Bütçe koy` appears per expense category.
    - `hidden amounts show no digit`.
    - `a month change does not replay the intro`: after settling, step to the previous month and pump 16 ms; no tile is wrapped in an `Opacity` below 1.
    - `no overflow at 320 px and text scale 1.6`.
  - **Web** (`budget_wide_test.dart`):
    - `three category columns beside Bütçesiz`: at 1280 wide, the first three category tiles share a `top`, `unbudgetedTray.left` is greater than the third tile's `right`, and `unbudgetedTray.top == budgetTotal.top`.
    - `a narrow web page stacks like the phone`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implement. Delete `_LineGrid`, `_LineRow` and `_TotalPanel` once nothing uses them.
- [ ] **Step 4:** Run `flutter test test/features/budget test/features/home`. Everything should PASS; Özet's `BudgetTile` must be unaffected.
- [ ] **Step 5:** Commit `feat(budget): Bütçe on tiles`.

### Task 5: Tekrarlayanlar on tiles

**Files:**
- Modify `lib/features/recurring/rules_page.dart` and `lib/features/recurring/rule_table.dart` (adds `inner`).
- Tests: `test/features/recurring/rules_test.dart` and `test/features/recurring/rules_wide_test.dart`; move `_LivePending` to `test/support/recurring.dart`.

**Interfaces — Consumes:** `PendingTile` (Task 1), `TilePair`, `TileHead`, `pendingProvider`, `lookupProvider`, `moveView`.

**What it looks like** (same in the sheet and on the web page):
- **Top:** `PendingTile(order: 0, views: pending, gap: Gaps.tile(context))`, built from `pendingProvider` the way Özet builds it.
  - Like Özet, the body keeps the slot once anything waited, so the last row folds away.
- **Figures:** a `TilePair` of two white half tiles (orders 1 and 2), `Aylık sabit gider` and `Aylık düzenli gelir`.
  - Each holds the `Figure` and its `yılda …` line, as today.
  - `Figure` uses no `LayoutBuilder`; keep it that way.
- **Rules tray** (`Tile(kind: tray, order: 3, key: Key('rulesTray'))`). It holds, in this order:
  - the kind filter;
  - the rules in one `InnerCard`. The phone keeps today's rows; on the web from 620 px, the `RuleTable` goes inside the `InnerCard` instead of its own `MCard`, and `RuleTable` gains `inner` like `MoveTable`;
  - the `Yeni tekrarlayan` button at the bottom.
- **No rules:** `Henüz tekrarlayan kaydın yok.` and the button sit inside the tray, and the figures are not shown.
- **Phone:** this is a sheet page, so no intro plays. That is expected.

- [ ] **Step 1: Write the failing tests:**
  - `waiting records lead the page`: one pending record shows `Onay bekleyenler` above `Aylık sabit gider`.
  - `confirming the last pending row folds the strip`: use a live pending fake (the `_LivePending` pattern from `home_test.dart`; move it to `test/support/recurring.dart` as `LivePending`). Tap `confirm-p1` and pump `Motion.fold ~/ 3`: the strip is still present. After settling it is gone.
  - `rules sit on an inner card in a tray`: `rulesTray` is `tray`, and every rule key `rule-…` is inside one `InnerCard`.
  - `figures are white half tiles side by side`.
  - `no rules: the sentence and the button sit in the tray`.
  - `in a sheet the tiles rest`: open `rulesPage()` on the phone and pump 16 ms. No `Opacity` below 1 wraps `rulesTray`.
  - `web: the table sits on an inner card` (`rules_wide_test.dart`).
  - `web: tiles enter in reading order`.
  - `no overflow at 320 px and text scale 1.6`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implement. Use `LivePending` in `home_test.dart` as well.
- [ ] **Step 4:** Run `flutter test test/features/recurring test/features/home`. Everything should PASS.
- [ ] **Step 5:** Commit `feat(recurring): Tekrarlayanlar on tiles`.

### Task 6: Ayarlar on tiles

**Files:**
- Modify `lib/features/settings/settings_page.dart` and `lib/features/settings/setting_row.dart`.
- Tests: `test/features/settings/settings_test.dart` and `test/features/settings/settings_wide_test.dart`.

**What it looks like:**
- Each group becomes `Tile(kind: tray, order: i, key: Key('settingsGroup-$title'))`, containing:
  - `TileHead(title)`;
  - the rows in one `InnerCard(padding: EdgeInsets.zero)`.
- `SettingTitle` and `SettingCard` stay for the sub-pages that use them. The root page no longer uses them.
- The web keeps its columns (`Wrap`, at least 340 px each), and the space between columns becomes `Gaps.tile(context)`.
- **Phone:** this is a sheet page, so no intro plays.

- [ ] **Step 1: Write the failing tests:**
  - `each group is a tray with its rows on an inner card`: `Uygulama`, `Kayıtlar`, `Cüzdan` and `Veri` each have a `settingsGroup-…` tray, and `Görünüm` is inside the `Uygulama` tray's `InnerCard`.
  - `web: groups enter in reading order`.
  - `sub-pages keep their look`: `Görünüm` still shows its `SettingCard`.
  - `no overflow at 320 px and text scale 1.6`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/settings`. Everything should PASS.
- [ ] **Step 5:** Commit `feat(settings): Ayarlar on tiles`.

### Task 7: Sidebar pill and text size

**Files:** modify `lib/app/web_shell.dart`; test `test/app/web_shell_test.dart`.

The pill measures its item once. When the text scale changes, the items grow and the pill no longer fits (plan 1, deferred).

- [ ] **Step 1: Write the failing test** `the pill follows a text size change`: pump at text scale 1, then at 1.4 with the same page. The pill's rect equals the selected item's rect within 1 px.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implement: measure again on `didChangeDependencies`, when `MediaQuery.textScalerOf` changes.
- [ ] **Step 4:** Run the sidebar tests. They should PASS.
- [ ] **Step 5:** Commit `fix(web): sidebar pill follows text size`.

### Task 8: Whole suite, docs

- [ ] **Step 1:** Run `flutter analyze` (expect no issues) and `flutter test -r failures-only 2>&1 | tail -30` (expect every test to pass).
- [ ] **Step 2:** Under "Canlılık" in `docs/design/hareket.md`, add one line: sheet pages (the phone's Tekrarlayanlar and Ayarlar) play no intro; the sheet's own motion is enough.
- [ ] **Step 3:** Commit `docs: intro in sheet pages`.
