# Bento Özet Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild Özet on tiles for phone and web, as in the spec: a same-day comparison, a Günlük/Birikimli chart, the intro on every tile, and a save toast that names the budget.

**Architecture:** The model gets a same-day comparison and two cumulative series (`ledger_model.dart`, pure functions in `domain/ledger.dart`). New design pieces: meters (`MeterRing`, `MeterBar`, `SplitBar`), `TilePair`, and an accent tile. Everything that animates in the intro reads the shared clock through `EnterTiming.progress`, so it needs no controller of its own and never restarts. Özet's parts move out of the 1178-line `home_parts.dart` into `month_tile.dart`, `month_chart.dart` and `home_tiles.dart`. `home_screen.dart` only arranges tiles: one list for the phone, a grid for the web.

**Tech Stack:** Flutter 3.50.1, `material_ui`, Riverpod. No new package. No schema change.

**Spec:** `docs/superpowers/specs/2026-12-04-bento-canlilik-design.md`, section 6 (and 5, 8). Base plan: `docs/superpowers/plans/2026-12-04-bento-temel.md` (done). Mockups: canvas "Bento" page, `docs/design/mockups/2026-12-04-bento-web.html`.

## Global Constraints

- Everything binding in earlier stages holds:
  - `material_ui` only, Lucide icons only through `Lu`, 44 px targets.
  - Hidden amounts show no digit.
  - No overflow at 320×640 with text scale 1.6.
  - Every data change offers undo.
  - Haptics only through `Haptics`.
- Every duration and curve is a `Motion` constant. Intro values come from `hareket.md` "Canlılık". A new value goes there first.
- A tile never reacts to hover itself. Nothing loops. After the intro nothing moves.
- Data changes after the intro use today's motion: rolling digits, bars and lines moving to their new value over `Motion.fold` with `Motion.ui`, rows folding. They never replay the intro.
- **Intro orders:** Özet's tiles get `order` in reading order (top to bottom, then left to right), starting at 0. The header, banner and add buttons get none.
- **`IntrinsicHeight`:** a widget inside a `TilePair` must not use `LayoutBuilder`, because `IntrinsicHeight` cannot measure it.
- Run `dart format` only on files you changed. Test with `flutter test -r failures-only 2>&1 | tail -30`.
- **Existing tests:** they pass unchanged unless this plan names them. The home tests that check a removed piece are rewritten in the task that removes it. Each such task names the tests.

## Review Focus

1. **The first day of a month, the 31st against a 30-day month, February:**
   - The comparison uses the previous month up to `min(day, its length)`.
   - The cumulative line has a point for every day so far.
   - Nothing divides by zero (Task 3, tests `the 31st compares with the whole of a 30-day month`, `the first day of the month`).
2. **A month with only income, only expense, or nothing:**
   - The chart's scale does not collapse; a flat zero line is drawn (Task 4, test `an empty month draws a flat line`).
   - Rings with spent 0 draw an empty track (Task 2).
3. **Hidden amounts:**
   - No digit in the comparison chip, the chart tip, the toast's budget clause, or any tile (Tasks 5, 6, 9, tests `hidden amounts show no digit` in each).
4. **Data arriving after the page opened** (first launch, the DB slow):
   - Tiles appear and join the running intro, or show at rest once it is over.
   - They never animate in on their own later (Task 7, test `tiles that load after the intro show at rest`).
5. **Confirming a pending record from Özet:**
   - A second tap while the first is being saved does nothing.
   - Undo brings the row back.
   - A failed save puts the button back and says so (Task 6, tests `a pending row confirms once`, `undo brings it back`, `a failed confirm says so`).

---

### Task 1: Intro follow-ups, `TilePair`, accent tile

**Files:**
- Modify `lib/design/entrance.dart`, `lib/design/components/tile.dart`, `lib/design/tokens.dart`, `docs/design/hareket.md`.
- Test `test/design/entrance_test.dart`, `test/design/tile_test.dart`.

