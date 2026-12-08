# Web İskeleti Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every web page sits in one skeleton: a flexible main area and a side column that stays in view. No holes, and no width changes between tabs.

**Architecture:**
- `ScreenFrame` gains an optional `side` list.
- When a page has two panes, the frame draws two scroll views side by side under the shared `EntranceHost`:
  - The main area scrolls with the page.
  - The side column scrolls on its own only when it is taller than the window.
- Each page decides with `ScreenFrame.twoPanes(context, box)`. Under 840 px it hands the frame its stacked order (today's order), so the phone and the narrow web are unchanged.
- Intro orders stay explicit numbers per page. They follow the spec's alternating rule.

**Tech Stack:** Flutter 3.50.1, Riverpod 3, existing design parts (`Tile`, `InnerCard`, `TilePair`, `Enter`, `Gaps.tile`, `TileHead`, `Figure`).

**Spec:** `docs/superpowers/specs/2026-12-04-web-iskelet-design.md`

## Global Constraints

- **Phone:** nothing changes, and no phone test changes.
- **Two panes:**
  - They start at **840 px** of content: `ScreenFrame.contentWidth`, which is capped at 1200.
  - The side column is `(0.3 × content).clamp(300, 360)` px wide.
  - The gap is `Gaps.tile(context)`.
- **The side column stays in view.** Only the main area scrolls with the page. The side column scrolls by itself when it is taller than the window.
- **Intro order:**
  - It alternates main 1st, side 1st, main 2nd, side 2nd, and so on. A longer pane's extra tiles follow in order.
  - Tiles side by side inside one pane each take their own step, left to right.
  - No order is skipped or repeated.
- **No hole:** inside a pane, each tile's top is the previous tile's bottom plus the gap.
- **User rules:**
  - Tiles never move on hover.
  - No pulse or looping decoration.
  - Hidden amounts show no digit.
  - No `LayoutBuilder` inside a `TilePair`.
- **Process:**
  - Separate commits on `yeniden-tasarim`. No push.
  - Never commit `bento-ui-motion-grid/`.
  - Never run `flutter install`; use `adb install -r`.

## Review Focus

1. **Resizing the window across 840 px.**
   - Expected: page state survives the switch between stacked and panes: the search text on Hareketler, the open card on Cüzdan, the Bütçe month.
   - Pinned by: Task 3 `resizing across 840 keeps the search`, Task 4 `resizing across 840 keeps the open card`.
2. **Tapping the open tab again with two panes.**
   - Expected: both panes scroll back to the top, and the intro plays once.
   - Pinned by: Task 1 `a tab reselect scrolls both panes to the top`.
3. **A side column taller than the window** (Bütçesiz with many categories; Özet on a short window).
   - Expected: it scrolls by itself, with no overflow at 1110×600 and text scale 1.6.
   - Pinned by: Task 1 `a tall side column scrolls on its own`, and each page's overflow test.
4. **Dark theme and hidden amounts in the new tiles** (Bu ay, the Bütçe intro tile, the Görünüm tile).
   - Expected: no digit while hidden.
   - Pinned by: Task 3 `hidden amounts: Bu ay shows no digit`, Task 5 `hidden amounts show no digit on panes`.
5. **A past month on Özet with two panes.**
   - Expected: Son hareketler takes the full main width, and no empty slot stays in the side column.
   - Pinned by: Task 2 `a past month: Son hareketler spans the main area`.

---

### Task 1: ScreenFrame panes

**Files:**
- Modify `lib/features/screen_frame.dart`.
- Test `test/features/screen_frame_test.dart`.

**Interfaces:**
- **Produces:**
  - `ScreenFrame({required List<Widget> children, List<Widget>? side})`. With `side`, it draws two panes.
  - `static bool twoPanes(BuildContext context, BoxConstraints box)`: `context.isWide && contentWidth(context, box) >= 840`.
  - `static double sideWidth(double content)`: `(content * 0.3).clamp(300, 360)`.
  - The keys `Key('mainPane')` and `Key('sidePane')` on the two scroll views.

- [ ] **Step 1: Write the failing tests** in `screen_frame_test.dart`, in a new group `panes`. Pump the frame wide (use `WideLayout(allowed: true)` and a 1280×800 view, as `test/support/web.dart` does), with `side` holding two `Tile`s.
  - `the side column is 360 at 1200 of content and 300 at 840`: check `t.getSize(find.byKey(Key('sidePane'))).width` at view widths that give 1200 and 840 of content.
  - `the main area scrolls and the side stays`: put 3000 px of main content and scroll the main pane by 400. The side pane's first tile keeps its `dy`.
  - `a tall side column scrolls on its own`: put 2000 px of side content. Dragging over the side pane moves the side tile and leaves the main tile in place.
  - `a tab reselect scrolls both panes to the top`: scroll both, call `tabReselectProvider.notifier.tap(...)` the same way the existing reselect test does, `pumpAndSettle`, then check that both first tiles are back at their start `dy`.
  - `the intro plays across both panes`: right after the show, a main tile with order 0 and a side tile with order 1 both sit under `Opacity < 1`. They settle to 1.
- [ ] **Step 2:** Run `flutter test test/features/screen_frame_test.dart`. Expected: the new tests FAIL, because `side` is not defined.
- [ ] **Step 3: Implement.**
  - With `side`, build a `Row` under the existing `EntranceHost`:
    - `Expanded(ListView(key: mainPane, controller: _scroll, padding: left inset, top 16, gap/2 right, bottom 24))`.
    - A side `SizedBox(width: sideWidth(content), child: ListView(key: sidePane, controller: _sideScroll, padding: top 16, right inset, bottom 24))`.
    - The insets keep the content centred at `contentWidth`.
  - `_toTop` scrolls both controllers.
  - Without `side`, nothing changes.
- [ ] **Step 4:** Run `flutter test test/features/screen_frame_test.dart`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(web): ScreenFrame panes`.

### Task 2: Özet on panes

**Files:**
- Modify `lib/features/home/home_screen.dart` (`_gridOf` becomes panes).
- Modify `lib/features/home/home_tiles.dart` (NextTile amounts, WhereTile bars).
- Test `test/features/home/home_wide_test.dart`.

**Interfaces:**
- **Consumes:** Task 1 `ScreenFrame(side:)`, `twoPanes`, `sideWidth`.
- The tiles keep their constructors. Only `order` values and the `half`, `large` and `count` arguments change.

- [ ] **Step 1: Write the failing tests** in `home_wide_test.dart`, replacing the grid tests that assume rows:
  - **`panes: the month, the pair and Nereye gitti left; the wallet and next right`** (1280×2400, `waitingAndNext()`):
    - MonthTile, BudgetTile, TodayTile and WhereTile sit inside `mainPane`.
    - AccountsTile, CardsTile, PendingTile and NextTile sit inside `sidePane`.
    - BudgetTile and TodayTile share a top and a height.
    - Inside each pane, each tile's top is the previous tile's bottom + 12.
  - **`panes: intro order alternates`:**
    - Month 0, Accounts 1, Budget 2, Today 3, Cards 4, Where 5, Pending 6, Next 7.
    - The orders are unique.
  - **`a past month: Son hareketler spans the main area`:**
    - Go to the previous month.
    - TodayTile's width equals MonthTile's width.
    - There is no BudgetTile, PendingTile or NextTile.
  - **`Sıradaki amounts end at the tile's right edge`:** in NextTile, each amount's right edge = the tile's right edge − 18 (tile padding), within 1 px.
  - **`Nereye gitti bars span the row`:** in WhereTile, each `MeterBar`'s right edge equals the right edge of its row's amount text, within 1 px.
  - **Keep:**
    - `a narrow web page falls back to the phone order` at 800.
    - `a narrow web page enters in reading order`.
    - The overflow tests. Add 1110×600 at scale 1.6 to them.
- [ ] **Step 2:** Run `flutter test test/features/home/home_wide_test.dart`. Expected: the new tests FAIL.
- [ ] **Step 3: Implement.**
  - **In `HomeScreen`:**
    - On the wide layout, use `LayoutBuilder` → `ScreenFrame.twoPanes`.
    - **Panes:**
      - Main: `[month, TilePair(start: budget, end: today) or today alone in a past month, where]`.
      - Side: `[accounts, cards, pending slot, next]`.
    - **Stacked:** today's `_stacked`.
    - Orders for panes follow the test above. The stacked orders stay as they are.
    - `_gridOf` and its `row` / `column` helpers go.
    - The banner stays above the main pane.
  - **NextTile:** the amount's text aligns to the end of the full remaining width (`Expanded` + `TextAlign.end`), not a `Flexible` that hugs the middle.
  - **WhereTile:** each bar spans the whole row, not a fixed fraction of it.
- [ ] **Step 4:** Run `flutter test test/features/home`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(home): Özet on panes`.

### Task 3: Hareketler on panes

**Files:**
- Modify `lib/features/moves/moves_screen.dart`.
- Test `test/features/moves/moves_wide_test.dart`.

**Interfaces:**
- **Consumes:** Task 1.
- **Produces:** the private `_MonthFigures` tile with `Key('movesMonth')`. It replaces `_TotalsStrip`, with Net, Gelen and Giden stacked as `RollingFigure`s.
  - Its title is `Bu ay` for the current month, else `viewed.title`.

- [ ] **Step 1: Write the failing tests** (1280×900):
  - **`panes: controls and days left, Bu ay and Yaklaşan right`:** `movesControls` and `movesDays` are in `mainPane`; `movesMonth` and `upcomingTray` are in `sidePane`.
  - **`Bu ay names a past month`:** after "Önceki ay", the tile reads `Kasım 2026`.
  - **`resizing across 840 keeps the search`:**
    - Type `kayıt` at 1280.
    - Resize to 1000×900: content 952, still panes. Then resize to 900×900: content 852, panes. Then 860×900: content 812, stacked.
    - The `TextField` still holds `kayıt`.
  - **`hidden amounts: Bu ay shows no digit`.**
  - **`panes: intro order`:** controls 0, Bu ay 1, days 2, Yaklaşan 3 (when present).
    - Without Yaklaşan: days 2, and nothing at 3.
  - **Replace** the `totals strip` group's tests with the Bu ay tile's.
    - Keep `all-time search keeps months as separate tiles`.
    - Keep `all-time search tables keep their headers`.
- [ ] **Step 2:** Run `flutter test test/features/moves/moves_wide_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
  - **Panes:**
    - Main: `[controls, days or month trays]`.
    - Side: `[_MonthFigures, Yaklaşan]`.
  - **Stacked web** (under 840): `[_MonthFigures, controls, Yaklaşan, days]`. This replaces the strip's place.
  - The search `TextEditingController` lives in the state, so it survives the switch. Check this, and don't recreate it.
- [ ] **Step 4:** Run `flutter test test/features/moves`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(moves): Hareketler on panes`.

### Task 4: Cüzdan on panes

**Files:**
- Modify `lib/features/wallet/wallet_screen.dart`.
- Modify `lib/features/wallet/cards_section.dart`.
- Modify `lib/features/wallet/accounts_section.dart`.
- Modify `lib/features/debts/debts_section.dart`.
- Test `test/features/wallet/wallet_wide_test.dart`.

**Interfaces:**
- **Consumes:** Task 1.
- **Produces:** `enum WalletPane { main, side }`. Each section takes `WalletPane? pane`, where null means stacked as today:
  - `CardsSection(pane:)`:
    - `side` holds the figures, the deck and the actions row.
    - `main` holds the panel tray for `selected ?? first`.
    - Without cards, `main` holds the empty-state tray and `side` holds only the actions.
  - `AccountsSection(pane:)`:
    - `side` holds the Toplam bakiye figure with Aktar.
    - `main` holds the accounts `InnerCard`.
  - `DebtsSection(pane:)`:
    - `side` holds the figures it shows today.
    - `main` holds the entries.
  - `sideBySide` and `_columnWidth` go.

- [ ] **Step 1: Write the failing tests** in `wallet_wide_test.dart` (1280×900):
  - **`panes: the deck and figures right, the panel left`:**
    - `CardStack` and the `Toplam borç` figure are in `sidePane`.
    - `cardTray` is in `mainPane`.
    - The `Sırala` and `Kart ekle` buttons are in `sidePane`.
  - **`the width never changes between parts`:** the `mainPane` width is the same on Kartlar, Hesaplar and Borçlar.
  - **`Hesaplar: the total and Aktar right, the list left`.**
  - **`no cards: the empty state left, Kart ekle right`.**
  - **`resizing across 840 keeps the open card`:**
    - Select the second card at 1280.
    - Resize to 860 wide (stacked), then back.
    - `cardPanel-<second id>` shows.
  - **Update:**
    - `web: the panel tray stands beside the stack` (now panes).
    - Any test that expects `sideBySide`.
- [ ] **Step 2:** Run `flutter test test/features/wallet/wallet_wide_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
  - `WalletScreen` uses `LayoutBuilder` → `twoPanes`.
  - **Panes:**
    - Main: the segment tray (no `Unfold`, because the panel never focuses on panes), then the part's main content.
    - Side: the part's side content.
  - **Stacked:** today's page.
  - The part `AnimatedSwitcher` wraps each pane's content, keyed by part.
  - **Orders:** segment 0, side first tile 1, main content 2, then the side's next tiles 3, 4, and so on.
- [ ] **Step 4:** Run `flutter test test/features/wallet test/features/debts test/features/payments`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(wallet): Cüzdan on panes`.

### Task 5: Bütçe on panes

**Files:**
- Modify `lib/features/budget/budget_screen.dart`.
- Test `test/features/budget/budget_wide_test.dart`.

**Interfaces:**
- **Consumes:** Task 1.
- **Produces:**
  - `_BudgetIntro`, with `Key('budgetIntro')`. Its text is *"Sınır koyduğun kategoriler burada görünür. Yandaki listeden bir kategoriye bütçe koy."*
  - Category columns are `max(1, (mainWidth + gap) ~/ (240 + gap))`.

- [ ] **Step 1: Write the failing tests** (1280×900):
  - **`panes: total and categories left, Bütçesiz right`**, with 3 category columns.
  - **`no limits: the intro left, Bütçesiz right at the side width`:**
    - `budgetIntro` is in `mainPane`.
    - The `unbudgetedTray` width equals the `sidePane` content width.
    - This replaces `no limits: Bütçesiz keeps a readable width`.
  - **`two columns at 1110`:** at a 1110 px window, the categories sit in 2 columns.
  - **`hidden amounts show no digit on panes`.**
  - **`panes: intro order`:** total 0, Bütçesiz 1, categories 2, 3, 4.
    - Without limits: intro 0, Bütçesiz 1.
  - **Update** `three category columns beside Bütçesiz` and `a narrow web page stacks like the phone` (at 800).
- [ ] **Step 2:** Run `flutter test test/features/budget/budget_wide_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
  - **Panes:**
    - Main: `[total or intro, category rows]`. The error tray also goes in main.
    - Side: `[Bütçesiz]`.
  - The 520 px cap and the `Flexible` branch go.
  - **Stacked:** today's phone order.
- [ ] **Step 4:** Run `flutter test test/features/budget`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(budget): Bütçe on panes`.

### Task 6: Tekrarlayanlar on panes

**Files:**
- Modify `lib/features/recurring/rules_screen.dart`.
- Modify `lib/features/recurring/rules_page.dart`.
- Test `test/features/recurring/rules_wide_test.dart`.

**Interfaces:**
- **Consumes:** Task 1.
- **Produces:** `RulesBody({RulesPart part = RulesPart.all})`, with `enum RulesPart { all, main, side }`:
  - `main` holds the rules tray.
  - `side` holds the two figure tiles (full width, stacked, `half: false`) and the pending strip.
  - `all` is today's body, for the sheet and the stacked web.
- `RulesScreen` builds `ScreenFrame(children: [InlineSheetHost(RulesBody(part: main))], side: [InlineSheetHost(RulesBody(part: side))])` on panes.

- [ ] **Step 1: Write the failing tests** (1280×900):
  - **`panes: the rules left, the figures and pending right`:**
    - `rulesTray` is in `mainPane`.
    - `Aylık sabit gider` and `Aylık düzenli gelir` are in `sidePane`, stacked.
  - **`panes: intro order`:** rules 0, sabit gider 1, düzenli gelir 2, pending 3.
  - **Keep** `phone list below 620` and the table tests.
- [ ] **Step 2:** Run `flutter test test/features/recurring/rules_wide_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the parts. The sheet (phone) keeps `part: all` and its orders.
- [ ] **Step 4:** Run `flutter test test/features/recurring`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(recurring): Tekrarlayanlar on panes`.

### Task 7: Ayarlar on panes

**Files:**
- Modify `lib/features/settings/settings_screen.dart`.
- Modify `lib/features/settings/settings_page.dart`.
- Create `lib/features/settings/appearance_tile.dart`.
- Test `test/features/settings/settings_wide_test.dart`.

**Interfaces:**
- **Consumes:** Task 1.
- **Produces:**
  - `AppearanceTile({int? order})`, with `Key('appearanceTile')`. It holds the `MSegmented<ThemeMode>` (Açık / Koyu / Sistem) and the `MSwitchRow`s Tutarları gizle and Kuruşları göster, inside an `InnerCard`, under `TileHead('Görünüm')`.
  - `SettingsBody({bool flowing = false})`:
    - When flowing, the groups go in two columns: [Uygulama, Cüzdan] and [Kayıtlar, Veri].
    - Each column stacks on its own.

- [ ] **Step 1: Write the failing tests** (1280×900):
  - **`panes: two flowing columns and the Görünüm tile right`:**
    - Uygulama and Cüzdan share a left; Kayıtlar and Veri share a right.
    - Veri's top = Kayıtlar's bottom + 12.
    - `appearanceTile` is in `sidePane`.
  - **`the Görünüm tile switches the theme`:** tap `Koyu`, and the sidebar's brightness is dark.
  - **`panes: intro order`:** Uygulama 0, Kayıtlar 1, Görünüm 2, Cüzdan 3, Veri 4 (main row 1 left to right, then the side, then main row 2).
  - **Update:**
    - `settings groups form two columns` (now flowing).
    - `web: groups enter in reading order` (new orders).
    - `one column when 340 does not fit twice` (stacked at 800, with the Görünüm tile first).
- [ ] **Step 2:** Run `flutter test test/features/settings/settings_wide_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** The phone settings sheet does not change.
- [ ] **Step 4:** Run `flutter test test/features/settings test/app`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(settings): Ayarlar on panes`.

### Task 8: Whole suite, docs

- [ ] **Step 1:** Run `flutter analyze`. Expected: no issues. Run `flutter test -r failures-only 2>&1 | tail -30`. Expected: all tests pass.
- [ ] **Step 2:** Add a short **"Web iskeleti"** section to `docs/design/hareket.md` under Canlılık. One line on the alternating intro order across panes. One line saying the side column stays in view.
- [ ] **Step 3:** Rebuild the web (`flutter build web --release`). Look at every page at 1470×808 in Chrome on `http://127.0.0.1:8731`.
- [ ] **Step 4:** Commit `docs: web skeleton`.