**Interfaces — Produces:**
- `Motion.introMaxOrder = 20`: `Enter` clamps `order` to it, so the last tile starts by 1400 ms and settles inside `Motion.introWindow`. Add it to `hareket.md`.
- **Mode captured at play:** `EntranceHostState` stores the mode when an intro starts and gives that mode to its `Enter`s until the clock stops. A setting or reduced-motion change mid-intro takes effect at the next play.
- `double EnterTiming.progress({Duration after = Duration.zero, required Duration length, Curve curve = Curves.linear})`:
  - It is `curve.transform(t)`, where `t = (elapsed − start − after) / length` clamped to 0..1.
  - It is 1 when the mode is not `lively` or no intro runs.
  - It is unclamped after the curve: a spring may pass 1.
  - Every chart, meter and bar intro in this plan uses it inside an `AnimatedBuilder` on `EnterTiming.clock`.
- `TileKind.accent`: `accentSoft` colour, no shadow, no border.
- `TilePair({required Widget start, required Widget end})`:
  - Two half tiles side by side, `Gaps.tile` between them.
  - Both are as tall as the taller one (`IntrinsicHeight` + `CrossAxisAlignment.stretch`).
  - If one side is null, the other takes the full row.

- [ ] **Step 1: Write the failing tests:**
  - `a high order starts by the cap`: order 50 begins at `introStagger * 20`.
  - `a mode change mid-intro does not make tiles jump`: start lively; at 100 ms rebuild the host with `fade`. Tile 0's rect at 101 ms is within 1 px of its rect at 100 ms. After settling, the next `play()` fades.
  - `progress follows the clock and is 1 at rest`: inside a lively `Enter(order: 1)`, `progress(after: 160 ms, length: 700 ms)` is 0 at 200 ms and in (0, 1) at 600 ms. After settling, and in fade mode, it is 1.
  - `an accent tile is accentSoft`.
  - `a pair is as tall as its taller side`.
  - `a pair with one side is full width`.
- [ ] **Step 2:** Run `flutter test test/design/entrance_test.dart test/design/tile_test.dart` — FAIL.
- [ ] **Step 3:** Implement. **Step 4:** Run `flutter test test/design` — PASS.
- [ ] **Step 5:** Commit `feat(design): intro progress, tile pairs, accent tile` (with this plan).

### Task 2: Meters

**Files:**
- Create `lib/design/components/meter.dart`; export it from `design.dart`.
- Test `test/design/meter_test.dart`.

**Interfaces — Consumes:** `EnterTiming.progress` (Task 1).

**Interfaces — Produces:**
- `MeterRing({required double share, required Color color, double size = 44, double stroke = 5, int index = 0, Widget? center})`:
  - A track in `c.surface` and an arc from 12 o'clock, clockwise, for `share` clamped to 0..1.
  - **Intro:** the arc sweeps from 0 with `progress(after: Motion.introFigureDelay + Motion.fillStagger * index, length: Motion.roll, curve: Motion.travel)`.
  - **A later share change** moves the arc over `Motion.fold` with `Motion.ui`.
- `MeterBar({required double share, required Color color, double height = 6, int index = 0})`: a rounded horizontal bar with the same intro and change rules.
- `SplitBar({required List<double> parts, required List<Color> colors, double height = 8})`:
  - Segments in order, 2 px apart. A part ≤ 0 draws nothing.
  - **Intro:** the whole bar reveals from the left with `MeterBar`'s intro.
- **At rest:** no `AnimatedBuilder` or `ClipRect` for the intro is left in the tree.

- [ ] **Step 1: Write the failing tests** (a lively `EntranceHost` + `Enter(order: 0)`):
  - `a ring sweeps in from zero`: the painted share is 0 at 100 ms and in (0, 0.6) at 160 + 300 ms. Read it through a `@visibleForTesting double get shownShare` on the ring's painter, or a `Key('ringArc')` `CustomPaint` whose painter exposes `share`.
  - `a ring shows its share at once with the setting off`.
  - `a share change moves over fold`.
  - `an empty share draws only the track`.
  - `split parts keep their order and skip zeros`.
  - `a bar fills in`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `flutter test test/design` — PASS.
- [ ] **Step 5:** Commit `feat(design): meters`.

### Task 3: Same-day comparison

**Files:**
- Modify `lib/domain/ledger.dart`, `lib/core/format/dates.dart`, `lib/features/ledger/ledger_model.dart`.
- Test `test/domain/ledger_test.dart`, `test/core/` (the dates test file that exists, else create `test/core/dates_test.dart`), `test/features/ledger/ledger_model_test.dart`.

**Interfaces — Produces:**
- **In `domain/ledger.dart`:**
  - `List<int> dailyIncome(Iterable<Movement> shown, YearMonth month)`: like `dailyExpense`, for income.
  - `List<int> cumulativeNet(List<int> income, List<int> expense, {int? days})`: running income − expense for the first `days` days (all by default).
  - `MonthTotals totalsUpTo(Iterable<Movement> shown, int day)`: totals of the shown movements dated day 1..`day`.
- **In `dates.dart` (Turkish suffixes, exact):**
  - `monthGenitive(int month)`: Ocak'ın, Şubat'ın, Mart'ın, Nisan'ın, Mayıs'ın, Haziran'ın, Temmuz'un, Ağustos'un, Eylül'ün, Ekim'in, Kasım'ın, Aralık'ın.
  - `monthDative(int month)`: Ocak'a, Şubat'a, Mart'a, Nisan'a, Mayıs'a, Haziran'a, Temmuz'a, Ağustos'a, Eylül'e, Ekim'e, Kasım'a, Aralık'a.
  - `dayDative(int day)`: `'$day'` plus a suffix chosen by the last spoken word: the ones digit, or the tens when the ones digit is 0.

    | Last word | Suffix |
    |---|---|
    | bir 1, beş 5, sekiz 8 | `'ine` |
    | iki 2, yedi 7, yirmi 20 | `'sine` |
    | üç 3, dört 4 | `'üne` |
    | altı 6 | `'sına` |
    | dokuz 9, on 10, otuz 30 | `'una` |

    For example `dayDative(28) == "28'ine"`, `dayDative(30) == "30'una"`, `dayDative(16) == "16'sına"`.
- **In `ledger_model.dart`:**
  - `class MonthCompare { final YearMonth month; final int? day; final MonthTotals previous; }`: the previous month's totals up to `day`, or for the whole month when `day` is null.
  - `String compareLabel(MonthCompare c)`: `"Ekim'in 28'ine göre"` when `day` is set, `"Ekim'e göre"` otherwise.
  - `MonthLedger` gains:
    - `MonthCompare? compare`: null when the previous month shows no movement.
    - `List<int> cumulative`: this month up to today in the current month, else the whole month.
    - `List<int> previousCumulative`: the whole previous month.
  - `MonthLedger` loses `previous` and `hasEarlier`, once no one reads them (Task 5).
  - `buildMonth` takes `required List<Movement> previousMoves`. `monthLedgerProvider` watches `monthMovesProvider(month + -1)` and filters it with `isShown`.
  - **Rule:**
    - Viewing the current month on day N: `day = min(N, previous.days)` and the totals are up to that day.
    - Viewing a past month: `day = null` and the totals are for the whole month.
    - A future month has no comparison.

- [ ] **Step 1: Write the failing tests:**
  - **Domain:**
    - `income by day`.
    - `cumulative net runs income minus expense and stops at days`.
    - `totals up to a day leave later days out`.
  - **Dates:** the twelve genitives and datives; `dayDative` for 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 16, 20, 28, 30, 31.
  - **Model** (as the existing `ledger_model_test.dart` builds months):
    - `the current month compares with the same day of the previous one`: 28 Nov against 1–28 Oct. Label `"Ekim'in 28'ine göre"`.
    - `the 31st compares with the whole of a 30-day month`.
    - `the first day of the month`: day 1, cumulative of length 1.
    - `a past month compares with the whole previous month`: label `"Ekim'e göre"`.
    - `no comparison without previous records`.
    - `cumulative stops today in the current month`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. Keep `previous` and `hasEarlier` until Task 5 removes their last reader.
- [ ] **Step 4:** Run `flutter test test/domain test/core test/features/ledger` — PASS.
- [ ] **Step 5:** Commit `feat(ledger): same-day comparison and cumulative series`.

### Task 4: The month chart

**Files:**
- Create `lib/features/home/month_chart.dart`. Move `DailyBars` and `barHeight` there from `home_parts.dart`.
- Move `test/features/home/daily_bars_test.dart` to `test/features/home/month_chart_test.dart` and extend it.

**Interfaces — Consumes:** `MonthLedger.cumulative`, `previousCumulative`, `daily` (Task 3); `EnterTiming.progress` (Task 1).

**Interfaces — Produces:**
- `enum ChartMode { daily, cumulative }`.
- `MonthChart({required MonthLedger ledger, required ChartMode mode, required int selectedDay, required ValueChanged<int> onPickDay, required AppPrefs prefs})`:
  - Height `DailyBars.height` (56) in both modes.
  - The mode switch is not part of it (Task 5).
  - Switching modes cross-fades: `fadeOut`, then `fadeIn` after `fadeDelay`.
- **Daily:** today's `DailyBars`, with these changes:
  - The selected bar is the accent (as today).
  - Days after today in the current month are 1 px `c.line` stubs.
  - A capped bar (at `barHeight`'s ₺4.000 cap) carries a 2 px `c.surface` notch 6 px below its top, `Key('capMark$day')`.
  - **Intro:** each bar's height scales from 0 with `progress(after: Motion.introFigureDelay + Motion.barStagger * (day − 1), length: Motion.barGrow, curve: Motion.spring)`, from the bottom.
  - Replace `Duration(milliseconds: 160)` in the bar colour with `Motion.press`.
- **Cumulative:** a `CustomPaint`, `Key('cumulativeChart')`.
  - **This month:** a 2 px accent line through `cumulative`. A 6 px accent dot with a 2 px `c.card` ring sits at its last point.
  - **The previous month:** a 1.5 px `c.faint` dashed line (4 on, 3 off) through `previousCumulative`, cut at this month's length.
  - **Y range:** from the minimum to the maximum of both series and 0. When they are all equal it is −1..1, which draws a flat zero line.
  - A 1 px `c.line` zero line is drawn only when the range crosses 0.
  - **Intro:** a left-to-right reveal with `progress(after: Motion.introFigureDelay, length: Motion.lineDraw, curve: Motion.travel)`. The dot fades in over `fadeIn` once the reveal reaches 1.
- **Scrub (both modes):**
  - A drag (phone) or hover (web) picks a day, as `DailyBars` does today. A vertical 1 px accent line marks it, following over `Motion.scrub`.
  - A tip, `Key('chartTip')`, rides above the line, clamped inside the chart width. It shows only while scrubbing or hovering. Keyboard arrows still step the day, as today.
  - **Tip text:**
    - Daily: `28 Kasım · ₺450`.
    - Cumulative, three lines: `28 Kasım`, `Bu ay ₺18.442`, `Ekim ₺11.860 · fark +₺6.582`. On a day the previous month does not have, the last line is left out.
- **A data change after the intro:** bars and the line move to their new values over `Motion.fold` with `Motion.ui`, and the intro does not replay.

- [ ] **Step 1: Write the failing tests** (keep every existing `daily_bars_test.dart` test):
  - `bars grow in one after another`.
  - `future days are stubs`.
  - `a capped bar has a notch`.
  - `the cumulative line ends in a dot at today`.
  - `the previous month is dashed and cut at this month's length`: read the painter's series through `@visibleForTesting` getters.
  - `an empty month draws a flat line`.
  - `scrubbing shows the tip with this month, last month and the difference`.
  - `the tip stays inside the chart at both ends`.
  - `hidden amounts show no digit in the tip`.
  - `a new movement moves the line without replaying`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `flutter test test/features/home` — PASS.
- [ ] **Step 5:** Commit `feat(home): daily and cumulative month chart`.

### Task 5: The month tile

**Files:**
- Create `lib/features/home/month_tile.dart`.
- Remove `HeroCard` (and the `_Legend` and `_DashedLine` only it uses) from `home_parts.dart`.
- Modify `lib/features/home/home_screen.dart` (use the tile, hold `ChartMode`).
- Test `test/features/home/home_test.dart`: rewrite `delta against the previous month`, `a worse month is danger`, `the first month says İlk kayıt ayı`, and the two `delta pill` edge tests.

**Interfaces — Consumes:** `MonthChart`, `ChartMode` (Task 4); `MonthCompare`, `compareLabel` (Task 3); `Tile`.

**Interfaces — Produces:** `MonthTile({required MonthLedger ledger, required String label, required AppPrefs prefs, required ChartMode chart, required ValueChanged<ChartMode> onChart, required int selectedDay, required ValueChanged<int> onPickDay, VoidCallback? onToggleHide, bool footnote = false, int order = 0})`, a plain `Tile`.

**Layout, top to bottom:**
1. **First row:** the label and the eye (as today). The comparison chip sits at the right edge.
2. **The chip:**
   - Text `'${compareLabel(c)} ${prefs.money(left − c.previous.left, plusSign: true)}'`.
   - Green (`income` on `incomeSoft`) when the difference is ≥ 0, else `danger` on `dangerSoft`.
   - With no comparison there is no chip.
3. **The amount left:** a `RollingFigure` as today.
4. **Gelen and Giden:** each with its figure and a small difference against `c.previous`:
   - Gelen's difference is green when it went up.
   - Giden's difference is green when it went down, else red.
   - Difference text: 12 px, `prefs.money(d, plusSign: true)`.
   - No differences without a comparison.
5. **The chart header:**
   - `Günlük harcama` or `Birikimli net` on the left.
   - On the right, an `MSegmented<ChartMode>` (`Günlük`, `Birikimli`), semantic label `Grafik`.
6. **The chart.**
7. **The footnote**, when `footnote` is true (web): `Geçen ayın aynı günüyle kıyaslanır, ayın tamamıyla değil.`, 12 px muted.

**In `HomeScreen`:**
- `ChartMode _chart = ChartMode.daily` is kept across month changes and is not saved.
- Today's picked-day header figure goes away: the tip replaces it.

- [ ] **Step 1: Write the failing tests:**
  - `the chip compares with the same day of last month` (`"Ekim'in 28'ine göre +₺…"`, green).
  - `a worse month is danger`.
  - `no chip without a previous month`.
  - `a past month compares with all of the month before` (`"Ekim'e göre"`).
  - `Giden going down is green`.
  - `the chart switch shows the cumulative line and keeps it across months`.
  - `the footnote shows on the web only`.
  - `hidden amounts show no digit`.
  - The chip and eye edge tests, rewritten for the chip.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. Remove `MonthLedger.previous` and `hasEarlier` once nothing reads them.
- [ ] **Step 4:** Run `flutter test test/features/home test/features/ledger` — PASS.
- [ ] **Step 5:** Commit `feat(home): month tile with comparison and chart switch`.

### Task 6: Özet's other tiles

**Files:**
- Create `lib/features/home/home_tiles.dart`.
- Remove `BalanceRow`, `PlanCard`, `_BudgetRow` and `SectionHeader` from `home_parts.dart` once Task 7 stops using them. `MiniCard`, `CardsStrip`, `AddButtons`, `HomeHeader`, `PastMonthBanner` and `RecapCard`'s content stay.
- Modify `lib/features/payments/due_widgets.dart`: export the strip's title and subtitle logic as `String dueTitle(CardView v, DateTime today)` and `String dueSub(CardView v, AppPrefs prefs, DateTime today)`, so the label and the strip say the same.
- Test `test/features/home/home_tiles_test.dart`.

**Interfaces — Consumes:** `Tile`, `TilePair`, `InnerCard`, `MeterRing`, `MeterBar`, `SplitBar`, `MoveRow`, `MoveList`, `AnimatedRows`, `budgetLeftText`, `budgetBar`, `categoryTint`, `openCardPayment`, `openStatement`, `openPending`, `RecurringRepo.approve` / `reopen`, `undoToast`, `failedToast`.

**Interfaces — Produces:** each is a `Tile` with the given kind, an `order` parameter, and its title in 13 px muted at the top-left.
- `AccountsTile({required Wallet wallet, required AppPrefs prefs, required VoidCallback onOpen, bool half = false, int? order})`, **tray**, titled `Hesaplarda`:
  - The total as a `RollingFigure`.
  - A `SplitBar` of positive balances. Colours: accent, accent 60 %, accent 35 %, then `faint`.
  - An `InnerCard` listing each account: name, balance.
  - A tap anywhere opens Hesaplar.
- `BudgetTile({required Budget? budget, required AppPrefs prefs, required VoidCallback onOpen, required bool large, bool half = false, int? order})`, **tray**, titled `Bütçe`:
  - **Small (phone):** up to three `MeterRing`s of size 40, overs first, then by share. Each has its category name below, one line, ellipsized. Under them: `1 bütçe aşıldı` / `N bütçe aşıldı`, or `Hepsi yolunda` (`danger` / muted).
  - **Large (web):** three rings of size 72 with `budgetLeftText` under each name.
  - **Colour:** `budgetBar(line.state, c)`.
  - **Without limits:** `Harcamalara sınır koy, burada görünsün.` and a text button `Bütçe koy` that opens Bütçe.
- `CardsTile({required Wallet wallet, required AppPrefs prefs, required DateTime today, required void Function(String id) onOpen, required bool stack, int? order})`, **plain**, titled `Kartlar` with `Borç ₺…` at the right:
  - **Phone (`stack: false`):** `CardsStrip` as today.
  - **Web (`stack: true`):** the cards stacked, the front one whole, the others peeking 10 px above it.
    - A tap on a back card brings it to the front over `Motion.fold` with `Motion.ui`.
    - Hovering a back card lifts it 4 px over `Motion.press`.
    - Under the stack, for the front card:
      - a `MeterBar` of `usedShare` with `Limitin %N'i`;
      - three columns `Hesap kesim`, `Ekstre`, `Son ödeme`.
  - **Warnings:** each card in `wallet.warnings` gets a label under the cards, `warnSoft` / `dangerSoft` as `DueStrip` colours them, text `dueTitle`. A tap opens the card in Cüzdan.
  - **`Ödeme gir`**, a button at the bottom:
    - It acts for the first warning card, else the front (web) or first (phone) card.
    - It calls `openStatement` when that card's statement amount is unknown (as `DueStrip` asks `Tutarı gir`), else `openCardPayment`.
  - **No cards:** `Kart ekle` (opens `openNewCard`).
- `TodayTile({required List<MoveView> moves, required bool current, required VoidCallback onAll, int? order})`, **tray**:
  - Titled `Bugün` in the current month, else `Son hareketler`, with `Tümü` at the right (opens Hareketler).
  - Rows in an `InnerCard` with `MoveList`: today's moves in the current month, else the latest five.
  - Empty: `Bugün kayıt yok.` / `Bu ayda kayıt yok.`
- `NextTile({required List<RuleView> rules, required AppPrefs prefs, required int count, int? order})`, **plain**, titled `Sıradaki`:
  - The next `count` rules: name, date, amount.
  - It is not built when `rules` is empty.
- `RecapTile({required String title, required VoidCallback onTap, bool half = false, int? order})`, **plain**: `RecapCard`'s content inside a tile.
- `PendingTile({required List<MoveView> views, int? order})`, **accent**, titled `Onay bekleyenler`:
  - **Each row:** title, sub (as `PendingList`), the amount, and a 44 px `Onayla` button.
  - **Tapping the row** opens `openPending` (to change the amount).
  - **Tapping `Onayla`:**
    1. The button fills with `accent` over `Motion.press` and a check draws over `Motion.fadeIn`.
    2. `approve(id, amountKurus)` runs.
    3. The row folds out through `AnimatedRows`.
    4. The toast says `'$name yazıldı'` with undo (`reopen`), as the pending page does.
    5. **A second tap** while saving does nothing.
    6. **A failure** puts the button back and shows `failedToast`.
  - The tile is not built when nothing is pending.
- `WhereTile({required Map<String, int> spent, required Map<String, Category> categories, required AppPrefs prefs, required VoidCallback onRecap, int? order})`, **tray**, web only, titled `Nereye gitti`:
  - `Ay özeti` at the right (opens the summary).
  - Expense categories by spent, high to low, in two columns. Each row: dot in `categoryTint`, name, a `MeterBar` of spent ÷ the largest, the amount.
  - Empty: `Bu ay gider yok.`

- [ ] **Step 1: Write the failing tests:** one group per tile:
  - its title;
  - its tap target;
  - its empty state;
  - `hidden amounts show no digit`;
  - `no overflow at 320×640, text scale 1.6` (phone tiles only).

  Plus:
  - `budget rings put overs first and say how many`.
  - `a pending row confirms once`, `undo brings it back`, `a failed confirm says so`: use the recurring fakes in `test/support/recurring.dart`.
  - `Ödeme gir asks for the amount when the statement is unknown`.
  - `a back card comes to the front`.
  - `past month titles Son hareketler`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `flutter test test/features/home test/features/payments` — PASS.
- [ ] **Step 5:** Commit `feat(home): Özet tiles`.

### Task 7: Phone Özet

**Files:**
- Modify `lib/features/home/home_screen.dart`, `lib/features/home/home_parts.dart` (drop what Task 6 replaced).
- Test `test/features/home/home_test.dart`: rewrite these tests:
  - `the balance row opens Hesaplar` becomes the accounts tile;
  - `Cüzdan · borç opens all cards` becomes the Kartlar title action;
  - `no cards, no card strip` becomes `Kart ekle`;
  - `recent shows the first four; Tümü opens Hareketler` becomes Bugün;
  - the `PlanCard` group becomes the budget and next tiles;
  - `nothing from later stages`.

  Every other existing home test keeps passing.

**Interfaces — Consumes:** Tasks 5 and 6.

**Phone order** (spec 6, "Telefon düzeni"), with `order` in brackets:
1. **Above the tiles:** `HomeHeader`, then `PastMonthBanner` in a past month.
2. **Month tile** [0].
3. **`AddButtons`.**
4. **`PendingTile`** [1], when something is pending.
5. **`TilePair`** of `AccountsTile(half)` [2] and `BudgetTile(large: false, half)` [3]:
   - The budget is shown only in the current month.
   - In a past month, `AccountsTile` takes the full row.
6. **`CardsTile(stack: false)`** [4]. Its warnings only in the current month.
7. **`TodayTile`** [5].
8. **`TilePair`** of `NextTile(count: 2)` [6] and `RecapTile(half)` [7]:
   - The next rules only in the current month.
   - `RecapTile` only when the month has movements.

Tiles are `Gaps.tile` apart; the add buttons have 12 px above and below.

- [ ] **Step 1: Write the failing tests:**
  - `phone tiles come in reading order` (the `order` of each `Enter`, top to bottom).
  - `a past month has no budget, warnings or next rules, and says Son hareketler`.
  - `tiles that load after the intro show at rest`: pump with the ledger loading, settle 3 s, then deliver data; no `Opacity`/`Transform` from `Enter` appears.
  - `the intro plays when Özet opens`.
  - `no overflow at 320×640, text scale 1.6`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `flutter test test/features/home test/app` — PASS.
- [ ] **Step 5:** Commit `feat(home): phone Özet on tiles`.

### Task 8: Web Özet

**Files:**
- Modify `lib/features/home/home_screen.dart`.
- Test `test/features/home/home_wide_test.dart`: rewrite the tests that look for `PlanCard`, `BalanceRow` or the two-column split.

**Interfaces — Consumes:** Tasks 5 and 6.

**Layout:**
- **At content width ≥ 760** (today's `_twoColumns`), a 12-column grid built from rows and columns of `Expanded`, `Gaps.tile` apart. Tiles are top-aligned, with no forced equal heights: `MonthTile` holds a `LayoutBuilder`.

  - **Row 1:** on the left (flex 8), a column: `MonthTile(footnote: true)` [0], then a row of `BudgetTile(large: true)` [2] and `TodayTile` [3] at flex 4 + 4. On the right (flex 4), a column: `AccountsTile` [1], `CardsTile(stack: true)` [4].
  - **Row 2:** on the left (flex 4), a column of `PendingTile` [5] and `NextTile(count: 3)` [5]; they share `order` 5 and come in together. On the right (flex 8), `WhereTile` [6].
- **At content width < 760:** the phone order (Task 7), with `BudgetTile(large: true)` and `CardsTile(stack: true)`.
- **Past month:** no budget, warnings, pending or next rules. `WhereTile` takes the full row 2.

- [ ] **Step 1: Write the failing tests:**
  - `the web grid puts the month tile left, accounts and cards right`: rects at 1280×800.
  - `Nereye gitti sits under them`.
  - `a narrow web page falls back to the phone order`.
  - `the footnote explains the comparison`.
  - `a past month fills row two with Nereye gitti`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `flutter test test/features/home test/app` — PASS.
- [ ] **Step 5:** Commit `feat(home): web Özet grid`.

### Task 9: The budget in the save toast

**Files:**
- Modify `lib/features/ledger/save_entry.dart`.
- Test `test/features/ledger/entry_test.dart`.

**Interfaces — Consumes:** `budgetProvider`, `budgetLeftText`, `categoriesProvider`.

**The rule:**
- **When it applies:** after an expense is written whose category has a limit, the toast is `'$title eklendi · $cat bütçesi ${money(over)} aştı'` when over, else `'$title eklendi · $cat bütçesinde ${money(left)} kaldı'`.
  - `title`: the note, else the category name.
  - Spent is the category's spent in `budgetProvider(YearMonth.of(draft.date))` read before the write, plus the new amount.
- **Every other case keeps today's message:**
  - income;
  - a category with no limit;
  - a budget not loaded at that moment (`ref.read` gives no value);
  - a first-installment note (it wins).
- **Hidden amounts:** the figures show as `₺•••`.

- [ ] **Step 1: Write the failing tests:**
  - `an expense names what is left of its budget`.
  - `an expense over its budget says by how much`.
  - `no limit, no budget clause`.
  - `the installment note still wins`.
  - `hidden amounts show no digit`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `flutter test test/features/ledger` — PASS.
- [ ] **Step 5:** Run `dart format` on changed files, `flutter analyze` (no issues), and the whole suite `flutter test -r failures-only 2>&1 | tail -30`. All must pass.
- [ ] **Step 6:** Commit `feat(ledger): budget in the save toast`.
